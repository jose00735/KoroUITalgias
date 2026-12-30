// Compiz Fusion's Expo in KWin: all desktops on a wall, windows are carried from one to the other with the mouse
// SPDX-License-Identifier: GPL-2.0-or-later
#include "../core/switcher.h"
#include "stage.h"
#include "input_event.h"

#include <QKeyEvent>
#include <QTimer>
#include <QTransform>
#include <cmath>

namespace KWin
{
class KorouiExpo : public FullEffect
{
    Q_OBJECT
public:
    KorouiExpo()
    {
        reconfigure(ReconfigureAll);
        m_stage.warm();
        shortcut(this, QStringLiteral("KorouiExpo"), QStringLiteral("KoroUITalgias: Expo"), {Qt::META | Qt::ALT | Qt::Key_E}, [this] { m_showing ? leave(effects->currentDesktop()) : enter(); });
        connect(effects, &EffectsHandler::desktopAdded, this, [this] { stop(); });
        connect(effects, &EffectsHandler::desktopRemoved, this, [this] { stop(); });
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { if (w == m_dragged) m_dragged = nullptr; });
    }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags f) override
    {
        const KConfigGroup c = effectConfig("koroui_expo");
        FullEffect::reconfigure(f);
        m_style.curve = c.readEntry("Curve", 50) / 100.f; m_style.gap = c.readEntry("Gap", 10) / 100.f; m_style.reflection = c.readEntry("Reflection", true);
        m_dim = c.readEntry("Dim", 75) / 100.f;
        const auto edge = ElectricBorder(c.readEntry("Edge", int(ElectricNone)));
        if (edge != m_edge) { if (m_edge != ElectricNone) effects->unreserveElectricBorder(m_edge, this); m_edge = edge; if (m_edge != ElectricNone) effects->reserveElectricBorder(m_edge, this); }
    }
    bool borderActivated(ElectricBorder b) override { if (b != m_edge || b == ElectricNone) return false; if (!m_showing) enter(); return true; }
    void pointerMotion(PointerMotionEvent *e) override
    {
        m_pointer = e->position;
        const int i = desktopAt(m_pointer);
        if (i >= 0) m_hover = i;
        if (m_pressed && !m_dragged && (m_pointer - m_from).manhattanLength() > 8) { QPointF grip; m_dragged = windowUnder(m_from, grip); m_grip = grip; if (!m_dragged) m_pressed = false; }
        effects->addRepaintFull();
    }
    void pointerButton(PointerButtonEvent *e) override
    {
        if (e->button != Qt::LeftButton || !m_showing) return;
        const int i = desktopAt(e->position);
        const auto all = effects->desktops();
        if (e->state == PointerButtonState::Pressed) { m_pressed = true; m_from = e->position; return; }
        if (m_dragged) {
            if (i >= 0 && !m_dragged->isOnAllDesktops()) effects->windowToDesktops(m_dragged, {all[i]});
            m_dragged = nullptr; m_pressed = false;
        } else if (m_pressed) { m_pressed = false; leave(i >= 0 ? all[i] : effects->currentDesktop()); }
    }
    void pointerAxis(PointerAxisEvent *) override {}
    void grabbedKeyboardEvent(QKeyEvent *e) override
    {
        if (e->type() != QEvent::KeyPress || !m_showing) return;
        const int n = effects->desktops().size(), columns = std::max(1, effects->desktopGridWidth());
        switch (e->key()) {
        case Qt::Key_Escape: leave(effects->currentDesktop()); break;
        case Qt::Key_Return: case Qt::Key_Enter: case Qt::Key_Space: leave(effects->desktops()[m_hover]); break;
        case Qt::Key_Left: m_hover = (m_hover + n - 1) % n; break;
        case Qt::Key_Right: m_hover = (m_hover + 1) % n; break;
        case Qt::Key_Up: if (m_hover >= columns) m_hover -= columns; break;
        case Qt::Key_Down: if (m_hover + columns < n) m_hover += columns; break;
        default: if (e->key() == Qt::Key_E && (e->modifiers() & Qt::MetaModifier)) leave(effects->currentDesktop());
        }
        effects->addRepaintFull();
    }

public Q_SLOTS:
    void tryOut(const QString &)
    {
        if (m_showing) return;
        enter();
        const int n = effects->desktops().size();
        for (int k = 0; k < n; ++k) QTimer::singleShot(700 + k * 450, this, [this, k] { if (m_showing) m_hover = k; });
        QTimer::singleShot(900 + n * 450, this, [this] { if (m_showing) leave(effects->currentDesktop()); });
    }

protected:
    bool step(float ms) override
    {
        m_time = std::clamp(m_time + (m_showing ? ms : -ms) / 400, 0.f, 1.f);
        m_light.resize(effects->desktops().size(), 1);
        for (size_t i = 0; i < m_light.size(); ++i) m_light[i] += ((int(i) == m_hover ? 1 : m_dim) - m_light[i]) * (1 - std::exp(-ms / 70));
        return m_showing || m_time > 0;
    }
    void stopped() override { m_showing = m_pressed = false; m_time = 0; m_dragged = nullptr; release(); }
    void draw(const RenderTarget &target, const RenderViewport &viewport, LogicalOutput *screen) override
    {
        const qreal scale = viewport.scale();
        const auto desktops = effects->desktops();
        Koro::ExpoWall wall = shape(screen);
        // The one it starts from first
        std::vector<int> order{wall.current}; for (int i = 0; i < desktops.size(); ++i) if (i != wall.current) order.push_back(i);
        for (int i : order) wall.desktops[i] = desktop("face" + std::to_string(i), desktops[i], screen, scale, [&](EffectWindow *w) { return shownOn(w, desktops[i]) && w != m_dragged; }, true, i == wall.current || m_time > 0);
        wall.light = m_light;
        const int w = std::round(screen->geometry().width() * scale), h = std::round(screen->geometry().height() * scale);
        Tex carried; RectF r;
        if (m_dragged) { carried = m_stage.window(m_dragged, scale); r = pictureOf(m_dragged); }
        Koro::Painter &p = m_stage.paint();
        p.enter();
        p.begin("stage", w, h);
        Koro::drawExpo(p, w, h, wall, eased(), m_style);
        if (carried) {
            const QRectF one = Koro::expoPlace(w, h, wall, std::max(0, m_hover), 1, m_style).boundingRect();
            const float s = one.width() / w; const QPointF at = (m_pointer - QPointF(screen->geometry().topLeft())) * scale - (m_grip - QPointF(r.topLeft())) * scale * s;
            Koro::Mesh m; const float x = at.x(), y = at.y(), x2 = x + carried.w * s, y2 = y + carried.h * s;
            Koro::quad(m, {x, y, 0, 0, 0}, {x2, y, 0, 1, 0}, {x2, y2, 0, 1, 1}, {x, y2, 0, 0, 1});
            Koro::Look look; look.tex = carried; p.draw(Koro::pixelView(w, h), m, look);
        }
        const Tex all = p.end();
        p.leave();
        m_stage.present(target, viewport, all, false);
    }

private:
    float eased() const { return m_time * m_time * (3 - 2 * m_time); }
    Koro::ExpoWall shape(LogicalOutput *screen) const
    {
        Koro::ExpoWall wall;
        const auto desktops = effects->desktops();
        wall.desktops.resize(desktops.size()); wall.columns = std::max(1, effects->desktopGridWidth());
        wall.current = std::max<int>(0, desktops.indexOf(effects->currentDesktop(screen)));
        return wall;
    }
    void enter()
    {
        if (!start()) return;
        m_showing = true; m_pressed = false; m_dragged = nullptr;
        m_hover = std::max<int>(0, effects->desktops().indexOf(effects->currentDesktop()));
        m_light.assign(effects->desktops().size(), 1);
        effects->startMouseInterception(this, Qt::PointingHandCursor);
        m_keys = effects->grabKeyboard(this);
    }
    void release() { effects->stopMouseInterception(this); if (m_keys) { m_keys = false; effects->ungrabKeyboard(); } }
    void leave(VirtualDesktop *d)
    {
        if (!m_showing) return;
        m_showing = false; release();
        // The wall comes closer to the desktop that was picked
        if (d != effects->currentDesktop()) effects->setCurrentDesktop(d);
        effects->addRepaintFull();
    }
    int desktopAt(const QPointF &pos) const
    {
        LogicalOutput *screen = effects->screenAt(pos.toPoint());
        if (!screen) return -1;
        const Koro::ExpoWall wall = shape(screen); const QSizeF s(screen->geometry().size());
        for (size_t i = 0; i < wall.desktops.size(); ++i) if (Koro::expoPlace(s.width(), s.height(), wall, i, eased(), m_style).containsPoint(pos - QPointF(screen->geometry().topLeft()), Qt::OddEvenFill)) return i;
        return -1;
    }
    EffectWindow *windowUnder(const QPointF &pos, QPointF &grip) const
    {
        LogicalOutput *screen = effects->screenAt(pos.toPoint());
        const int i = desktopAt(pos);
        if (!screen || i < 0) return nullptr;
        const QSizeF s(screen->geometry().size()); const QPointF corner(screen->geometry().topLeft());
        const QPolygonF full({QPointF(0, 0), QPointF(s.width(), 0), QPointF(s.width(), s.height()), QPointF(0, s.height())});
        QTransform t;
        if (!QTransform::quadToQuad(Koro::expoPlace(s.width(), s.height(), shape(screen), i, eased(), m_style), full, t)) return nullptr;
        grip = t.map(pos - corner) + corner;
        const auto all = effects->stackingOrder(); VirtualDesktop *d = effects->desktops()[i];
        for (auto it = all.rbegin(); it != all.rend(); ++it) if (shownOn(*it, d) && ((*it)->isNormalWindow() || (*it)->isDialog()) && (*it)->frameGeometry().contains(grip)) return *it;
        return nullptr;
    }
    Koro::ExpoStyle m_style;
    std::vector<float> m_light;
    EffectWindow *m_dragged = nullptr;
    QPointF m_pointer, m_from, m_grip;
    ElectricBorder m_edge = ElectricNone;
    int m_hover = 0;
    float m_time = 0, m_dim = 0.75f;
    bool m_showing = false, m_pressed = false, m_keys = false;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiExpo, "expo.json", return KorouiExpo::supported();, return false;)
}
#include "expo_effect.moc"
