// Compiz Fusion's animations for windows that open, close and are minimized: where every piece of the window is at each moment.
// Worked out after the plugins "animation" and "animationaddon" (Erkin Bahceci and others), GPL-2.0-or-later
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "gl.h"
#include <QVector3D>
#include <functional>
#include <random>

namespace Koro
{
enum class Event { Open, Close, Minimize, Unminimize };
struct Scene {
    float w = 0, h = 0;        // the screen, everything in its pixels
    QRectF window;             // the frame
    QRectF picture;            // the picture of the window, with its shadow
    QRectF icon;               // where it goes when it is minimized; for the others the pointer
    Event event = Event::Close;
    unsigned seed = 1;
};
struct Particle { float x, y, xo, xi, yi, xg, yg, life = 0, fade, w, h, wMod, hMod, r, g, b, a; };
struct Particles {
    std::vector<Particle> all;
    float slowdown = 0.5f, darken = 0.5f;
    bool active = false;
    void step(float ms);
    void mesh(Mesh &light, Mesh &dark) const;
};
struct Drawing {
    Mesh window;               // with the picture of the window
    Mesh light, dark;          // particles: light, and the shade under it
    bool depth = false;
};
class Animation
{
public:
    static const QStringList &names();
    static float duration(const QString &name); // milliseconds, as Compiz Fusion came with
    Animation(const QString &name, const Scene &scene);
    // time from 0 to 1, ms since the last picture. False when everything is over
    bool step(float time, float ms, Drawing &out);
    void setIcon(const QRectF &icon) { m.icon = icon; }

private:
    struct Piece {
        std::vector<QVector3D> corners;    // around the middle
        QVector3D middle, axis{1, 0, 0}, by, pivot;
        float turn = 0, start = 0, length = 1, fadeStart = 2, fadeLength = 1;
        QPointF rel;                       // the middle inside of the window, 0 to 1
        int i = 0, column = 0;
    };
    using Place = std::function<QVector3D(QPointF, float &)>;
    void tiles(int nx, int ny, float thickness);
    void grid(int nx, int ny, const Place &place, Mesh &out, float alpha, bool shade) const;
    void pieces(float f, Mesh &out);
    void airplane(float f, Mesh &out);
    void fold(float f, Mesh &out);
    void setup();
    float rnd() { return std::uniform_real_distribution<float>(0, 1)(m_random); }
    V vertex(const QVector3D &p, QPointF at, float light, float alpha, bool ofPicture = false) const;
    void fire(float y, float height, float ms);
    void beam(float height, float ms);
    void clip(const QRectF &r, float alpha, Mesh &out) const;

    QString m_name;
    Scene m;
    std::mt19937 m_random;
    std::vector<Piece> m_pieces;
    float m_thickness = 0, m_allFade = 0, m_last = 0;
    bool m_decelerate = true, m_square = false, m_wholePerspective = false, m_flyAway = false;
    Particles m_particles;
};
}
