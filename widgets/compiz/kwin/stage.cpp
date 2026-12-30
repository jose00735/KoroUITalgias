// SPDX-License-Identifier: GPL-2.0-or-later
#include "stage.h"

#include "main.h"
#include "opengl/glshader.h"
#include "scene/scene.h"
#include "opengl/glshadermanager.h"
#include "opengl/glvertexbuffer.h"
#include "scene/borderradius.h"
#include "wayland/surface.h"
#include "window.h"
#include "x11window.h"

#include <KDecoration3/Decoration>
#include <KGlobalAccel>
#include <cmath>
#include <xcb/xcb.h>

namespace KWin
{
static const QByteArray s_blurAtom = QByteArrayLiteral("_KDE_NET_WM_BLUR_BEHIND_REGION");
static const QString s_blur = QStringLiteral("blur");

Stage::Stage(Effect *effect)
    : m_effect(effect)
{
    const auto atom = [this] { m_atom = effects->xcbConnection() ? effects->announceSupportProperty(s_blurAtom, m_effect) : 0; };
    atom();
    QObject::connect(effects, &EffectsHandler::xcbConnectionChanged, effect, atom);
    QObject::connect(effects, &EffectsHandler::windowDeleted, effect, [this](EffectWindow *w) { forget(w); });
    QObject::connect(effects, &EffectsHandler::propertyNotify, effect, [this](EffectWindow *w, long atom) { if (w && m_atom && atom == m_atom) { m_x11.erase(w); changed(w); } });
    // The title bar looks different
    QObject::connect(effects, &EffectsHandler::windowActivated, effect, [this, was = QPointer<EffectWindow>()](EffectWindow *w) mutable { if (was) changed(was); if (w) changed(w); was = w; });
    m_later.setSingleShot(true); m_later.setInterval(20000);
    QObject::connect(&m_later, &QTimer::timeout, effect, [this] { forget(); });
    const auto watch = [this, effect](EffectWindow *w) { QObject::connect(w, &EffectWindow::windowDamaged, effect, [this](EffectWindow *w) { changed(w); }); QObject::connect(w, &EffectWindow::windowExpandedGeometryChanged, effect, [this](EffectWindow *w) { changed(w); }); };
    QObject::connect(effects, &EffectsHandler::windowAdded, effect, watch);
    for (EffectWindow *w : effects->stackingOrder()) watch(w);
    readSettings();
}
Stage::~Stage()
{
    if (m_painter || !m_shots.empty() || !m_costs.empty()) effects->makeOpenGLContextCurrent();
    for (auto &[n, c] : m_costs) if (c.query[0]) glDeleteQueries(2, c.query);
}
void Stage::readSettings()
{
    effects->config()->reparseConfiguration();
    const KConfigGroup group = effects->config()->group(QStringLiteral("Effect-blur"));
    m_blur = Koro::blurStrength(std::clamp(group.readEntry("BlurStrength", 15), 1, 15));
    m_color = Koro::saturation(group.readEntry("Saturation", 150) / 100.0);
}
Koro::Painter &Stage::paint()
{
    m_later.stop();
    if (!m_painter) m_painter = std::make_unique<Koro::Painter>();
    return *m_painter;
}
Tex Stage::shoot(const std::string &name, const RectF &part, qreal scale, const std::function<void(const RenderTarget &, const RenderViewport &)> &how, bool mipmap)
{
    const QSize size(std::max(1, int(std::round(part.width() * scale))), std::max(1, int(std::round(part.height() * scale))));
    m_later.stop();
    Shot &s = m_shots[name];
    s.what.clear();
    if (!s.texture || s.texture->size() != size || s.mipmap != mipmap) {
        s.buffer.reset();
        s.texture = GLTexture::allocate(GL_RGBA8, size, mipmap ? int(std::log2(std::max(size.width(), size.height()))) + 1 : 1);
        s.mipmap = mipmap;
        if (!s.texture) { m_shots.erase(name); return {}; }
        s.texture->setContentTransform(OutputTransform::Normal);
        s.texture->setFilter(mipmap ? GL_LINEAR_MIPMAP_LINEAR : GL_LINEAR);
        s.texture->setWrapMode(GL_CLAMP_TO_EDGE);
        s.buffer = std::make_unique<GLFramebuffer>(s.texture.get());
    }
    RenderTarget target(s.buffer.get());
    RenderViewport viewport(part, scale, target, QPoint());
    GLFramebuffer::pushFramebuffer(s.buffer.get());
    glClearColor(0, 0, 0, 0);
    glClear(GL_COLOR_BUFFER_BIT);
    (void)cost(name);
    Cost *c = name.starts_with("window/") ? nullptr : &m_costs[name];
    static const bool timed = epoxy_has_gl_extension("GL_EXT_disjoint_timer_query") || epoxy_has_gl_extension("GL_ARB_timer_query");
    if (c && (!timed || c->asked)) c = nullptr;
    if (c && !c->query[0]) glGenQueries(2, c->query);
    if (c) glQueryCounterEXT(c->query[0], GL_TIMESTAMP_EXT);
    how(target, viewport);
    if (c) { glQueryCounterEXT(c->query[1], GL_TIMESTAMP_EXT); c->asked = true; }
    GLFramebuffer::popFramebuffer();
    s.texture->bind();
    if (mipmap) glGenerateMipmap(GL_TEXTURE_2D);
    // The filter is only set when KWin binds it
    s.texture->unbind();
    return {s.texture->texture(), size.width(), size.height(), true};
}
static std::string nameOf(const EffectWindow *w) { return "window/" + std::to_string(quintptr(w)); }
quint64 Stage::stamp(EffectWindow *w)
{
    // A title bar repaints itself without the window telling
    if (QObject *now = w->decoration(); now && m_decorations[w] != now) {
        m_decorations[w] = now;
        QObject::connect(w->decoration(), &KDecoration3::Decoration::damaged, m_effect, [this, w = QPointer<EffectWindow>(w)] { if (w) changed(w); });
    }
    auto &s = m_stamps[w];
    return s ? s : s = ++m_count;
}
Tex Stage::same(const std::string &name, const std::vector<quint64> &what)
{
    const auto i = m_shots.find(name);
    if (i == m_shots.end() || !i->second.texture || i->second.what.empty() || i->second.what != what) return {};
    m_later.stop();
    const QSize size = i->second.texture->size();
    return {i->second.texture->texture(), size.width(), size.height(), true};
}
float Stage::cost(const std::string &name)
{
    const auto i = m_costs.find(name);
    if (i == m_costs.end()) return 7;
    Cost &c = i->second;
    if (c.asked) {
        GLuint ready = 0;
        glGetQueryObjectuiv(c.query[1], GL_QUERY_RESULT_AVAILABLE, &ready);
        if (ready) {
            GLuint64 a = 0, b = 0;
            glGetQueryObjectui64vEXT(c.query[0], GL_QUERY_RESULT, &a); glGetQueryObjectui64vEXT(c.query[1], GL_QUERY_RESULT, &b);
            c.asked = false; c.ms = b > a ? std::min(100.f, (b - a) / 1e6f) : c.ms;
        }
    }
    return c.ms;
}
Tex Stage::old(const std::string &name, const RectF &part, qreal scale) const
{
    const QSize size(std::round(part.width() * scale), std::round(part.height() * scale));
    const auto i = m_shots.find(name);
    return i != m_shots.end() && i->second.texture && i->second.texture->size() == size ? Tex{i->second.texture->texture(), size.width(), size.height(), true} : Tex{};
}
bool Stage::quiet(bool wobble) const
{
    static const QStringList harmless{s_blur, QStringLiteral("contrast"), QStringLiteral("showfps"), QStringLiteral("koroui_motionblur"), QStringLiteral("koroui_elements"), QStringLiteral("koroui_reflection")};
    const QStringList active = effects->activeEffects();
    return std::ranges::all_of(active, [this, wobble](const QString &id) { return harmless.contains(id) || (wobble && id == QLatin1String("koroui_wobbly")) || effects->findEffect(id) == m_effect; });
}
std::vector<quint64> Stage::look(const RectF &area, qreal scale, const std::vector<EffectWindow *> &windows)
{
    std::vector<quint64> what{quint64(area.x()), quint64(area.y()), quint64(area.width()), quint64(area.height()), quint64(scale * 1000)};
    for (EffectWindow *w : windows) what.insert(what.end(), {quint64(quintptr(w)), stamp(w), quint64(w->opacity() * 10000), quint64(w->x() * 8), quint64(w->y() * 8)});
    return what;
}
bool Stage::layered(const RenderTarget &target, const RenderViewport &viewport, LogicalOutput *screen, const std::function<bool(EffectWindow *)> &which, bool evenIfNone)
{
    if (effects->activeFullScreenEffect() || effects->isScreenLocked() || !quiet(true)) return false;
    const auto moves = [&](EffectWindow *w) { return which(w) || w->data(BentRole).toBool(); };
    const RectF area = viewport.renderRect();
    std::vector<EffectWindow *> below, above;
    bool any = false;
    for (EffectWindow *w : effects->stackingOrder()) {
        const bool moving = moves(w);
        any |= moving;
        if (moving || (shownOn(w, effects->currentDesktop(screen)) && w->expandedGeometry().intersects(area))) (any ? above : below).push_back(w);
    }
    if (!any && !evenIfNone) return false;
    const std::string name = "below" + std::to_string(quintptr(screen));
    // Behind the moving ones KWin's own blur would stay where the window was; they bring theirs
    const auto one = [&](const RenderTarget &t, const RenderViewport &v, EffectWindow *w) { WindowPaintData data; (void)effects->paintWindow(t, v, w, Effect::PAINT_WINDOW_TRANSLUCENT | (moves(w) ? Effect::PAINT_WINDOW_TRANSFORMED : 0), Region::infinite(), data); };
    auto what = look(area, viewport.scale(), below);
    Tex t = same(name, what);
    if (t) m_late = 0;
    else if (cost(name) > 8 && m_late < 8) {
        // When a window opens, the one before it gets another title bar at the same moment. That can come a little later than the movement
        const auto i = m_shots.find(name);
        bool only = i != m_shots.end() && i->second.what.size() == what.size();
        for (size_t k = 0; only && k < what.size(); ++k) only = (k >= 5 && k % 5 == 1) || i->second.what[k] == what[k];
        if (only) { t = old(name, area, viewport.scale()); ++m_late; }
    }
    if (!t) {
        m_late = 0;
        t = shoot(name, area, viewport.scale(), [&](const RenderTarget &t, const RenderViewport &v) { for (EffectWindow *w : below) one(t, v, w); });
        made(name, std::move(what));
    }
    if (!t) return false;
    present(target, viewport, t, false);
    for (EffectWindow *w : above) one(target, viewport, w);
    return true;
}
Tex Stage::window(EffectWindow *w, qreal scale)
{
    m_later.stop();
    (void)stamp(w);
    const std::string name = nameOf(w);
    const RectF part = pictureOf(w);
    if (auto it = m_shots.find(name); it != m_shots.end() && !m_dirty.contains(w)) {
        const QSize size(std::round(part.width() * scale), std::round(part.height() * scale));
        if (it->second.texture->size() == size) return {it->second.texture->texture(), size.width(), size.height(), true};
    }
    m_dirty.erase(w);
    const QVariant force = w->data(WindowForceBlurRole);
    w->setData(WindowForceBlurRole, QVariant());
    w->setData(PictureRole, true);
    const Tex t = shoot(name, part, scale, [&](const RenderTarget &target, const RenderViewport &viewport) {
        WindowPaintData data;
        (void)effects->drawWindow(target, viewport, w, Effect::PAINT_WINDOW_TRANSFORMED | Effect::PAINT_WINDOW_TRANSLUCENT, Region::infinite(), data);
    }, true);
    w->setData(WindowForceBlurRole, force);
    w->setData(PictureRole, QVariant());
    return t;
}
void Stage::forget(EffectWindow *w)
{
    m_dirty.erase(w); m_stamps.erase(w); m_x11.erase(w); m_decorations.erase(w); m_last.erase(w);
    if (auto it = m_shots.find(nameOf(w)); it != m_shots.end()) { effects->makeOpenGLContextCurrent(); m_shots.erase(it); }
}
void Stage::forget()
{
    if (m_shots.empty() && !m_painter) return;
    effects->makeOpenGLContextCurrent();
    m_later.stop();
    m_shots.clear();
    if (m_painter) m_painter->rest();
}
void Stage::rest() { if (!m_shots.empty() || m_painter) if (!m_later.isActive()) m_later.start(); }
void Stage::warm(bool sky)
{
    QTimer::singleShot(1500, m_effect, [this, sky] {
        if (!effects->makeOpenGLContextCurrent()) return;
        paint().warm(sky);
        ShaderManager::instance()->shader(ShaderTrait::MapTexture | ShaderTrait::Modulate | ShaderTrait::TransformColorspace);
        rest();
    });
}
Tex Stage::behind(const RenderTarget &target, const RenderViewport &viewport)
{
    if (!effects->isEffectLoaded(s_blur)) return {};
    const Rect all = viewport.renderRect().rounded();
    Shot &s = m_shots["behind"];
    const QSize size = (all.size() * viewport.scale()) / 2;
    if (!s.texture || s.texture->size() != size) {
        s.buffer.reset();
        s.texture = GLTexture::allocate(GL_RGBA8, size);
        if (!s.texture) { m_shots.erase("behind"); return {}; }
        s.texture->setContentTransform(OutputTransform::Normal);
        s.texture->setFilter(GL_LINEAR); s.texture->setWrapMode(GL_CLAMP_TO_EDGE);
        s.buffer = std::make_unique<GLFramebuffer>(s.texture.get());
        s.texture->bind(); s.texture->unbind();
    }
    if (!s.buffer->blitFromRenderTarget(target, viewport, all, Rect(QPoint(), size))) return {};
    Koro::Painter &p = paint();
    p.enter();
    // blit puts the first line at the top of the picture, like everything KWin draws
    const Tex t = p.blur("behind", {s.texture->texture(), size.width(), size.height(), true}, m_blur, true);
    p.leave();
    return t;
}
std::optional<RegionF> Stage::x11Region(EffectWindow *w)
{
    // Asking means waiting for an answer: once is enough, KWin tells when it changes
    if (const auto i = m_x11.find(w); i != m_x11.end()) return i->second;
    return m_x11[w] = askX11(w);
}
std::optional<RegionF> Stage::askX11(EffectWindow *w) const
{
    const auto window = qobject_cast<X11Window *>(w->window());
    xcb_connection_t *c = effects->xcbConnection();
    if (!window || !c || !m_atom) return std::nullopt;
    std::optional<RegionF> found;
    if (auto reply = xcb_get_property_reply(c, xcb_get_property(c, false, window->window(), m_atom, XCB_ATOM_CARDINAL, 0, 32768), nullptr)) {
        const auto v = static_cast<const uint32_t *>(xcb_get_property_value(reply));
        const int count = reply->format == 32 ? xcb_get_property_value_length(reply) / 4 : 0;
        if (reply->type == XCB_ATOM_CARDINAL && (count < 2 || count % 4 == 0)) {
            RegionF region;
            const qreal scale = kwinApp()->xwaylandScale();
            for (int i = 0; i + 3 < count; i += 4) region += RectF(v[i] / scale, v[i + 1] / scale, v[i + 2] / scale, v[i + 3] / scale);
            found = region;
        }
        free(reply);
    }
    return found;
}
void Stage::remember(EffectWindow *w)
{
    const auto now = [this](EffectWindow *w) { if (w->isDeleted()) return; Koro::Glass g; if (glass(w, 1, g)) m_last[w] = g; else m_last[w] = std::nullopt; };
    now(w);
    QObject::connect(w, &EffectWindow::windowExpandedGeometryChanged, m_effect, now);
    if (w->surface()) QObject::connect(w->surface(), &SurfaceInterface::blurChanged, m_effect, [w = QPointer<EffectWindow>(w), now] { if (w) now(w); });
    else QObject::connect(effects, &EffectsHandler::propertyNotify, w, [this, w, now](EffectWindow *of, long atom) { if (of == w && atom == m_atom) now(w); });
}
bool Stage::glass(EffectWindow *w, qreal scale, Koro::Glass &out)
{
    if (w->isDesktop() || !effects->isEffectLoaded(s_blur)) return false;
    if (w->isDeleted()) {
        const auto i = m_last.find(w);
        if (i == m_last.end() || !i->second) return false;
        out = *i->second;
        const QRectF r = out.rect;
        out.rect = QRectF(r.x() * scale, r.y() * scale, r.width() * scale, r.height() * scale); out.radius *= scale; out.offset = m_blur.offset; out.color = m_color;
        return true;
    }
    std::optional<RegionF> content = x11Region(w);
    if (SurfaceInterface *surface = w->surface(); surface && !surface->blurRegion().isEmpty()) content = surface->blurRegion();
    RegionF region;
    if (content) region = content->isEmpty() ? RegionF(w->contentsRect()) : (w->decoration() ? content->translated(w->contentsRect().topLeft()) : *content) & w->contentsRect();
    if (w->decorationHasAlpha() && w->decoration() && !w->decoration()->blurRegion().isNull())
        region += (RegionF(w->decoration()->rect()) - w->contentsRect()).intersected(RegionF(w->decoration()->blurRegion()));
    if (region.isEmpty()) return false;
    const RectF r = region.boundingRect();
    const QPointF off = w->pos() - pictureOf(w).topLeft();
    out.rect = QRectF((r.x() + off.x()) * scale, (r.y() + off.y()) * scale, r.width() * scale, r.height() * scale);
    out.radius = w->window()->borderRadius().topLeft() * scale;
    out.offset = m_blur.offset;
    out.color = m_color;
    return true;
}
void Stage::present(const RenderTarget &target, const RenderViewport &viewport, Tex picture, bool blend, float opacity)
{
    if (!picture) return;
    GLShader *shader = ShaderManager::instance()->shader(ShaderTrait::MapTexture | ShaderTrait::Modulate | ShaderTrait::TransformColorspace);
    ShaderBinder binder(shader);
    const RectF r = viewport.renderRect().scaled(viewport.scale());
    const float x = r.x(), y = r.y(), x2 = x + r.width(), y2 = y + r.height(), top = picture.flip ? 1 : 0;
    const GLVertex2D a{{x, y}, {0, top}}, b{{x2, y}, {1, top}}, c{{x2, y2}, {1, 1 - top}}, d{{x, y2}, {0, 1 - top}};
    GLVertexBuffer *vbo = GLVertexBuffer::streamingBuffer();
    vbo->reset();
    vbo->setAttribLayout(std::span(GLVertexBuffer::GLVertex2DLayout), sizeof(GLVertex2D));
    const auto map = vbo->map<GLVertex2D>(6);
    if (!map) return;
    std::ranges::copy(std::array{a, c, d, a, b, c}, map->begin());
    vbo->unmap();
    vbo->bindArrays();
    shader->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, viewport.projectionMatrix());
    shader->setUniform(GLShader::Vec4Uniform::ModulationConstant, QVector4D(opacity, opacity, opacity, opacity));
    shader->setColorspaceUniforms(ColorDescription::sRGB, target.colorDescription(), RenderingIntent::Perceptual);
    if (blend) { glEnable(GL_BLEND); glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA); } else glDisable(GL_BLEND);
    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, picture.id);
    vbo->draw(GL_TRIANGLES, 0, 6);
    glBindTexture(GL_TEXTURE_2D, 0);
    glDisable(GL_BLEND);
    vbo->unbindArrays();
}

void Clock::readSettings() { const double f = effects->animationTimeFactor(); m_factor = f > 0 ? 1 / f : 1000; }
float Clock::next(const ScreenPrePaintData &data)
{
    using ms = std::chrono::duration<float, std::milli>;
    const std::chrono::nanoseconds now = data.view ? data.view->nextPresentationTimestamp() : std::chrono::steady_clock::now().time_since_epoch();
    // A picture that comes late goes on where the last one was: a jump is worse than a moment more
    const float most = 1000000.f / std::min(60000u, data.view && data.view->refreshRate() ? data.view->refreshRate() : 60000u);
    const float past = m_last ? ms(now - *m_last).count() : most;
    if (!m_last || now > *m_last) m_last = now;
    return std::clamp(past, 0.f, most) * m_factor;
}
KConfigGroup effectConfig(const char *name)
{
    effects->config()->reparseConfiguration();
    return effects->config()->group(QLatin1String("Effect-") + QLatin1String(name));
}
QAction *shortcut(Effect *effect, const QString &name, const QString &text, const QList<QKeySequence> &keys, const std::function<void()> &action)
{
    auto a = new QAction(effect);
    a->setObjectName(name);
    a->setText(text);
    KGlobalAccel::self()->setDefaultShortcut(a, keys);
    KGlobalAccel::self()->setShortcut(a, keys);
    QObject::connect(a, &QAction::triggered, effect, action);
    return a;
}
Qt::KeyboardModifiers modifiers(const QString &keys)
{
    Qt::KeyboardModifiers m;
    for (const auto &[name, one] : {std::pair{"Ctrl", Qt::ControlModifier}, {"Alt", Qt::AltModifier}, {"Shift", Qt::ShiftModifier}, {"Meta", Qt::MetaModifier}}) if (keys.contains(QLatin1String(name))) m |= one;
    return m;
}
void gesture(Effect *effect, QPointer<QAction> &old, const QString &keys, Qt::MouseButton button, const std::function<void()> &action)
{
    if (old && old->objectName() == keys) return;
    delete old; // KWin forgets it with that
    // One key alone belongs to the programs, or to KWin for moving windows
    if (const auto m = modifiers(keys); qPopulationCount(uint(m)) > 1) {
        old = new QAction(effect);
        old->setObjectName(keys);
        QObject::connect(old, &QAction::triggered, effect, action);
        effects->registerPointerShortcut(m, button, old);
    }
}
QString tryEffect(const Effect *effect, const QString &parameter)
{
    if (!parameter.startsWith(QLatin1String("try"))) return QString();
    QMetaObject::invokeMethod(const_cast<Effect *>(effect), "tryOut", Qt::QueuedConnection, Q_ARG(QString, parameter.mid(4)));
    return QStringLiteral("ok");
}
bool shownOn(const EffectWindow *w, VirtualDesktop *desktop)
{
    return w->isOnDesktop(desktop) && w->isOnCurrentActivity() && !w->isMinimized() && !w->isHidden() && !w->isHiddenByShowDesktop();
}
bool animated(const EffectWindow *w)
{
    const QString c = w->windowClass();
    if (c.startsWith(QLatin1String("plasmashell")) || c.startsWith(QLatin1String("ksplash")) || c.startsWith(QLatin1String("ksmserver")) || c.contains(QLatin1String("spectacle"))) return w->hasDecoration();
    if (w->hasDecoration()) return true;
    if (w->isPopupWindow() || w->isLockScreen() || w->isOutline() || w->isSpecialWindow() || (w->isX11Client() && !w->isManaged())) return false;
    return w->isNormalWindow() || w->isDialog();
}
EffectWindow *windowAt(const QPointF &pos)
{
    const auto all = effects->stackingOrder();
    for (auto it = all.rbegin(); it != all.rend(); ++it) {
        EffectWindow *w = *it;
        if (w->isDeleted() || !shownOn(w, effects->currentDesktop()) || !w->frameGeometry().contains(pos)) continue;
        return w->isNormalWindow() || w->isDialog() || w->isUtility() ? w : nullptr;
    }
    return nullptr;
}
void paintOne(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w)
{
    WindowPaintData data;
    (void)effects->paintWindow(target, viewport, w, Effect::PAINT_WINDOW_TRANSLUCENT | Effect::PAINT_WINDOW_TRANSFORMED, Region::infinite(), data);
}

FullEffect::FullEffect()
    : m_stage(this)
{
    connect(effects, &EffectsHandler::windowAdded, this, [this](EffectWindow *w) { if (m_on) hold(w); });
    connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { m_held.erase(w); });
    connect(effects, &EffectsHandler::screenAboutToLock, this, [this] { stop(); });
}
FullEffect::~FullEffect()
{
    if (effects->activeFullScreenEffect() == this) effects->setActiveFullScreenEffect(nullptr);
}
void FullEffect::reconfigure(ReconfigureFlags) { m_stage.readSettings(); m_clock.readSettings(); }
void FullEffect::hold(EffectWindow *w)
{
    auto &refs = m_held[w];
    refs.clear();
    refs.emplace_back(w, EffectWindow::PAINT_DISABLED_BY_DESKTOP);
    if (m_minimizedToo) refs.emplace_back(w, EffectWindow::PAINT_DISABLED_BY_MINIMIZE);
    // KWin's blur goes on under an effect for the whole screen only where it is told to
    w->setData(WindowForceBlurRole, QVariant(true));
    w->setData(WindowForceBackgroundContrastRole, QVariant(true));
}
bool FullEffect::start(bool minimizedToo)
{
    if (m_on) return true;
    if (effects->isScreenLocked() || (effects->activeFullScreenEffect() && effects->activeFullScreenEffect() != this)) return false;
    m_stage.readSettings(); // the settings of KWin's blur tell only that one
    m_on = m_alive = true;
    m_minimizedToo = minimizedToo;
    effects->setActiveFullScreenEffect(this);
    for (EffectWindow *w : effects->stackingOrder()) hold(w);
    m_clock.stop();
    m_waits = 0;
    m_seen.clear();
    m_waiting = true; // the first picture is how it was
    effects->addRepaintFull();
    return true;
}
void FullEffect::stop()
{
    if (!m_on) return;
    m_on = false;
    for (auto &[w, refs] : m_held) { w->setData(WindowForceBlurRole, QVariant()); w->setData(WindowForceBackgroundContrastRole, QVariant()); }
    m_held.clear();
    if (effects->activeFullScreenEffect() == this) effects->setActiveFullScreenEffect(nullptr);
    m_stage.rest();
    stopped();
    effects->addRepaintFull();
}
void FullEffect::prePaintScreen(ScreenPrePaintData &data)
{
    if (m_on) {
        data.mask |= PAINT_SCREEN_TRANSFORMED;
        m_fresh.clear();
        m_quiet = m_stage.quiet();
        const float ms = m_clock.next(data);
        m_alive = (m_waiting || step(ms)) && m_on;
    }
    effects->prePaintScreen(data);
}
bool FullEffect::paintScreen(const RenderTarget &target, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen)
{
    if (!m_on) return effects->paintScreen(target, viewport, mask, region, screen);
    // Never for long, whatever the reason
    m_waited = m_waiting && m_waits < 20;
    m_waits = m_waiting ? m_waits + 1 : 0;
    m_waiting = false; m_spent = 0; ++m_frame;
    draw(target, viewport, screen);
    return true;
}
void FullEffect::postPaintScreen()
{
    if (m_on) {
        if (m_alive) effects->addRepaintFull(); else stop();
    }
    effects->postPaintScreen();
}
Tex FullEffect::desktop(const std::string &name, VirtualDesktop *d, LogicalOutput *screen, qreal scale, const std::function<bool(EffectWindow *)> &which, bool mipmap, bool must)
{
    const RectF area(screen->geometry());
    std::vector<EffectWindow *> windows;
    for (EffectWindow *w : effects->stackingOrder()) {
        if (!(which ? which(w) : shownOn(w, d)) || !w->expandedGeometry().intersects(area)) continue;
        windows.push_back(w);
    }
    auto what = m_stage.look(area, scale, windows);
    if (m_quiet) if (const Tex t = m_stage.same(name, what)) { m_seen[name] = m_frame; return t; }
    // At 60 pictures a second there are 16 ms for one. A desktop full of glass can need most of that alone
    const float cost = m_stage.cost(name);
    const bool full = m_spent > 0 && m_spent + cost > 7;
    if (const auto seen = m_seen.find(name); seen != m_seen.end() && (full || m_waited || // what is missing goes first
         m_frame - seen->second < (cost > 8 ? 30 : std::ceil(cost / 4))))
        if (const Tex t = m_stage.old(name, area, scale)) return t;
    if (full && !must && m_waits < 20) { m_waiting = true; return {}; }
    m_spent += cost; m_seen[name] = m_frame;
    m_fresh.insert(name);
    const Tex t = m_stage.shoot(name, area, scale, [&](const RenderTarget &target, const RenderViewport &viewport) { for (EffectWindow *w : windows) paintOne(target, viewport, w); }, mipmap);
    if (m_quiet) m_stage.made(name, std::move(what));
    return t;
}
}
#include "moc_stage.cpp"
