// The cube of Compiz: the physics of its plugin "rotate", the geometry of "cube", "cubeaddon" and "3d".
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "gl.h"

namespace Koro
{
// Angles in degrees; x grows towards the next desktop
class CubeMotion
{
public:
    float speed = 2, acceleration = 4, sensitivity = 1;
    float x = 0, y = 0;
    float progress = 0;     // 0 at rest on a desktop, 1 in full swing
    float manual = 0;       // the same, only while turned by hand
    void rest(int at, int count);
    void turnTo(int desktop);   // the short way round
    void hold(float desktop);   // by fingers on the touchpad: exactly there, with parts in between
    int goal() const;
    void grab();
    void drag(float dx, float dy);
    void release();
    bool step(float ms);        // false once it has come to rest
    int desktop() const;        // the one that is in front
    bool grabbed() const { return m_grabbed; }

private:
    float side() const { return 360.f / m_count; }
    int m_count = 4;
    float m_goal = 0, m_from = 0, m_vx = 0, m_vy = 0, m_vp = 0;
    bool m_grabbed = false, m_byHand = false, m_held = false;
};
struct CubeWindow { Tex tex; QRectF place; Glass glass; bool glassy = false; float opacity = 1; }; // place: part of the screen, 0 to 1
struct CubeFace { Tex base; std::vector<CubeWindow> windows; };
struct CubeStyle {
    int shape = 0;          // 0 cube, 1 cylinder, 2 sphere
    int sky = 1;            // 0 black, 1 clouds, 2 stars, 3 the wallpaper
    float zoom = 0.4f;
    float opacity = 0.7f;   // of the faces while turned by hand
    bool alwaysClear = false;
    bool caps = true, reflection = true;
    bool lift = true;       // windows float off the faces
    bool alwaysLift = false;
    float space = 0.08f;
};
// Gives every window of a face the blurred picture of what is under it, windows included, so that nothing changes when they lift off.
// Sets glass.back and glass.map of the glassy ones; name must be different for each face
// same: nothing on this side changed since the last time, the glass of then is still right
void cubeGlass(Painter &p, const std::string &name, CubeFace &face, Blur blur, bool same = false);
// How far the windows float at the moment, 0 to 1; the faces need their windows apart only then
float cubeLift(const CubeMotion &m, const CubeStyle &s);
bool cubeFaceVisible(int i, int count, const CubeMotion &m, const CubeStyle &s);
void drawCube(Painter &p, float w, float h, const std::vector<CubeFace> &faces, const CubeMotion &m, const CubeStyle &s, Tex wallpaper, Tex cap, float time);
}
