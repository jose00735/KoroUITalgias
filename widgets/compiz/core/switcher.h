// Cover, Flip (plugin "shift"), Ring and Expo of Compiz Fusion.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "gl.h"
#include <QPolygonF>

namespace Koro
{
enum class Switch { Cover, Flip, Ring };
struct SwitchWindow { Tex tex; QRectF frame, picture; Glass glass; bool glassy = false, minimized = false; float opacity = 1; };
struct SwitchStyle { Switch kind = Switch::Cover; float size = 0.5f; bool reflection = true; float dim = 0.5f; };
// at: which window is in front, with parts in between; open: 0 windows where they are, 1 all in place
// order: without it the windows cover each other as they stand in the row. With it from the lowest up, as on the desktop: numbers in "windows", and
// -1, -2 ... for those in "still", which stay where they are, like panels
void drawSwitcher(Painter &p, float w, float h, const std::vector<SwitchWindow> &windows, float at, float open, const SwitchStyle &s, Tex title, const std::vector<int> &order = {}, const std::vector<SwitchWindow> &still = {});

struct ExpoStyle { float curve = 0.5f, gap = 0.1f, dim = 0.75f; bool reflection = true; };
struct ExpoWall { std::vector<Tex> desktops; int columns = 1; int current = 0, hover = -1; std::vector<float> light; };
void drawExpo(Painter &p, float w, float h, const ExpoWall &wall, float open, const ExpoStyle &s);
// Where a desktop is on the screen, clockwise from the top left
QPolygonF expoPlace(float w, float h, const ExpoWall &wall, int i, float open, const ExpoStyle &s);
}
