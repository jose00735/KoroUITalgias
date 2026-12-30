// The cube of Compiz Fusion in KWin. Every desktop is painted by KWin itself, with everything that belongs to it, blur included.
// SPDX-License-Identifier: GPL-2.0-or-later
#include "../core/cube.h"
#include "stage.h"
#include "input_event.h"

#include <QIcon>
#include <QPainter>
#include <QTimer>

namespace KWin
{
class KorouiCube : public FullEffect
{
    Q_OBJECT
public:
    KorouiCube()
    {
        reconfigure(ReconfigureAll);
        m_stage.warm(true);
        connect(effects, &EffectsHandler::desktopChanged, this, &KorouiCube::changed);
        connect(effects, &EffectsHandler::desktopChanging, this, [this](VirtualDesktop *now, QPointF offset, EffectWindow *with, LogicalOutput *output) {
            if (!begin(now, output)) return;
            m_with = with;
            m_motion.hold(index(now) + (effects->desktopGridWidth() > 1 ? offset.x() : offset.y()));
        });
        connect(effects, &EffectsHandler::desktopChangingCancelled, this, [this] { if (m_on) m_motion.turnTo(index(effects->currentDesktop(m_output))); });
        connect(effects, &EffectsHandler::desktopAdded, this, [this] { stop(); });
        connect(effects, &EffectsHandler::desktopRemoved, this, [this] { stop(); });
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { if (w == m_with) m_with = nullptr; });
        // With a key the mouse turns it until a click or the key again
        shortcut(this, QStringLiteral("KorouiCube"), QStringLiteral("KoroUITalgias: Turn the Cube Freely"), {}, [this] { m_motion.grabbed() ? letGo() : take(); });
    }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags f) override
    {
        const KConfigGroup c = effectConfig("koroui_cube");
        FullEffect::reconfigure(f);
        gesture(this, m_turn, c.readEntry("Grab", "Ctrl+Alt"), Qt::LeftButton, [this] { take(); });
        m_motion.speed = std::clamp(c.readEntry("Speed", 2.0), 0.2, 10.0);
        m_motion.acceleration = std::clamp(c.readEntry("Acceleration", 4.0), 1.0, 20.0);
        m_motion.sensitivity = c.readEntry("Sensitivity", 100) / 100.f * (c.readEntry("Invert", false) ? -1 : 1);
        m_style.shape = c.readEntry("Shape", 0);
        m_style.sky = c.readEntry("Sky", 1);
        m_style.zoom = c.readEntry("Zoom", 40) / 100.f;
        m_style.opacity = c.readEntry("Opacity", 70) / 100.f;
        m_style.alwaysClear = c.readEntry("AlwaysTransparent", false);
        m_style.caps = c.readEntry("Caps", true);
        m_style.reflection = c.readEntry("Reflection", true);
        m_style.lift = c.readEntry("Windows3D", true);
        m_style.alwaysLift = c.readEntry("Always3D", false);
        m_style.space = c.readEntry("Space", 8) / 100.f;
    }
    void pointerMotion(PointerMotionEvent *e) override 
    {
        // Tablets and remote desktops tell places, not ways
        const QPointF way = e->delta.isNull() ? e->position - m_pointer : e->delta;
        m_pointer = e->position;
        m_motion.drag(way.x(), way.y());
        effects->addRepaintFull();
    }
    void pointerButton(PointerButtonEvent *e) override { if (e->button == Qt::LeftButton && e->state == PointerButtonState::Released) letGo(); }

public Q_SLOTS:
    void tryOut(const QString &)
    {
        VirtualDesktop *home = effects->currentDesktop();
        const auto all = effects->desktops();
        if (all.size() < 2 || !begin(home, nullptr)) return;
        // Next desktop, a turn as if by hand, and home
        effects->setCurrentDesktop(all[(index(home) + 1) % all.size()]);
        QTimer::singleShot(1500, this, [this] { if (begin(effects->currentDesktop(), nullptr)) { m_motion.grab(); m_show = 1; } });
        QTimer::singleShot(4600, this, [this, id = home->id()] { m_show = 0; m_motion.release(); for (VirtualDesktop *d : effects->desktops()) if (d->id() == id) { m_motion.turnTo(index(d)); effects->setCurrentDesktop(d); } });
    }

    // Turns slowly for as long as nobody is there, and comes back to the desktop it began with
    bool saver(bool on)
    {
        if (on) {
            if (m_on || !begin(effects->currentDesktop(), nullptr)) return false;
            m_motion.grab(); m_away = 1;
        } else if (m_away > 0) {
            m_away = 0;
            m_motion.release();
            m_motion.turnTo(index(effects->currentDesktop()));
            effects->addRepaintFull();
        }
        return true;
    }

protected:
    bool step(float ms) override
    {
        m_time += ms;
        if (m_away > 0) { m_away += ms; const float much = ms / std::max(0.05f, std::abs(m_motion.sensitivity) * m_motion.speed); m_motion.drag(-0.05f * much, 0.022f * much * std::cos(m_away / 9000)); }
        if (m_show > 0) { m_show += ms; const float t = m_show / 3100; m_motion.drag(-ms * 0.22f * std::sin(t * 3.14f) / m_motion.sensitivity, ms * 0.16f * std::cos(t * 6.28f) / m_motion.sensitivity); }
        return m_motion.step(ms);
    }
    void stopped() override { effects->stopMouseInterception(this); m_with = nullptr; m_output = nullptr; m_show = m_away = 0; }
    void draw(const RenderTarget &target, const RenderViewport &viewport, LogicalOutput *screen) override
    {
        const qreal scale = viewport.scale();
        const auto carried = [this](EffectWindow *w) { return w == m_with || w->isUserMove(); };
        if (m_output && screen != m_output) {
            m_stage.present(target, viewport, desktop("other", effects->currentDesktop(screen), screen, scale, {}, false), false);
            return;
        }
        const auto desktops = effects->desktops();
        const float lift = Koro::cubeLift(m_motion, m_style);
        const RectF area(screen->geometry());
        std::vector<Koro::CubeFace> faces(desktops.size());
        std::vector<char> same(desktops.size(), false);
        m_floating.resize(desktops.size());
        Koro::Painter &p = m_stage.paint();
        for (int i = 0; i < desktops.size(); ++i) {
            if (!Koro::cubeFaceVisible(i, desktops.size(), m_motion, m_style)) continue;
            const auto floats = [&](EffectWindow *w) { return lift > 0 && !w->isDesktop() && !w->isDock(); };
            faces[i].base = desktop("face" + std::to_string(i), desktops[i], screen, scale, [&](EffectWindow *w) { return shownOn(w, desktops[i]) && !floats(w) && !carried(w); });
            if (lift <= 0) continue;
            const Koro::Blur blur = m_stage.strength();
            std::vector<quint64> what{quint64(blur.steps), quint64(blur.offset * 1000)};
            for (EffectWindow *w : effects->stackingOrder()) {
                if (!shownOn(w, desktops[i]) || !floats(w) || carried(w) || !w->expandedGeometry().intersects(area)) continue;
                const RectF r = pictureOf(w);
                Koro::CubeWindow one;
                one.tex = m_stage.window(w, scale);
                one.place = QRectF((r.x() - area.x()) / area.width(), (r.y() - area.y()) / area.height(), r.width() / area.width(), r.height() / area.height());
                one.glassy = m_stage.glass(w, scale, one.glass);
                faces[i].windows.push_back(one);
                what.insert(what.end(), {quint64(quintptr(w)), m_stage.stamp(w), quint64(one.place.x() * 1e6), quint64(one.place.y() * 1e6)});
            }
            same[i] = !fresh("face" + std::to_string(i)) && what == m_floating[i];
            m_floating[i] = std::move(what);
        }
        if (m_preparing) {
            // Everything that is about to be seen, one side a picture, before it moves
            const bool all = m_motion.grabbed() || m_style.alwaysClear || desktops.size() < 4;
            m_preparing = false;
            for (int i = 0; i < desktops.size(); ++i) if (!faces[i].base && (all || i == m_motion.goal())) if (!desktop("face" + std::to_string(i), desktops[i], screen, scale, [&](EffectWindow *w) { return shownOn(w, desktops[i]) && !carried(w); }, true, false)) m_preparing = true;
        }
        const int w = std::round(area.width() * scale), h = std::round(area.height() * scale);
        const Tex paper = m_style.sky == 3 ? desktop("paper", desktops[0], screen, scale, [](EffectWindow *w) { return w->isDesktop(); }) : Tex{};
        p.enter();
        for (size_t i = 0; i < faces.size(); ++i) Koro::cubeGlass(p, "glass" + std::to_string(i), faces[i], m_stage.strength(), same[i]);
        if (m_style.caps && !p.uploaded("cap")) p.upload("cap", cap());
        p.begin("stage", w, h);
        Koro::drawCube(p, w, h, faces, m_motion, m_style, paper, p.uploaded("cap"), m_time / 1000);
        const Tex all = p.end();
        p.leave();
        m_stage.present(target, viewport, all, false);
        for (EffectWindow *w : effects->stackingOrder()) if (carried(w)) paintOne(target, viewport, w);
    }

private:
    static int index(VirtualDesktop *d) { return std::max<int>(0, effects->desktops().indexOf(d)); }
    bool begin(VirtualDesktop *from, LogicalOutput *output)
    {
        if (m_on) return true;
        if (effects->desktops().size() < 2 || !start()) return false;
        m_output = output; m_preparing = true;
        m_motion.rest(index(from), effects->desktops().size());
        return true;
    }
    void take()
    {
        if (!begin(effects->currentDesktop(effects->activeScreen()), nullptr)) return;
        m_motion.grab();
        m_pointer = effects->cursorPos();
        effects->startMouseInterception(this, Qt::ClosedHandCursor);
    }
    void letGo()
    {
        effects->stopMouseInterception(this);
        if (!m_on) return;
        m_motion.release();
        const auto all = effects->desktops();
        VirtualDesktop *d = all[m_motion.goal() % all.size()];
        if (d != effects->currentDesktop(m_output)) effects->setCurrentDesktop(d, m_output);
    }
    void changed(VirtualDesktop *old, VirtualDesktop *now, EffectWindow *with, LogicalOutput *output)
    {
        if (!begin(old, output)) return;
        if (m_motion.grabbed()) return;
        if (with) m_with = with;
        if (index(now) != m_motion.goal()) m_motion.turnTo(index(now));
        effects->addRepaintFull();
    }
    static QImage cap()
    {
        QImage i(512, 512, QImage::Format_ARGB32_Premultiplied);
        QPainter q(&i);
        q.setRenderHint(QPainter::Antialiasing); q.setRenderHint(QPainter::SmoothPixmapTransform);
        QRadialGradient g(256, 256, 330); g.setColorAt(0, QColor(0x4a, 0x5a, 0x70)); g.setColorAt(1, QColor(0x12, 0x18, 0x24));
        q.fillRect(i.rect(), g);
        const QIcon icon = QIcon::fromTheme(QStringLiteral("korouitalgias"));
        if (!icon.isNull()) icon.paint(&q, QRect(166, 166, 180, 180));
        return i;
    }
    Koro::CubeMotion m_motion;
    Koro::CubeStyle m_style;
    EffectWindow *m_with = nullptr;
    bool m_preparing = false;
    QPointer<QAction> m_turn;
    LogicalOutput *m_output = nullptr;
    QPointF m_pointer;
    std::vector<std::vector<quint64>> m_floating;
    float m_time = 0, m_show = 0, m_away = 0;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiCube, "cube.json", return KorouiCube::supported();, return false;)
}
#include "cube_effect.moc"
