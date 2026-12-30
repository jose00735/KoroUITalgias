// Compiz Fusion's Freely Transformable Windows: Ctrl+Shift and the left button turns a window, the right one scales it, the middle one puts it right again
// SPDX-License-Identifier: GPL-2.0-or-later
#include "stage.h"
#include "input_event.h"

#include <QTimer>
#include <cmath>

namespace KWin
{
class KorouiFreeWindows : public Effect
{
    Q_OBJECT
public:
    KorouiFreeWindows()
        : m_stage(this)
    {
        reconfigure(ReconfigureAll);
        m_stage.warm();
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { m_poses.erase(w); if (m_grabbed == w) letGo(); });
        connect(effects, &EffectsHandler::windowClosed, this, [this](EffectWindow *w) { if (m_grabbed == w) letGo(); });
    }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags) override
    {
        const KConfigGroup c = effectConfig("koroui_freewins");
        m_stage.readSettings(); m_clock.readSettings();
        const QString keys = c.readEntry("Grab", "Ctrl+Shift");
        gesture(this, m_keys[0], keys, Qt::LeftButton, [this] { take(1); }); gesture(this, m_keys[1], keys, Qt::RightButton, [this] { take(2); }); gesture(this, m_keys[2], keys, Qt::MiddleButton, [this] { take(3); });
        m_sensitivity = c.readEntry("Sensitivity", 100) / 100.f; m_snap = c.readEntry("Snap", false);
    }
    int requestedEffectChainPosition() const override { return 48; }
    bool isActive() const override { return !m_poses.empty() && !effects->isScreenLocked(); }
    void pointerMotion(PointerMotionEvent *e) override
    {
        const QPointF d = e->delta.isNull() ? e->position - m_pointer : e->delta;
        const auto it = m_poses.find(m_grabbed);
        if (it == m_poses.end()) return;
        Pose &p = it->second;
        const RectF f = m_grabbed->frameGeometry();
        if (m_what == 1) {
            // Near the corners it turns like a wheel, in the middle like a ball
            const QPointF c = f.center(), a = m_pointer - c, b = e->position - c;
            const float away = std::hypot(a.x() / f.width(), a.y() / f.height()) * 2;
            if (away > 0.9f) p.z += (std::atan2(b.y(), b.x()) - std::atan2(a.y(), a.x())) * 57.2958f;
            else { p.y += d.x() * 0.35f * m_sensitivity; p.x -= d.y() * 0.35f * m_sensitivity; }
        } else p.scale = std::clamp(p.scale + float(d.x() + d.y()) / 500 * m_sensitivity, 0.2f, 3.f);
        m_pointer = e->position;
        effects->addRepaintFull();
    }
    void pointerButton(PointerButtonEvent *e) override { if (e->state == PointerButtonState::Released) letGo(); }
    void pointerAxis(PointerAxisEvent *e) override { if (auto it = m_poses.find(m_grabbed); it != m_poses.end()) { it->second.scale = std::clamp(it->second.scale * (e->delta < 0 ? 1.05f : 0.95f), 0.2f, 3.f); effects->addRepaintFull(); } }
    void prePaintScreen(ScreenPrePaintData &data) override
    {
        data.mask |= PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS;
        const float ms = m_clock.next(data), k = std::exp(-ms / 90);
        m_moving = m_grabbed;
        for (auto it = m_poses.begin(); it != m_poses.end();) {
            Pose &p = it->second;
            if (p.show > 0) { p.show -= ms; const float t = std::max(0.f, p.show) / 3000 * 6.2832f; p.y = -std::sin(t) * 50; p.x = std::sin(t * 2) * 22; p.z = -std::sin(t) * 9; p.scale = 1 + 0.12f * std::sin(t * 2); m_moving = true; if (p.show <= 0) p.back = true; }
            else if (p.back) {
                p.x = std::remainder(p.x, 360.f) * k; p.y = std::remainder(p.y, 360.f) * k; p.z = std::remainder(p.z, 360.f) * k; p.scale = 1 + (p.scale - 1) * k; m_moving = true;
                if (std::abs(p.x) + std::abs(p.y) + std::abs(p.z) < 0.15f && std::abs(p.scale - 1) < 0.002f) { m_stage.forget(it->first); it->first->setData(TiltedRole, QVariant()); it = m_poses.erase(it); continue; }
            }
            ++it;
        }
        effects->prePaintScreen(data);
    }
    bool paintScreen(const RenderTarget &target, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen) override
    {
        return m_stage.layered(target, viewport, screen, [this](EffectWindow *w) { return m_poses.contains(w); }) || effects->paintScreen(target, viewport, mask, region, screen);
    }
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data) override
    {
        if (m_poses.contains(w)) { data.setTransformed(); data.setTranslucent(); }
        effects->prePaintWindow(view, w, data);
    }
    bool drawWindow(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &region, WindowPaintData &data) override
    {
        const auto it = m_poses.find(w);
        if (it == m_poses.end() || m_busy || w->data(PictureRole).toBool() || effects->activeFullScreenEffect()) return effects->drawWindow(target, viewport, w, mask, region, data);
        const qreal scale = viewport.scale();
        const Pose &pose = it->second;
        m_busy = true;
        const Tex picture = m_stage.window(w, scale);
        m_busy = false;
        Koro::Glass glass;
        const bool glassy = m_stage.glass(w, scale, glass);
        if (glassy) glass.back = m_stage.behind(target, viewport);
        const RectF v = viewport.renderRect(), f = w->frameGeometry(), r = pictureOf(w);
        const int W = std::round(v.width() * scale), H = std::round(v.height() * scale);
        const QPointF c = f.center();
        QMatrix4x4 m = Koro::pixelView(W, H);
        m.scale(scale); m.translate(c.x() - v.x() + data.xTranslation(), c.y() - v.y() + data.yTranslation());
        m.rotate(pose.z, 0, 0, 1); m.rotate(pose.y, 0, 1, 0); m.rotate(pose.x, 1, 0, 0);
        m.scale(pose.scale);
        const float x = r.x() - c.x(), y = r.y() - c.y(), x2 = x + r.width(), y2 = y + r.height();
        Koro::Painter &p = m_stage.paint();
        p.enter();
        p.begin("free", W, H);
        glClearColor(0, 0, 0, 0); glClear(GL_COLOR_BUFFER_BIT);
        Koro::Mesh mesh; Koro::quad(mesh, {x, y, 0, 0, 0}, {x2, y, 0, 1, 0}, {x2, y2, 0, 1, 1}, {x, y2, 0, 0, 1});
        Koro::Look look; look.tex = picture; look.glass = glassy && glass.back ? &glass : nullptr;
        p.draw(m, mesh, look);
        const Tex all = p.end();
        p.leave();
        m_stage.present(target, viewport, all, true, data.opacity() * w->opacity());
        return true;
    }
    void postPaintScreen() override
    {
        if (m_moving || m_poses.empty()) effects->addRepaintFull(); else m_clock.stop();
        if (m_poses.empty()) m_stage.rest();
        effects->postPaintScreen();
    }
    QString debug(const QString &parameter) const override { return tryEffect(this, parameter); }

public Q_SLOTS:
    void tryOut(const QString &) { if (EffectWindow *w = effects->activeWindow(); w && !w->isFullScreen()) { m_poses[w].show = 3000; wake(); } }

private:
    struct Pose { float x = 0, y = 0, z = 0, scale = 1, show = 0; bool back = false; };
    EffectWindow *under(const QPointF &pos) const
    {
        // A window that is turned stays where it was for the mouse, and so it is found there
        return windowAt(pos);
    }
    void take(int what)
    {
        EffectWindow *w = under(effects->cursorPos());
        if (!w || effects->activeFullScreenEffect()) return;
        if (what == 3) { if (auto it = m_poses.find(w); it != m_poses.end()) it->second.back = true; wake(); return; }
        Pose &p = m_poses[w]; p.back = false; w->setData(TiltedRole, true);
        m_grabbed = w; m_what = what; m_pointer = effects->cursorPos();
        effects->startMouseInterception(this, what == 1 ? Qt::ClosedHandCursor : Qt::SizeFDiagCursor);
        wake();
    }
    void letGo()
    {
        effects->stopMouseInterception(this);
        if (auto it = m_poses.find(m_grabbed); it != m_poses.end()) {
            Pose &p = it->second;
            if (m_snap) { p.x = std::round(p.x / 15) * 15; p.y = std::round(p.y / 15) * 15; p.z = std::round(p.z / 15) * 15; }
            if (std::abs(p.x) + std::abs(p.y) + std::abs(p.z) < 3 && std::abs(p.scale - 1) < 0.03f) p.back = true;
        }
        m_grabbed = nullptr;
        effects->addRepaintFull();
    }
    void wake() { m_clock.stop(); effects->addRepaintFull(); }
    Stage m_stage;
    QPointer<QAction> m_keys[3];
    Clock m_clock;
    std::map<EffectWindow *, Pose> m_poses;
    EffectWindow *m_grabbed = nullptr;
    QPointF m_pointer;
    float m_sensitivity = 1;
    int m_what = 0;
    bool m_busy = false, m_moving = false, m_snap = false;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiFreeWindows, "freewins.json", return KorouiFreeWindows::supported();, return false;)
}
#include "freewins_effect.moc"
