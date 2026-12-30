// Water, rain, snow and fire of Compiz Fusion (plugins "water", "snow", "firepaint").
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "anims.h"

namespace Koro
{
class Water // a height field; the picture is bent by its slopes
{
public:
    void drop(float x, float y, float strength = 1);   // 0 to 1, from the top left
    void line(QPointF a, QPointF b);
    bool step(Painter &p, float w, float h, float ms); // false once it is calm again
    // part: which part of the pool the picture shows, 0 to 1 from the top left
    void draw(Painter &p, Tex scene, float w, float h, float strength, const QRectF &part = QRectF(0, 0, 1, 1));
    bool calm() const { return m_quiet > 6000; }
    static void warm(Painter &p); // the shaders, before they are needed
    void stop() { m_quiet = 1e9; m_drops.clear(); m_fresh = true; }

private:
    struct Drop { float x, y, x2, y2, strength; };
    std::vector<Drop> m_drops;
    float m_left = 0, m_quiet = 1e9;
    int m_at = 0;
    bool m_fresh = true;
};
class Snow
{
public:
    void step(float w, float h, float ms, int count, float size, float speed);
    void draw(Painter &p, float w, float h);

private:
    struct Flake { float x, y, z, xs, ys, zs, ra, rs; };
    std::vector<Flake> m_flakes;
    float m_size = 10;
    std::mt19937 m_random{7};
};
class Rain
{
public:
    // Drops that reach the ground are given to the water
    void step(float w, float h, float ms, float amount, Water *water);
    void draw(Painter &p, float w, float h);

private:
    struct Drop { float x, y, z, end; };
    std::vector<Drop> m_drops;
    std::mt19937 m_random{11};
};
class Fire // follows the pointer
{
public:
    void line(QPointF a, QPointF b);                   // pixels
    void clear() { m_points.clear(); }
    void keep(size_t most) { if (m_points.size() > most) m_points.erase(m_points.begin(), m_points.end() - most); } // only the newest go on burning
    bool step(float h, float ms, float size, bool mystical);
    void draw(Painter &p, float w, float h);
    bool burning() const { return !m_points.empty() || m_fire.active; }
    int background = 0;                                // how much the screen is darkened, percent

private:
    std::vector<QPointF> m_points;
    Particles m_fire;
    float m_dark = 0;
    std::mt19937 m_random{5};
};
}
