// What the effects taken from Compiz Fusion share inside of KWin: pictures of windows and desktops, and bringing the result to the screen.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "../core/gl.h"

#include "core/output.h"
#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "effect/effect.h"
#include "effect/effecthandler.h"
#include "effect/effectwindow.h"
#include "opengl/glframebuffer.h"
#include "opengl/gltexture.h"
#include "scene/item.h"
#include "virtualdesktops.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <QAction>
#include <QPointer>
#include <QTimer>
#include <chrono>
#include <functional>
#include <set>
#include <unordered_map>

namespace KWin
{
using Koro::Tex;

class Stage
{
public:
    explicit Stage(Effect *effect);
    ~Stage();
    void readSettings();   // of KWin's blur
    Koro::Painter &paint();
    // KWin paints this part of the screens (logical) into a picture with that name
    Tex shoot(const std::string &name, const RectF &part, qreal scale, const std::function<void(const RenderTarget &, const RenderViewport &)> &how, bool mipmap = false);
    // The window alone, with its shadow; painted again only if it changed. Without the blur behind it
    Tex window(EffectWindow *w, qreal scale);
    void changed(EffectWindow *w) { m_dirty.insert(w); m_stamps[w] = ++m_count; }
    // Another number whenever the window looks different
    quint64 stamp(EffectWindow *w);
    // Is there a picture with this name of just this? Then it need not be made again
    Tex same(const std::string &name, const std::vector<quint64> &what);
    // The last picture, right or not, if it has this size
    Tex old(const std::string &name, const RectF &part, qreal scale) const;
    void made(const std::string &name, std::vector<quint64> what) { if (auto i = m_shots.find(name); i != m_shots.end()) i->second.what = std::move(what); }
    void forget(EffectWindow *w);
    void forget();
    // No other effect is changing the windows: pictures of them stay right until a window tells that it changed
    // wobble: windows that wobble are taken care of, see BentRole
    bool quiet(bool wobble = false) const;
    // All windows but those that move, painted only when they changed; then the moving ones and what is above them.
    // Without this KWin paints and blurs every window again for every picture. false: not possible now
    bool layered(const RenderTarget &target, const RenderViewport &viewport, LogicalOutput *screen, const std::function<bool(EffectWindow *)> &moves, bool evenIfNone = false);
    // What a picture of these windows depends on
    std::vector<quint64> look(const RectF &area, qreal scale, const std::vector<EffectWindow *> &windows);
    // What the graphics card needed for it the last time, in milliseconds; 7 if that is not known
    float cost(const std::string &name);
    // Not needed now, but if it goes on in a moment everything is still there
    void rest();
    // Shaders ready before the first picture needs them
    void warm(bool sky = false);
    // What is on the screen already, blurred
    Tex behind(const RenderTarget &target, const RenderViewport &viewport);
    // Where the window wants glass; false if nowhere. For its picture as window() makes it
    bool glass(EffectWindow *w, qreal scale, Koro::Glass &out);
    // For after it has closed, when nobody can be asked any more. From now on until then
    void remember(EffectWindow *w);
    Koro::Blur strength() const { return m_blur; }
    // A picture as large as the viewport onto the screen
    void present(const RenderTarget &target, const RenderViewport &viewport, Tex picture, bool blend, float opacity = 1);

private:
    struct Shot { std::unique_ptr<GLTexture> texture; std::unique_ptr<GLFramebuffer> buffer; bool mipmap = false; std::vector<quint64> what; };
    struct Cost { float ms = 7; GLuint query[2] = {}; bool asked = false; };
    std::optional<RegionF> askX11(EffectWindow *w) const;
    std::optional<RegionF> x11Region(EffectWindow *w);
    Effect *m_effect;
    std::unique_ptr<Koro::Painter> m_painter;
    std::map<std::string, Shot> m_shots;
    std::set<EffectWindow *> m_dirty;
    std::map<EffectWindow *, quint64> m_stamps;
    std::map<EffectWindow *, QPointer<QObject>> m_decorations;
    std::map<EffectWindow *, std::optional<RegionF>> m_x11;
    std::map<EffectWindow *, std::optional<Koro::Glass>> m_last;
    std::map<std::string, Cost> m_costs;
    quint64 m_count = 0;
    int m_late = 0;
    QTimer m_later;
    Koro::Blur m_blur{0, 0};
    QMatrix4x4 m_color;
    long m_atom = 0;
};
class Clock
{
public:
    // How far to move for the picture that is made now. What counts is when it will be on the screen, not when it is painted:
    // that is a little earlier or later every time, and the movement would tremble
    float next(const ScreenPrePaintData &data);
    void stop() { m_last.reset(); }
    void readSettings(); // the speed of animations chosen in Plasma

private:
    std::optional<std::chrono::nanoseconds> m_last;
    float m_factor = 1;
};
// Everything in the settings is in kwinrc, in the group of the effect
KConfigGroup effectConfig(const char *name);
// A shortcut that can be changed in the settings of Plasma
QAction *shortcut(Effect *effect, const QString &name, const QString &text, const QList<QKeySequence> &keys, const std::function<void()> &action);
// The same with the mouse: keys like "Ctrl+Alt", "none" for not at all. Can be called again with others
void gesture(Effect *effect, QPointer<QAction> &old, const QString &keys, Qt::MouseButton button, const std::function<void()> &action);
Qt::KeyboardModifiers modifiers(const QString &keys);
// On a window while its picture is taken: it is wanted as it is, not turned or bent
inline constexpr int PictureRole = 0x4b6f0001;
// On a window that is turned or scaled by hand
inline constexpr int TiltedRole = 0x4b6f0002;
// On a window that wobbles, set by widgets/wobbly
inline constexpr int BentRole = 0x4b6f0003;
// "Try" in the settings calls /Effects debug(name, "try") on the session bus
QString tryEffect(const Effect *effect, const QString &parameter);
bool shownOn(const EffectWindow *w, VirtualDesktop *desktop);
// Should this window have a big show when it opens and closes? The rules of KWin's own animations
bool animated(const EffectWindow *w);
EffectWindow *windowAt(const QPointF &pos);
inline RectF pictureOf(const EffectWindow *w) { return RectF(w->expandedGeometry().toRect().adjusted(-1, -1, 1, 1)); }
void paintOne(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w);

// An effect that has the whole screen for itself for a while, and paints the windows of all desktops
class FullEffect : public Effect
{
    Q_OBJECT
public:
    FullEffect();
    ~FullEffect() override;
    void reconfigure(ReconfigureFlags) override;
    void prePaintScreen(ScreenPrePaintData &data) override;
    bool paintScreen(const RenderTarget &target, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen) override;
    void postPaintScreen() override;
    bool isActive() const override { return m_on; }
    int requestedEffectChainPosition() const override { return 50; }
    QString debug(const QString &parameter) const override { return tryEffect(this, parameter); }

protected:
    bool start(bool minimizedToo = false);
    void stop();
    virtual bool step(float ms) = 0;  // false: this was the last picture
    virtual void draw(const RenderTarget &target, const RenderViewport &viewport, LogicalOutput *screen) = 0;
    virtual void stopped() {}
    // The windows of a desktop, from the lowest up, as far as "which" wants them.
    // Not everything is painted at once: a side that changed may be a few pictures late. If it does not have to be there now, it can be missing; then "step" waits
    Tex desktop(const std::string &name, VirtualDesktop *d, LogicalOutput *screen, qreal scale, const std::function<bool(EffectWindow *)> &which = {}, bool mipmap = true, bool must = true);
    // Was the picture with this name painted anew this time?
    bool fresh(const std::string &name) const { return m_fresh.contains(name); }
    Stage m_stage;
    Clock m_clock;
    bool m_on = false;

private:
    void hold(EffectWindow *w);
    std::map<EffectWindow *, std::vector<EffectWindowVisibleRef>> m_held;
    std::set<std::string> m_fresh;
    bool m_quiet = false; // no other effect changes the windows
    bool m_waiting = false, m_waited = false;
    int m_waits = 0;
    std::map<std::string, quint64> m_seen; // in which picture each was painted
    quint64 m_frame = 0;
    float m_spent = 0;
    bool m_minimizedToo = false, m_alive = true;
};
}
