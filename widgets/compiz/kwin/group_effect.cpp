// Compiz Fusion's "group": windows that belong together, one behind the other with pictures as tabs
// SPDX-License-Identifier: GPL-2.0-or-later
#include "stage.h"
#include "input_event.h"
#include "window.h"
#include "workspace.h"

#include <QTimer>
#include <cmath>

namespace KWin
{
class KorouiGroup : public Effect
{
    Q_OBJECT
public:
    KorouiGroup()
        : m_stage(this)
    {
        reconfigure(ReconfigureAll);
        m_stage.warm();
        const auto key = [this](const char *name, const char *text, Qt::Key k, const std::function<void()> &f) { shortcut(this, QLatin1String("KorouiGroup") + QLatin1String(name), QStringLiteral("KoroUITalgias: ") + QLatin1String(text), {Qt::META | Qt::ALT | k}, f); };
        key("Select", "Mark Window for a Group", Qt::Key_S, [this] { if (EffectWindow *w = usable(effects->activeWindow())) { if (!m_marked.removeOne(w)) m_marked.append(w); effects->addRepaintFull(); } });
        key("Make", "Group the Marked Windows as Tabs", Qt::Key_G, [this] { make(m_marked); m_marked.clear(); effects->addRepaintFull(); });
        key("Split", "Dissolve the Group", Qt::Key_U, [this] { if (Group *g = of(effects->activeWindow())) dissolve(g); });
        key("Leave", "Take the Window out of its Group", Qt::Key_R, [this] { if (EffectWindow *w = effects->activeWindow(); of(w)) { const RectF f = w->frameGeometry(); remove(w); effects->moveWindow(w, f.topLeft().toPoint() + QPoint(60, 60)); effects->activateWindow(w); } });
        key("Next", "Next Tab", Qt::Key_PageDown, [this] { turn(1); });
        key("Previous", "Previous Tab", Qt::Key_PageUp, [this] { turn(-1); });
        const auto watch = [this](EffectWindow *w) {
            connect(w, &EffectWindow::windowFrameGeometryChanged, this, [this](EffectWindow *w, const RectF &) { follow(w); });
            connect(w, &EffectWindow::minimizedChanged, this, [this](EffectWindow *w) { if (Group *g = of(w); g && !m_busy && w == g->windows[g->front]) { m_busy = true; for (EffectWindow *o : g->windows) if (o != w) o->setMinimized(w->isMinimized()); m_busy = false; } });
            connect(w, &EffectWindow::windowDesktopsChanged, this, [this](EffectWindow *w) { if (Group *g = of(w); g && !m_busy && w == g->windows[g->front]) { m_busy = true; for (EffectWindow *o : g->windows) if (o != w) effects->windowToDesktops(o, w->desktops()); m_busy = false; } });
        };
        connect(effects, &EffectsHandler::windowAdded, this, watch);
        for (EffectWindow *w : effects->stackingOrder()) watch(w);
        connect(effects, &EffectsHandler::windowClosed, this, [this](EffectWindow *w) { m_marked.removeAll(w); remove(w); });
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { m_marked.removeAll(w); remove(w); });
        connect(effects, &EffectsHandler::windowActivated, this, [this](EffectWindow *w) { if (Group *g = of(w)) show(g, g->windows.indexOf(w)); });
        connect(effects, &EffectsHandler::mouseChanged, this, [this](const QPointF &pos, const QPointF &, Qt::MouseButtons buttons, Qt::MouseButtons, Qt::KeyboardModifiers, Qt::KeyboardModifiers) { hover(pos, buttons); });
    }
    ~KorouiGroup() override { while (!m_groups.empty()) dissolve(m_groups.front().get()); }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags) override
    {
        const KConfigGroup c = effectConfig("koroui_group");
        m_stage.readSettings(); m_clock.readSettings();
        m_size = std::clamp(c.readEntry("Thumbnail", 72), 32, 200); m_always = c.readEntry("AlwaysTabs", false);
    }
    int requestedEffectChainPosition() const override { return 47; }
    bool isActive() const override { return (!m_groups.empty() || !m_marked.isEmpty()) && !effects->isScreenLocked(); }
    void prePaintScreen(ScreenPrePaintData &data) override
    {
        const float ms = m_clock.next(data);
        m_moving = false;
        for (auto &g : m_groups) {
            const float want = m_always || g.get() == m_hover ? 1 : 0;
            if (g->bar != want) { g->bar = std::clamp(g->bar + (want > g->bar ? ms : -ms) / 180, 0.f, 1.f); m_moving = true; }
            if (g->change < 1) { g->change = std::min(1.f, g->change + ms / 250); m_moving = true; }
        }
        if (m_moving) data.mask |= PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS;
        effects->prePaintScreen(data);
    }
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data) override
    {
        if (of(w)) data.setTranslucent();
        effects->prePaintWindow(view, w, data);
    }
    bool paintWindow(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &region, WindowPaintData &data) override
    {
        // The windows behind the first one are not there, except for a moment when the tab changes
        if (Group *g = of(w); g && w != g->windows[g->front] && !w->isDeleted()) {
            if (g->change >= 1 || w != g->before) return true;
            data.multiplyOpacity(1 - g->change);
        }
        return effects->paintWindow(target, viewport, w, mask, region, data);
    }
    bool paintScreen(const RenderTarget &target, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen) override
    {
        if (!effects->paintScreen(target, viewport, mask, region, screen)) return false;
        if (effects->activeFullScreenEffect()) return true;
        std::vector<Group *> bars;
        for (auto &g : m_groups) if (g->bar > 0 && shownOn(g->windows[g->front], effects->currentDesktop(screen))) bars.push_back(g.get());
        if (bars.empty() && m_marked.isEmpty()) return true;
        const qreal scale = viewport.scale();
        const RectF v = viewport.renderRect();
        std::map<EffectWindow *, Tex> pictures;
        for (Group *g : bars) for (EffectWindow *w : g->windows) pictures[w] = m_stage.window(w, scale);
        Koro::Painter &p = m_stage.paint();
        const int W = std::round(v.width() * scale), H = std::round(v.height() * scale);
        QMatrix4x4 m = Koro::pixelView(W, H); m.scale(scale); m.translate(-v.x(), -v.y());
        p.enter();
        p.begin("tabs", W, H);
        glClearColor(0, 0, 0, 0); glClear(GL_COLOR_BUFFER_BIT);
        const auto box = [&](const RectF &r, QVector4D c, Tex t = {}, float light = 1) {
            const float x = r.x(), y = r.y(), x2 = r.right(), y2 = r.bottom();
            const auto at = [&](float px, float py, float a, float b) { return V{px, py, 0, a, b, c.x() * light, c.y() * light, c.z() * light, c.w()}; };
            Koro::Mesh mesh; Koro::quad(mesh, at(x, y, 0, 0), at(x2, y, 1, 0), at(x2, y2, 1, 1), at(x, y2, 0, 1)); Koro::Look look; look.tex = t; p.draw(m, mesh, look);
        };
        for (Group *g : bars) {
            RectF bar = place(g);
            box(bar, {0.05f, 0.06f, 0.09f, 0.72f * g->bar});
            for (int i = 0; i < g->windows.size(); ++i) {
                const RectF cell = tab(g, i), r = pictureOf(g->windows[i]);
                const float s = std::min((cell.width() - 10) / r.width(), (cell.height() - 10) / r.height());
                if (i == g->front) box(cell.adjusted(3, 3, -3, -3), {1, 1, 1, 0.22f * g->bar});
                const RectF pic(cell.center().x() - r.width() * s / 2, cell.center().y() - r.height() * s / 2, r.width() * s, r.height() * s);
                box(pic, {1, 1, 1, g->bar}, pictures[g->windows[i]], i == g->front || i == m_tab ? 1 : 0.65f);
            }
        }
        for (EffectWindow *w : m_marked) if (shownOn(w, effects->currentDesktop(screen))) box(w->frameGeometry(), {0.25f, 0.55f, 1, 0.28f});
        const Tex all = p.end();
        p.leave();
        m_stage.present(target, viewport, all, true);
        return true;
    }
    void postPaintScreen() override { if (m_moving) effects->addRepaintFull(); else m_clock.stop(); effects->postPaintScreen(); }
    void pointerMotion(PointerMotionEvent *) override {} // mouseChanged tells as well
    void pointerButton(PointerButtonEvent *e) override
    {
        if (e->state != PointerButtonState::Pressed || !m_hover || m_tab < 0) return;
        EffectWindow *w = m_hover->windows[m_tab];
        if (e->button == Qt::LeftButton) effects->activateWindow(w); else if (e->button == Qt::MiddleButton) w->closeWindow();
    }
    void pointerAxis(PointerAxisEvent *e) override { if (m_hover) effects->activateWindow(m_hover->windows[(m_hover->front + (e->delta > 0 ? 1 : m_hover->windows.size() - 1)) % m_hover->windows.size()]); }
    QString debug(const QString &parameter) const override { return tryEffect(this, parameter); }

public Q_SLOTS:
    void tryOut(const QString &)
    {
        // The two windows that came last, which the settings have opened for it
        QList<EffectWindow *> two;
        const auto all = effects->stackingOrder();
        for (auto it = all.rbegin(); it != all.rend() && two.size() < 2; ++it) if (usable(*it) && shownOn(*it, effects->currentDesktop())) two.append(*it);
        if (two.size() < 2 || of(two[0]) || of(two[1])) return;
        make(two);
        const QUuid id = two[0]->internalId(), other = two[1]->internalId();
        m_hover = of(two[0]);
        for (int k = 1; k < 4; ++k) QTimer::singleShot(k * 900, this, [k, id, other] { if (EffectWindow *w = effects->findWindow(k % 2 ? other : id)) effects->activateWindow(w); });
        QTimer::singleShot(4200, this, [this, id] { if (Group *g = of(effects->findWindow(id))) dissolve(g); });
    }

private:
    using V = Koro::V;
    struct Group { QList<EffectWindow *> windows; std::vector<RectF> homes; EffectWindow *before = nullptr; int front = 0; float bar = 0, change = 1; };
    static EffectWindow *usable(EffectWindow *w) { return w && !w->isDeleted() && w->isNormalWindow() && !w->isFullScreen() ? w : nullptr; }
    Group *of(const EffectWindow *w) const { if (w) for (auto &g : m_groups) if (g->windows.contains(w)) return g.get(); return nullptr; }
    void make(QList<EffectWindow *> list)
    {
        // Alone, the active window comes to the group; a group that is there already takes the new ones
        Group *g = nullptr;
        if (EffectWindow *a = usable(effects->activeWindow()); a && !list.contains(a) && list.size() < 2) list.prepend(a);
        for (EffectWindow *w : list) if ((g = of(w))) break;
        if (!g) {
            if (list.size() < 2) return;
            m_groups.push_back(std::make_unique<Group>()); g = m_groups.back().get();
        }
        const EffectWindow *first = g->windows.isEmpty() ? list.first() : g->windows[g->front];
        const RectF size = first->frameGeometry();
        for (EffectWindow *w : list) if (!of(w)) { g->windows.append(w); g->homes.push_back(w->frameGeometry()); }
        m_busy = true;
        for (EffectWindow *w : g->windows) if (w != first) { w->window()->moveResize(size); if (w->desktops() != first->desktops()) effects->windowToDesktops(w, first->desktops()); }
        m_busy = false;
        g->front = g->windows.indexOf(first);
        effects->activateWindow(g->windows[g->front]);
        effects->addRepaintFull();
    }
    void dissolve(Group *g)
    {
        const auto windows = g->windows; const auto homes = g->homes;
        forget(g);
        for (int i = 0; i < windows.size(); ++i) if (!windows[i]->isDeleted()) windows[i]->window()->moveResize(homes[i]);
        effects->addRepaintFull();
    }
    void forget(Group *g) { if (m_hover == g) unhover(); std::erase_if(m_groups, [g](const auto &o) { return o.get() == g; }); }
    void remove(EffectWindow *w)
    {
        Group *g = of(w);
        if (!g) return;
        EffectWindow *front = g->windows[g->front];
        const int i = g->windows.indexOf(w);
        g->windows.removeAt(i); g->homes.erase(g->homes.begin() + i);
        if (g->before == w) { g->before = nullptr; g->change = 1; }
        m_tab = -1;
        if (g->windows.size() < 2) forget(g); else { g->front = front == w ? std::min<int>(i, g->windows.size() - 1) : g->windows.indexOf(front); if (front == w) effects->activateWindow(g->windows[g->front]); }
        effects->addRepaintFull();
    }
    void show(Group *g, int i)
    {
        if (i < 0 || i == g->front) return;
        EffectWindow *old = g->windows[g->front];
        g->before = old; g->front = i; g->change = 0;
        const RectF f = old->frameGeometry();
        m_busy = true; g->windows[i]->window()->moveResize(f); m_busy = false;
        m_clock.stop();
        effects->addRepaintFull();
    }
    void turn(int by) { if (Group *g = of(effects->activeWindow())) effects->activateWindow(g->windows[(g->front + by + g->windows.size()) % g->windows.size()]); }
    void follow(EffectWindow *w)
    {
        Group *g = of(w);
        if (!g || m_busy || w != g->windows[g->front]) return;
        m_busy = true;
        for (EffectWindow *o : g->windows) if (o != w) o->window()->moveResize(w->frameGeometry());
        m_busy = false;
        effects->addRepaintFull();
    }
    RectF place(const Group *g) const
    {
        const RectF f = g->windows[g->front]->frameGeometry(), area = effects->clientArea(MaximizeArea, g->windows[g->front]);
        const float w = g->windows.size() * m_size * 1.4f + 8, h = m_size + 8;
        // On top of the window, or inside when there is no room
        const float y = f.y() - h - 4 >= area.y() ? f.y() - h - 4 : f.y() + 34;
        return RectF(f.center().x() - w / 2, y, w, h);
    }
    RectF tab(const Group *g, int i) const { const RectF b = place(g); return RectF(b.x() + 4 + i * m_size * 1.4f, b.y() + 4, m_size * 1.4f, m_size); }
    void unhover() { m_hover = nullptr; m_tab = -1; if (m_caught) { m_caught = false; effects->stopMouseInterception(this); } }
    void hover(const QPointF &pos, Qt::MouseButtons buttons)
    {
        if (m_groups.empty() || (buttons && !m_caught)) return;
        Group *now = nullptr; bool inside = false; int tabbed = -1;
        for (auto &g : m_groups) {
            EffectWindow *w = g->windows[g->front];
            if (!shownOn(w, effects->currentDesktop())) continue;
            const RectF f = w->frameGeometry(), bar = place(g.get());
            if (g->bar > 0.3f && bar.contains(pos)) { now = g.get(); inside = true; for (int i = 0; i < g->windows.size(); ++i) if (tab(now, i).contains(pos)) tabbed = i; break; }
            // The title bar brings the tabs; so does the way from there to them
            const RectF way(bar.x(), std::min(bar.y(), f.y()), bar.width(), std::abs(bar.y() - f.y()) + 30);
            if ((RectF(f.x(), f.y(), f.width(), 30).contains(pos) && windowAt(pos) == w) || (g.get() == m_hover && way.contains(pos))) { now = g.get(); break; }
        }
        if (now != m_hover || tabbed != m_tab) { m_hover = now; m_tab = tabbed; m_clock.stop(); effects->addRepaintFull(); }
        if (inside != m_caught) { m_caught = inside; if (inside) effects->startMouseInterception(this, Qt::PointingHandCursor); else effects->stopMouseInterception(this); }
    }
    Stage m_stage;
    Clock m_clock;
    std::vector<std::unique_ptr<Group>> m_groups;
    QList<EffectWindow *> m_marked;
    Group *m_hover = nullptr;
    int m_tab = -1;
    float m_size = 72;
    bool m_busy = false, m_moving = false, m_always = false, m_caught = false;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiGroup, "group.json", return KorouiGroup::supported();, return false;)
}
#include "group_effect.moc"
