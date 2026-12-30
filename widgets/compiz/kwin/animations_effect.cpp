// The window animations of Compiz Fusion in KWin
// SPDX-License-Identifier: GPL-2.0-or-later
#include "../core/anims.h"
#include "stage.h"

namespace KWin
{
class KorouiAnimations : public Effect
{
    Q_OBJECT
public:
    KorouiAnimations()
        : m_stage(this)
    {
        reconfigure(ReconfigureAll);
        m_stage.warm();
        connect(effects, &EffectsHandler::windowAdded, this, [this](EffectWindow *w) {
            watch(w);
            if (animated(w) && !effects->activeFullScreenEffect() && free(w, WindowAddedGrabRole) && w->isOnCurrentDesktop() && !w->isMinimized()) play(w, Koro::Event::Open);
        });
        connect(effects, &EffectsHandler::windowClosed, this, [this](EffectWindow *w) {
            if (animated(w) && !effects->activeFullScreenEffect() && !w->skipsCloseAnimation() && free(w, WindowClosedGrabRole) && w->isOnCurrentDesktop() && !w->isMinimized()) play(w, Koro::Event::Close);
        });
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { drop(w); });
        for (EffectWindow *w : effects->stackingOrder()) watch(w);
    }
    ~KorouiAnimations() override { end(); }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags) override
    {
        const KConfigGroup c = effectConfig("koroui_animations");
        m_stage.readSettings();
        m_name[0] = c.readEntry("Open", "glide"); m_name[1] = c.readEntry("Close", "burn"); m_name[2] = m_name[3] = c.readEntry("Minimize", "magiclamp");
        const double f = effects->animationTimeFactor();
        m_factor = c.readEntry("Duration", 100) / 100.0 * f;
        // Other animations leave the windows alone that this one takes care of
        for (EffectWindow *w : effects->stackingOrder()) grab(w);
    }
    int requestedEffectChainPosition() const override { return 45; }
    bool isActive() const override { return !m_running.empty(); }
    void prePaintScreen(ScreenPrePaintData &data) override
    {
        data.mask |= PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS;
        const float ms = m_clock.next(data);
        for (auto &[w, one] : m_running) {
            one.time = std::min(1.f, one.time + ms / one.length);
            one.drawing = {};
            one.alive = one.animation->step(one.time, ms, one.drawing);
        }
        effects->prePaintScreen(data);
    }
    bool paintScreen(const RenderTarget &target, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen) override
    {
        return m_stage.layered(target, viewport, screen, [this](EffectWindow *w) { return m_running.contains(w); }) || effects->paintScreen(target, viewport, mask, region, screen);
    }
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data) override
    {
        if (m_running.contains(w)) { data.setTransformed(); data.setTranslucent(); }
        effects->prePaintWindow(view, w, data);
    }
    bool drawWindow(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &region, WindowPaintData &data) override
    {
        const auto it = m_running.find(w);
        if (it == m_running.end() || m_busy) return effects->drawWindow(target, viewport, w, mask, region, data);
        Running &one = it->second;
        const qreal scale = viewport.scale();
        // A closed window has no more than its last picture, and it may have glass until the end
        m_busy = true;
        if (!one.picture || !w->isDeleted()) one.picture = m_stage.window(w, scale);
        m_busy = false;
        Koro::Glass now;
        if (m_stage.glass(w, scale, now)) { one.glass = now; one.glassy = true; }
        if (one.glassy) { one.glass.back = m_stage.behind(target, viewport); one.glass.screen = true; }
        Koro::Painter &p = m_stage.paint();
        const RectF r = viewport.renderRect();
        const int W = std::round(r.width() * scale), H = std::round(r.height() * scale);
        // The animation counts in logical pixels of all screens together
        QMatrix4x4 view = Koro::pixelView(W, H);
        view.scale(scale); view.translate(-r.x(), -r.y());
        p.enter();
        p.begin("anim", W, H);
        glClearColor(0, 0, 0, 0); glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
        Koro::Look look; look.tex = one.picture; look.depth = one.drawing.depth; look.glass = one.glassy && one.glass.back ? &one.glass : nullptr;
        p.draw(view, one.drawing.window, look);
        Koro::Look dot; dot.round = true; p.draw(view, one.drawing.dark, dot); dot.add = true; p.draw(view, one.drawing.light, dot);
        const Tex all = p.end();
        p.leave();
        m_stage.present(target, viewport, all, true, w->opacity() * data.opacity());
        return true;
    }
    void postPaintScreen() override
    {
        std::vector<EffectWindow *> over;
        for (auto &[w, one] : m_running) if (!one.alive) over.push_back(w);
        for (EffectWindow *w : over) { if (w->isDeleted()) m_stage.forget(w); drop(w); }
        effects->addRepaintFull();
        if (m_running.empty()) { m_clock.stop(); m_stage.rest(); }
        effects->postPaintScreen();
    }
    QString debug(const QString &parameter) const override { return tryEffect(this, parameter); }

public Q_SLOTS:
    void tryOut(const QString &) {} // the settings open and close a window of their own

private:
    struct Running {
        EffectWindowDeletedRef keep;
        EffectWindowVisibleRef show;
        std::unique_ptr<Koro::Animation> animation;
        Koro::Drawing drawing;
        Koro::Event event;
        Tex picture;
        Koro::Glass glass;
        bool glassy = false, alive = true;
        float time = 0, length = 300;
    };
    bool wants(Koro::Event e) const { return m_name[int(e)] != QLatin1String("none"); }
    // Out of the list first: a closed window goes for good with the last one who holds it, and that comes back here
    void drop(EffectWindow *w) { const auto gone = m_running.extract(w); }
    void end() { while (!m_running.empty()) drop(m_running.begin()->first); for (EffectWindow *w : effects->stackingOrder()) for (int role : {WindowAddedGrabRole, WindowClosedGrabRole, WindowMinimizedGrabRole, WindowUnminimizedGrabRole}) if (w->data(role).value<void *>() == this) w->setData(role, QVariant()); }
    bool free(EffectWindow *w, int role) const
    {
        // Dialogs that roll out of their window have an effect of their own
        if (w->isModal() && (role == WindowAddedGrabRole || role == WindowClosedGrabRole) && effects->isEffectLoaded(QStringLiteral("sheet"))) return false;
        void *by = w->data(role).value<void *>(); return !by || by == this;
    }
    void grab(EffectWindow *w)
    {
        if (!animated(w)) return;
        const std::pair<int, Koro::Event> roles[] = {{WindowAddedGrabRole, Koro::Event::Open}, {WindowClosedGrabRole, Koro::Event::Close}, {WindowMinimizedGrabRole, Koro::Event::Minimize}, {WindowUnminimizedGrabRole, Koro::Event::Unminimize}};
        for (const auto &[role, event] : roles) if (free(w, role)) w->setData(role, wants(event) ? QVariant::fromValue(static_cast<void *>(this)) : QVariant());
    }
    void watch(EffectWindow *w)
    {
        grab(w);
        if (animated(w)) m_stage.remember(w);
        connect(w, &EffectWindow::minimizedChanged, this, [this](EffectWindow *w) {
            if (effects->activeFullScreenEffect() || !w->isOnCurrentDesktop() || !(w->isNormalWindow() || w->isDialog() || w->isUtility())) return;
            const auto e = w->isMinimized() ? Koro::Event::Minimize : Koro::Event::Unminimize;
            if (free(w, w->isMinimized() ? WindowMinimizedGrabRole : WindowUnminimizedGrabRole)) play(w, e);
        });
    }
    void play(EffectWindow *w, Koro::Event event)
    {
        // Whatever was going on with this window; a window that comes back goes on from where it is
        float from = 0;
        if (auto it = m_running.find(w); it != m_running.end()) {
            const auto was = it->second.event;
            if ((was == Koro::Event::Minimize && event == Koro::Event::Unminimize) || (was == Koro::Event::Unminimize && event == Koro::Event::Minimize)) from = 1 - it->second.time;
            drop(w);
        }
        if (!wants(event)) return;
        Koro::Scene s;
        const RectF screen(w->screen()->geometry()), frame = w->frameGeometry(), picture = pictureOf(w), icon = w->iconGeometry();
        s.w = screen.width(); s.h = screen.height(); s.event = event; s.seed = ++m_count * 7919;
        s.window = QRectF(frame.x(), frame.y(), frame.width(), frame.height()); s.picture = QRectF(picture.x(), picture.y(), picture.width(), picture.height());
        const QPointF pointer = effects->cursorPos();
        s.icon = event == Koro::Event::Open || event == Koro::Event::Close ? QRectF(pointer.x() - 15, pointer.y() - 15, 30, 30)
            : icon.width() > 0 && icon.height() > 0 ? QRectF(icon.x(), icon.y(), icon.width(), icon.height()) : QRectF(screen.center().x() - 20, screen.bottom() - 8, 40, 8);
        const QString &name = m_name[int(event)];
        const QStringList &names = Koro::Animation::names();
        const QString chosen = names.contains(name) ? name : names[m_random() % names.size()];
        Running &one = m_running[w];
        one.keep = EffectWindowDeletedRef(w);
        if (event == Koro::Event::Minimize) one.show = EffectWindowVisibleRef(w, EffectWindow::PAINT_DISABLED_BY_MINIMIZE);
        one.event = event;
        one.animation = std::make_unique<Koro::Animation>(chosen, s);
        one.length = std::max(1.0, Koro::Animation::duration(chosen) * m_factor);
        one.time = from;
        m_stage.changed(w);
        effects->addRepaintFull();
    }
    Stage m_stage;
    Clock m_clock;
    std::map<EffectWindow *, Running> m_running;
    QString m_name[4];
    double m_factor = 1;
    unsigned m_count = 0;
    std::mt19937 m_random{std::random_device{}()};
    bool m_busy = false;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiAnimations, "animations.json", return KorouiAnimations::supported();, return false;)
}
#include "animations_effect.moc"
