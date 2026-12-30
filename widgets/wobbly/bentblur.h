// The blur behind a window that wobbles. KWin's own blur only knows straight rectangles, so it leaves out windows that are deformed.
// This is the same blur (dual Kawase, with the shaders and numbers of KWin 6.8), put on the screen through the grid of the wobbly window.
// SPDX-FileCopyrightText: 2010 Fredrik Höglund, 2018 Alex Nemeth (KWin's blur)
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include "core/region.h"
#include "opengl/glutils.h"

#include <functional>
#include <memory>
#include <optional>
#include <unordered_map>
#include <vector>

namespace KWin
{
class Effect;
class EffectWindow;
class RenderTarget;
class RenderViewport;
class WindowPaintData;

class BentBlur
{
public:
    explicit BentBlur(Effect *effect);
    /// A window starts to wobble: looks up how strong the blur is now and what the window wants blurred
    void add(EffectWindow *w);
    void remove(const EffectWindow *w);
    void propertyChanged(EffectWindow *w, long atom);
    bool isOn() const { return m_on; }
    bool isEmpty() const { return m_windows.empty(); }
    /// bend: from a point of the straight window to where it is now, both seen from the window's corner
    void draw(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, const WindowPaintData &data, bool forced, const std::function<QPointF(QPointF)> &bend);

private:
    struct Glass
    {
        std::optional<RegionF> x11; // empty: the whole window
        std::vector<std::unique_ptr<GLTexture>> textures;
        std::vector<std::unique_ptr<GLFramebuffer>> framebuffers;
    };
    void readSettings();
    bool loadShaders();
    std::optional<RegionF> x11Region(EffectWindow *w) const;
    RegionF region(EffectWindow *w, const Glass &glass) const;

    std::unordered_map<const EffectWindow *, Glass> m_windows;
    std::unique_ptr<GLShader> m_down, m_up, m_bent;
    bool m_tried = false;
    long m_atom = 0;
    bool m_on = false;
    int m_steps = 1, m_offset = 1, m_noise = 0;
    QMatrix4x4 m_color;
};
}
