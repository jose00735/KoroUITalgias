// Compiz Fusion's motion blur: what moves leaves a trail
// SPDX-License-Identifier: GPL-2.0-or-later
#include "stage.h"

#include <QTimer>
#include <cmath>

namespace KWin
{
class KorouiMotionBlur : public Effect
{
    Q_OBJECT
public:
    KorouiMotionBlur()
        : m_stage(this)
    {
        reconfigure(ReconfigureAll);
        m_stage.warm();
        const auto watch = [this](EffectWindow *w) { connect(w, &EffectWindow::windowStepUserMovedResized, this, [this] { wake(); }); connect(w, &EffectWindow::windowStartUserMovedResized, this, [this] { wake(); }); };
        connect(effects, &EffectsHandler::windowAdded, this, watch);
        for (EffectWindow *w : effects->stackingOrder()) watch(w);
        connect(effects, &EffectsHandler::hasActiveFullScreenEffectChanged, this, [this] { if (m_screen) wake(); });
        connect(effects, &EffectsHandler::screenRemoved, this, [this] { m_on = false; m_stage.rest(); });
    }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags) override
    {
        const KConfigGroup c = effectConfig("koroui_motionblur");
        m_strength = std::clamp(c.readEntry("Strength", 50), 0, 100) / 100.f;
        m_screen = c.readEntry("WholeScreen", true);
    }
    // Before all the others: they are part of what is blurred
    int requestedEffectChainPosition() const override { return 5; }
    bool isActive() const override { return m_on && !effects->isScreenLocked(); }
    void prePaintScreen(ScreenPrePaintData &data) override
    {
        data.mask |= PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS;
        m_ms = m_clock.next(data);
        m_left -= m_ms;
        if (m_screen && effects->hasActiveFullScreenEffect()) m_left = std::max(m_left, 300.f);
        effects->prePaintScreen(data);
    }
    bool paintScreen(const RenderTarget &target, const RenderViewport &viewport, int mask, const Region &, LogicalOutput *screen) override
    {
        const std::string name = "trail" + std::to_string(quintptr(screen));
        const Tex now = m_stage.shoot("now", viewport.renderRect(), viewport.scale(), [&](const RenderTarget &t, const RenderViewport &v) {
            // Only what moves is painted again. Rain and the like is painted by an effect after this one
            const bool weather = effects->isEffectActive(QStringLiteral("koroui_elements"));
            if (weather || !m_stage.layered(t, v, screen, [this](EffectWindow *w) { return w == m_tried || w->isUserMove() || w->isUserResize(); }, true)) (void)effects->paintScreen(t, v, mask, Region::infinite(), screen);
        });
        Koro::Painter &p = m_stage.paint();
        p.enter();
        const bool fresh = m_seen.insert(screen).second;
        bool first = fresh || !p.has(name);
        // Finer steps than the screen has: otherwise the end of the trail never goes away
        if (first) p.begin(name, now.w, now.h, false); else p.again(name);
        Koro::Target &t = p.target(name);
        if (t.format != GL_RGBA16F || t.w != now.w || t.h != now.h) { t.make(now.w, now.h, 1, false, GL_RGBA16F); first = true; }
        glBindFramebuffer(GL_FRAMEBUFFER, t.fbo); glViewport(0, 0, now.w, now.h);
        // How much of the older pictures stays. It fades away at the end, so that nothing jumps
        const float keep = first ? 0 : std::pow(0.55f + 0.4f * m_strength, std::max(1.f, m_ms) / 16) * (m_strength > 0) * std::min(1.f, std::max(0.f, m_left) / 150);
        glEnable(GL_BLEND); glBlendEquation(GL_FUNC_ADD);
        glBlendColor(0, 0, 0, 1 - keep); glBlendFunc(GL_CONSTANT_ALPHA, GL_ONE_MINUS_CONSTANT_ALPHA);
        p.copy(now, now.w, now.h);
        const Tex all = p.end();
        p.leave();
        m_stage.present(target, viewport, all, false);
        return true;
    }
    void postPaintScreen() override
    {
        if (m_left <= 0) { m_on = false; m_seen.clear(); m_stage.rest(); m_clock.stop(); }
        effects->addRepaintFull();
        effects->postPaintScreen();
    }
    QString debug(const QString &parameter) const override { return tryEffect(this, parameter); }

public Q_SLOTS:
    void tryOut(const QString &)
    {
        EffectWindow *w = effects->activeWindow(); m_tried = w; QTimer::singleShot(2600, this, [this] { m_tried = nullptr; });
        if (!w || !w->isMovable()) return;
        const QPointF home = w->pos();
        for (int k = 0; k <= 160; ++k) QTimer::singleShot(k * 15, this, [this, id = w->internalId(), home, k] {
            if (EffectWindow *w = effects->findWindow(id)) { effects->moveWindow(w, (home + QPointF(std::sin(k / 160.0 * 6.2832 * 2) * 260, 0)).toPoint()); wake(); }
        });
    }

private:
    void wake() { m_left = 450; if (!m_on) { m_on = true; m_clock.stop(); } effects->addRepaintFull(); }
    Stage m_stage;
    QPointer<EffectWindow> m_tried;
    Clock m_clock;
    std::set<LogicalOutput *> m_seen;
    float m_strength = 0.5f, m_left = 0, m_ms = 16;
    bool m_on = false, m_screen = true;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiMotionBlur, "motionblur.json", return KorouiMotionBlur::supported();, return false;)
}
#include "motionblur_effect.moc"
