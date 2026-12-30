// Water, rain, snow and fire of Compiz Fusion in KWin
// SPDX-License-Identifier: GPL-2.0-or-later
#include "../core/elements.h"
#include "busy.h"
#include "stage.h"

#include "idledetector.h"
#include "input.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QTimer>
#include <cmath>
#include <random>

namespace KWin
{
class KorouiElements : public Effect
{
    Q_OBJECT
public:
    KorouiElements()
        : m_stage(this), m_busy(this)
    {
        connect(effects, &EffectsHandler::windowDataChanged, this, [this](EffectWindow *w, int role) { if (role == WindowForceBlurRole) { if (w->data(role).toBool()) m_glass.insert(w); else m_glass.remove(w); } });
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { m_glass.remove(w); });
        reconfigure(ReconfigureAll);
        m_stage.warm();
        QTimer::singleShot(1700, this, [this] { if (effects->makeOpenGLContextCurrent()) Koro::Water::warm(m_stage.paint()); });
        shortcut(this, QStringLiteral("KorouiSnow"), QStringLiteral("KoroUITalgias: Snow"), {}, [this] { m_snowing = !m_snowing; m_raining = false; effects->addRepaintFull(); }); // one weather at a time
        shortcut(this, QStringLiteral("KorouiRain"), QStringLiteral("KoroUITalgias: Rain"), {}, [this] { m_raining = !m_raining; m_snowing = false; effects->addRepaintFull(); });
        shortcut(this, QStringLiteral("KorouiFireOut"), QStringLiteral("KoroUITalgias: Put Out the Fire"), {Qt::META | Qt::SHIFT | Qt::Key_C}, [this] { m_fire.clear(); effects->addRepaintFull(); });
        shortcut(this, QStringLiteral("KorouiSaver"), QStringLiteral("KoroUITalgias: Start the Screen Saver"), {}, [this] { QTimer::singleShot(600, this, [this] { save(true); }); });
        connect(effects, &EffectsHandler::screenAboutToLock, this, [this] { back(); });
        connect(effects, &EffectsHandler::mouseChanged, this, [this](const QPointF &pos, const QPointF &old, Qt::MouseButtons buttons, Qt::MouseButtons, Qt::KeyboardModifiers keys) {
            if (m_drawing && !(buttons & Qt::LeftButton)) m_drawing = false;
            if (pos == old) return;
            if (m_drawing) { m_burnt = 0; m_fire.line(local(old), local(pos)); effects->addRepaintFull(); }
            if (m_waterOn && m_waterKeys && (keys & ~Qt::KeypadModifier) == m_waterKeys) { m_water.line(part(old), part(pos)); effects->addRepaintFull(); }
        });
    }
    ~KorouiElements() override { m_busy.hold(false); if (m_saver) { turn(false); effects->showCursor(); } }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags) override
    {
        const KConfigGroup c = effectConfig("koroui_elements");
        gesture(this, m_paint, c.readEntry("FireKeys", "Meta+Shift"), Qt::LeftButton, [this] { if (m_fireOn) { m_drawing = true; m_burnt = 0; m_fire.line(local(effects->cursorPos()), local(effects->cursorPos())); effects->addRepaintFull(); } });
        m_waterKeys = modifiers(c.readEntry("WaterKeys", "Ctrl+Meta"));
        m_saverKind = std::clamp(c.readEntry("SaverKind", 0), 0, 5); m_saverDim = std::clamp(c.readEntry("SaverDim", 0), 0, 90) / 100.f;
        const double after = c.readEntry("SaverOn", false) ? std::clamp(c.readEntry("SaverAfter", 1.0), 0.05, 240.0) : 0;
        const bool polite = c.readEntry("SaverBusy", true);
        if (after != m_after || polite != m_polite) {
            m_after = after; m_polite = polite; m_away = false; back(); m_idle.reset();
            if (after > 0 && input()) {
                m_idle = std::make_unique<IdleDetector>(std::chrono::milliseconds(qint64(after * 60000)), polite ? IdleDetector::OperatingMode::FollowsInhibitors : IdleDetector::OperatingMode::IgnoresInhibitors);
                connect(m_idle.get(), &IdleDetector::idle, this, [this] { m_away = true; ask(); });
                connect(m_idle.get(), &IdleDetector::resumed, this, [this] { m_away = false; back(); });
            }
        }
        m_waterOn = c.readEntry("Water", true); m_strength = c.readEntry("Strength", 50) / 50.f;
        m_raining = c.readEntry("RainOn", false); m_rainAmount = c.readEntry("Rain", 50) / 50.f;
        m_snowing = c.readEntry("SnowOn", false) && !m_raining; m_flakes = std::clamp(c.readEntry("Flakes", 1500), 10, 10000); m_flakeSize = c.readEntry("FlakeSize", 10); m_snowSpeed = c.readEntry("SnowSpeed", 100) / 100.f; m_front = c.readEntry("SnowInFront", false);
        m_fireOn = c.readEntry("Fire", true); m_fireSize = c.readEntry("FireSize", 15); m_mystical = c.readEntry("Mystical", false); m_fire.background = c.readEntry("FireDim", 0); m_fireTime = c.readEntry("FireTime", 10);
        effects->addRepaintFull();
    }
    int requestedEffectChainPosition() const override { return 6; }
    // A glass window that another effect moves: KWin makes all pictures for its blur anew when the blurred place is a pixel larger or smaller,
    // which at 165 % happens in almost every frame. In whole steps the size stays
    bool paintWindow(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &region, WindowPaintData &data) override
    {
        if (m_glass.contains(w) && data.xScale() == 1 && data.yScale() == 1) { data.setXTranslation(std::round(data.xTranslation())); data.setYTranslation(std::round(data.yTranslation())); }
        return effects->paintWindow(target, viewport, w, mask, region, data);
    }
    bool isActive() const override { return !effects->isScreenLocked() && (!m_glass.isEmpty() || works()); }
    bool works() const
    {
        // A game or a film has the graphics card for itself
        return m_fire.burning() || !m_water.calm() || m_saver || m_fade > 0 || ((m_snowing || m_raining) && !alone());
    }
    void prePaintScreen(ScreenPrePaintData &data) override
    {
        m_working = works();
        if (!m_working) { effects->prePaintScreen(data); return; }
        data.mask |= PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS;
        const QSizeF all = size();
        const float ms = m_clock.next(data), w = all.width(), h = all.height();
        m_fade = std::clamp(m_fade + (m_saver ? ms : -ms) / 900, 0.f, 1.f);
        if (m_fade <= 0) m_shown = false;
        if (m_saver && m_kind == Pool && (m_next -= ms) <= 0) { // drops here and there, now and then a finger drawn through it
            const auto r = [this](float a, float b) { return a + (b - a) * (m_random() % 10000) / 10000.f; };
            const QPointF at(r(0.05f, 0.95f), r(0.05f, 0.95f));
            if (m_random() % 6 == 0) m_water.line(at, at + QPointF(r(-0.2f, 0.2f), r(-0.2f, 0.2f))); else m_water.drop(at.x(), at.y(), r(0.4f, 1));
            m_next = r(250, 1100);
        }
        if (m_saver && m_kind == Flame) { // a flame that wanders over the screen
            const auto at = [&](double t) { return QPointF(w * (0.5 + 0.4 * std::sin(t * 0.37)), h * (0.55 + 0.33 * std::sin(t * 0.53 + 1))); };
            m_fire.line(at(m_flame), at(m_flame + ms / 1000)); m_flame += ms / 1000; m_fire.keep(90); m_burnt = 0;
        }
        if (snows()) m_snow.step(w, h, ms, m_flakes, m_flakeSize, m_snowSpeed);
        if (rains()) m_rain.step(w, h, ms, m_rainAmount, &m_water);
        if (m_fire.burning()) { m_burnt += ms; if (m_fireTime > 0 && !m_drawing && m_burnt > m_fireTime * 1000) m_fire.clear(); m_burning = m_fire.step(h, ms, m_fireSize, m_mystical); }
        m_ms += ms;
        effects->prePaintScreen(data);
    }
    bool paintScreen(const RenderTarget &target, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen) override
    {
        if (!m_working) return effects->paintScreen(target, viewport, mask, region, screen);
        Koro::Painter &p = m_stage.paint();
        const QSizeF all = size();
        const qreal scale = viewport.scale();
        const RectF r = viewport.renderRect();
        const bool full = effects->activeFullScreenEffect(), wet = !m_water.calm();
        std::vector<EffectWindow *> windows;
        for (EffectWindow *w : effects->stackingOrder()) if (shownOn(w, effects->currentDesktop(screen)) && w->expandedGeometry().intersects(r)) windows.push_back(w);
        // While nothing moves, the desktop is painted once and not for every drop
        const bool quiet = !full && m_stage.quiet();
        const std::string id = std::to_string(quintptr(screen));
        Tex scene;
        if (wet || quiet) {
            auto what = m_stage.look(r, scale, windows);
            if (quiet) scene = m_stage.same("scene" + id, what);
            if (!scene) {
                scene = m_stage.shoot("scene" + id, r, scale, [&](const RenderTarget &t, const RenderViewport &v) { (void)effects->paintScreen(t, v, mask, Region::infinite(), screen); });
                if (quiet) m_stage.made("scene" + id, std::move(what));
            }
        }
        if (wet) {
            // One pool for all screens; each shows its part
            m_water.step(p, all.width(), all.height(), m_ms);
            p.enter();
            p.begin("wet", scene.w, scene.h, false);
            const RectF whole(effects->virtualScreenGeometry());
            m_water.draw(p, scene, scene.w, scene.h, m_strength, QRectF((r.x() - whole.x()) / whole.width(), (r.y() - whole.y()) / whole.height(), r.width() / whole.width(), r.height() / whole.height()));
            const Tex wet = p.end();
            p.leave();
            m_stage.present(target, viewport, wet, false);
        } else if (scene) m_stage.present(target, viewport, scene, false);
        else if (!effects->paintScreen(target, viewport, mask, region, screen)) return false;
        m_ms = 0;
        // Behind the windows: where one is, no snow. Not while another effect moves them about
        Tex cover;
        if (m_snowing && !m_front && !m_shown && !full) {
            std::erase_if(windows, [](EffectWindow *w) { return w->isDesktop(); });
            auto what = m_stage.look(r, scale, windows);
            if (quiet) cover = m_stage.same("cover" + id, what);
            if (!cover) {
                cover = m_stage.shoot("cover" + id, r, scale, [&](const RenderTarget &t, const RenderViewport &v) {
                    for (EffectWindow *w : windows) {
                        const QVariant force = w->data(WindowForceBlurRole);
                        w->setData(WindowForceBlurRole, QVariant());
                        WindowPaintData data; (void)effects->paintWindow(t, v, w, PAINT_WINDOW_TRANSFORMED | PAINT_WINDOW_TRANSLUCENT, Region::infinite(), data);
                        w->setData(WindowForceBlurRole, force);
                    }
                });
                if (quiet) m_stage.made("cover" + id, std::move(what));
            }
        }
        const bool snow = snows(), rain = rains();
        if (snow || rain || m_burning || (m_shown && m_saverDim > 0)) over(target, viewport, cover, [&](Koro::Painter &p, float w, float h) {
            if (m_shown && m_saverDim > 0) { Koro::Mesh m; const float a = m_saverDim * m_fade; Koro::quad(m, {0, 0, 0, 0, 0, 0, 0, 0, a}, {w, 0, 0, 0, 0, 0, 0, 0, a}, {w, h, 0, 0, 0, 0, 0, 0, a}, {0, h, 0, 0, 0, 0, 0, 0, a}); p.draw(Koro::pixelView(w, h), m, {}); }
            if (snow) m_snow.draw(p, w, h);
            if (rain) m_rain.draw(p, w, h);
            if (m_burning) m_fire.draw(p, w, h);
        });
        return true;
    }
    void postPaintScreen() override
    {
        if (!m_working) { effects->postPaintScreen(); return; }
        effects->addRepaintFull();
        effects->postPaintScreen();
        if (!m_fire.burning()) m_burning = false;
        if (m_water.calm() && !snows() && !rains() && !m_burning) { m_water.stop(); m_stage.rest(); m_clock.stop(); }
    }
    QString debug(const QString &parameter) const override { return tryEffect(this, parameter); }

public Q_SLOTS:
    void tryOut(const QString &what)
    {
        m_clock.stop();
        const QSizeF s = size();
        if (what.startsWith(QLatin1String("saver"))) { if (m_saver) return; bool one = false; const int kind = what.section(QLatin1Char(' '), 1).toInt(&one), usual = m_saverKind; if (one) m_saverKind = std::clamp(kind, 0, 5); save(true); m_saverKind = usual; QTimer::singleShot(m_kind == Turning ? 9000 : 5500, this, [this] { if (!m_away) save(false); }); return; }
        if (what == QLatin1String("snow") || what == QLatin1String("rain")) {
            bool &on = what == QLatin1String("snow") ? m_snowing : m_raining;
            if (!on) { on = true; QTimer::singleShot(6000, this, [this] { reconfigure(ReconfigureAll); }); }
        } else for (int k = 0; k < 120; ++k) QTimer::singleShot(k * 20, this, [this, s, k, what] {
            const auto at = [&](float t) { t *= 6.2832f / 120; return QPointF(0.5 + 0.3 * std::sin(t), 0.5 + 0.25 * std::sin(2 * t)); };
            const QPointF a = at(k), b = at(k + 1);
            if (what == QLatin1String("water")) m_water.line(a, b);
            else { m_burnt = 0; m_fire.line(QPointF(a.x() * s.width(), a.y() * s.height()), QPointF(b.x() * s.width(), b.y() * s.height())); if (k == 119) QTimer::singleShot(1500, this, [this] { m_fire.clear(); }); }
            effects->addRepaintFull();
        });
        effects->addRepaintFull();
    }

private:
    bool alone() const { const EffectWindow *w = effects->activeWindow(); return w && w->isFullScreen() && !effects->activeFullScreenEffect(); }
    // The screen saver is the only weather while it is there
    bool snows() const { return m_shown ? m_kind == Flakes : m_snowing; }
    bool rains() const { return m_shown ? m_kind == Drops : m_raining; }
    enum Kind { Drops, Flakes, Pool, Flame, Turning, Any };
    bool turn(bool on) // the cube is an effect of its own
    {
        bool done = false;
        if (Effect *cube = effects->findEffect(QStringLiteral("koroui_cube"))) QMetaObject::invokeMethod(cube, "saver", Qt::DirectConnection, Q_RETURN_ARG(bool, done), Q_ARG(bool, on));
        return done;
    }
    void back() { m_busy.cancel(); m_busy.hold(false); save(false); }
    // Nobody is there. Films and calls tell KWin or the power management that the screen is needed; for those that do not, see busy.h
    void ask()
    {
        if (!m_away) return;
        if (!m_polite) { save(true); return; }
        m_busy.look([this](Busy::Answer busy) {
            if (!m_away) return;
            const auto again = [this](int ms) { QTimer::singleShot(ms, this, [this, round = ++m_round] { if (round == m_round) ask(); }); };
            const bool other = alone() || (effects->activeFullScreenEffect() && !(m_saver && m_kind == Turning));
            m_busy.hold(busy == Busy::Yes); // Plasma does not lock in the middle of it either
            // It goes on looking while the screen saver is there: a film may begin by itself
            if (busy != Busy::No || other) { save(false); return again(7000); }
            if (m_saver) return again(4000);
            QDBusMessage m = QDBusMessage::createMethodCall(QStringLiteral("org.kde.Solid.PowerManagement"), QStringLiteral("/org/kde/Solid/PowerManagement/PolicyAgent"), QStringLiteral("org.kde.Solid.PowerManagement.PolicyAgent"), QStringLiteral("HasInhibition"));
            m << uint(4); // ChangeScreenSettings
            m.setAutoStartService(false);
            auto w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m, 3000), this);
            connect(w, &QDBusPendingCallWatcher::finished, this, [this, again](QDBusPendingCallWatcher *w) {
                const QDBusPendingReply<bool> r = *w; w->deleteLater();
                if (!m_away) return;
                if (!(r.isValid() && r.value())) save(true);
                again(4000);
            });
        });
    }
    void save(bool on)
    {
        if (on == m_saver || (on && effects->isScreenLocked())) return;
        m_saver = on;
        if (on) {
            m_kind = m_saverKind == Any ? Kind(m_random() % 5) : Kind(m_saverKind);
            if (m_kind == Turning && !turn(true)) m_kind = Drops; // no cube, or only one desktop
            m_next = 0;
            m_shown = true; m_clock.stop(); effects->hideCursor();
        } else {
            if (m_kind == Turning) turn(false);
            if (m_kind == Flame) m_fire.clear();
            effects->showCursor();
        }
        if (!on && effects->isScreenLocked()) { m_shown = false; m_fade = 0; }
        effects->addRepaintFull();
    }
    static QSizeF size() { return QSizeF(effects->virtualScreenSize()); }
    static QPointF local(const QPointF &p) { return p - QPointF(effects->virtualScreenGeometry().topLeft()); }
    static QPointF part(const QPointF &p) { const QPointF q = local(p); const QSizeF s = size(); return QPointF(q.x() / s.width(), q.y() / s.height()); }
    void over(const RenderTarget &target, const RenderViewport &viewport, Tex cover, const std::function<void(Koro::Painter &, float, float)> &how)
    {
        // The drawing is for all screens together; the view is moved to this one
        const QSizeF all = size();
        const qreal scale = viewport.scale();
        const QPointF off = QPointF(viewport.renderRect().topLeft()) - QPointF(effects->virtualScreenGeometry().topLeft());
        Koro::Painter &p = m_stage.paint();
        const int W = std::round(viewport.renderRect().width() * scale), H = std::round(viewport.renderRect().height() * scale);
        p.enter();
        p.begin("over", W, H, false);
        glClearColor(0, 0, 0, 0); glClear(GL_COLOR_BUFFER_BIT);
        const int w = std::round(all.width() * scale), h = std::round(all.height() * scale);
        glViewport(-std::round(off.x() * scale), H - h + int(std::round(off.y() * scale)), w, h);
        how(p, all.width(), all.height());
        if (cover) { glEnable(GL_BLEND); glDisable(GL_DEPTH_TEST); glBlendFunc(GL_ZERO, GL_ONE_MINUS_SRC_ALPHA); p.copy(cover, W, H); }
        const Tex t = p.end();
        p.leave();
        m_stage.present(target, viewport, t, true, m_shown ? m_fade : 1);
    }
    Stage m_stage;
    Busy m_busy;
    Clock m_clock;
    Koro::Water m_water; Koro::Snow m_snow; Koro::Rain m_rain; Koro::Fire m_fire;
    bool m_waterOn = true, m_raining = false, m_snowing = false, m_front = false, m_fireOn = true, m_mystical = false, m_drawing = false, m_burning = false;
    float m_strength = 1, m_rainAmount = 1, m_flakeSize = 10, m_snowSpeed = 1, m_fireSize = 15, m_fireTime = 10, m_burnt = 0, m_ms = 0;
    int m_flakes = 1500;
    QPointer<QAction> m_paint;
    Qt::KeyboardModifiers m_waterKeys;
    std::unique_ptr<IdleDetector> m_idle;
    double m_after = 0;
    float m_fade = 0, m_saverDim = 0;
    bool m_away = false, m_saver = false, m_shown = false, m_polite = true; // m_shown: also while it fades away
    bool m_working = false;
    QSet<EffectWindow *> m_glass;
    int m_saverKind = 0, m_round = 0;
    Kind m_kind = Drops;
    float m_next = 0;
    double m_flame = 0;
    std::mt19937 m_random{std::random_device{}()};
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiElements, "elements.json", return KorouiElements::supported();, return false;)
}
#include "elements_effect.moc"
