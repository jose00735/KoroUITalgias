// SPDX-License-Identifier: GPL-2.0-or-later
#include "cube.h"
#include <QVector3D>
#include <algorithm>
#include <cmath>

namespace Koro
{
static constexpr float Pi = 3.14159265f;
static float mix(float a, float b, float t) { return a + (b - a) * t; }

void CubeMotion::rest(int at, int count)
{
    m_count = std::max(1, count);
    x = m_goal = m_from = at * side();
    y = progress = manual = m_vx = m_vy = m_vp = 0;
    m_grabbed = m_byHand = m_held = false;
}
void CubeMotion::hold(float desktop)
{
    m_held = true; m_grabbed = false;
    x = desktop * side(); m_goal = m_from = std::lround(desktop) * side(); m_vx = 0;
}
int CubeMotion::goal() const { const int i = std::lround(m_goal / side()); return ((i % m_count) + m_count) % m_count; }
int CubeMotion::desktop() const
{
    const int i = std::lround(x / side());
    return ((i % m_count) + m_count) % m_count;
}
void CubeMotion::turnTo(int desktop)
{
    // From where it is going already, so that quick presses add up
    const int at = std::lround(m_goal / side());
    int steps = (((desktop - at) % m_count) + m_count) % m_count;
    if (steps * 2 > m_count) steps -= m_count;
    m_from = x;
    m_goal = (at + steps) * side();
    m_grabbed = m_held = false;
}
void CubeMotion::grab() { m_grabbed = m_byHand = true; m_held = false; }
void CubeMotion::drag(float dx, float dy)
{
    if (!m_grabbed) return;
    m_vx -= dx * 0.05f * sensitivity;
    m_vy += dy * 0.05f * sensitivity;
}
void CubeMotion::release()
{
    m_grabbed = false;
    m_goal = std::lround((x + m_vx * 2) / side()) * side();
    m_from = x;
}
bool CubeMotion::step(float ms)
{
    const float amount = ms * 0.05f * speed;
    const int steps = std::max(1, int(amount / 0.5f));
    const float chunk = amount / steps;
    bool still = false;
    for (int i = 0; i < steps && !still; ++i) {
        x += m_vx * chunk;
        y += m_vy * chunk;
        if (std::abs(y) > 100) { y = std::copysign(100.f, y); m_vy = 0; }
        if (m_held) { m_vx = m_vy = 0; continue; }
        if (m_grabbed) {
            m_vx /= 1.25f; m_vy /= 1.25f;
            continue;
        }
        const float left = x - m_goal;
        float heavy = std::clamp(std::abs(left), 10.f, 30.f);
        m_vx = (heavy * m_vx - left * 0.05f * acceleration) / (heavy + 2);
        heavy = std::clamp(std::abs(y), 10.f, 30.f);
        m_vy = (heavy * m_vy - y * 0.05f * acceleration) / (heavy + 2);
        still = std::abs(left) < 0.1f && std::abs(m_vx) < 0.2f && std::abs(y) < 0.1f && std::abs(m_vy) < 0.2f;
    }
    if (m_byHand) {
        for (int i = 0; i < steps; ++i) {
            const float d = (m_grabbed ? 1 : 0) - progress, a = std::clamp(std::abs(d) * 1.5f, 0.2f, 2.f);
            m_vp = (a * m_vp + d * 0.15f) / (a + 1);
            progress = std::clamp(progress + m_vp * chunk, 0.f, 1.f);
        }
        manual = progress;
        if (still && progress > 0.004f) still = false;
    } else {
        // Farthest away halfway between two desktops
        const float near = std::min(std::abs(x - m_goal), std::abs(x - m_from)) / (side() / 2), end = std::abs(x - m_goal) / (side() / 2);
        const float want = std::min(1.f, std::abs(m_goal - m_from) > side() * 1.01f ? std::max(near, std::min(1.f, end)) : near);
        progress += std::clamp(want - progress, -ms * 0.012f, ms * 0.012f);
        if (still && progress > 0.01f) still = false;
    }
    if (!still) return true;
    x = m_goal; y = progress = manual = 0;
    return false;
}

static float distance(int n) { return n > 2 ? 0.5f / std::tan(Pi / n) : 0.0005f; }
float cubeLift(const CubeMotion &m, const CubeStyle &s) { return !s.lift ? 0 : s.alwaysLift ? m.progress : m.manual; }

namespace
{
struct Cube {
    int n;
    float dist, bend, lift, scale, zMove;
    const CubeStyle &s;
    const CubeMotion &m;
    QMatrix4x4 turn;    // rotation only
    Cube(int count, const CubeMotion &motion, const CubeStyle &style, int most = 0)
        : n(count), s(style), m(motion)
    {
        dist = distance(n);
        bend = s.shape && n > 1 ? std::sin(std::min(1.f, m.progress) * Pi / 2) : 0;
        lift = cubeLift(m, s);
        scale = 1 - (1 - std::max(0.75f, 1 - most * s.space)) * lift;
        turn.rotate(m.y, 1, 0, 0);
        turn.rotate(-m.x, 0, 1, 0);
        // Turned by hand, the edges must not come through the screen
        const float side = 360.f / n;
        float a = std::fmod(std::abs(m.x), side); if (a > side / 2) a = side - a;
        QMatrix4x4 t; t.rotate(std::min(90.f, std::abs(m.y)), 1, 0, 0); t.rotate(a, 0, 1, 0);
        const float corner = std::max(t.map(QVector3D(-0.5f, 0.5f, dist)).z(), t.map(QVector3D(0.5f, 0.5f, dist)).z());
        zMove = -(corner - dist) * std::max(m.manual, bend) - s.zoom * m.progress * m.progress * (3 - 2 * m.progress) * (1 - 0.6f * m.manual);
        if (bend > 0) zMove -= (std::sqrt((s.shape == 2 ? 0.5f : 0.25f) + dist * dist) - dist) * bend * (1 - m.manual);
    }
    QMatrix4x4 view(bool mirrored, float floor) const
    {
        QMatrix4x4 v = camera();
        v.translate(0, mirrored ? floor * 2 : 0, zMove);
        if (mirrored) v.scale(1, -1, 1);
        v.translate(0, 0, -dist);
        v *= turn;
        v.scale(scale);
        return v;
    }
    QMatrix4x4 face(int i) const { QMatrix4x4 f; f.rotate(i * 360.f / n, 0, 1, 0); return f; }
    QVector3D point(float u, float v, float up) const
    {
        if (bend <= 0) return {u, v, dist + up};
        const float a = u * 2 * Pi / n, R = std::sqrt(0.25f + dist * dist), r = s.shape == 2 ? std::sqrt(R * R + 0.25f - std::min(0.25f, v * v)) : R;
        const QVector3D round(std::sin(a) * r, v, std::cos(a) * r), flat(u, v, dist);
        const QVector3D out = QVector3D(std::sin(a) * bend, s.shape == 2 ? v * bend : 0, mix(1, std::cos(a), bend)).normalized();
        return flat + (round - flat) * bend + out * up;
    }
    // Seen from the front?
    bool front(int i) const
    {
        const QMatrix4x4 t = turn * face(i);
        const QVector3D normal = t.mapVector({0, 0, 1}), at = t.map(QVector3D(0, 0, dist)) * scale + QVector3D(0, 0, zMove - dist - ZCamera);
        return QVector3D::dotProduct(normal, at) < 0;
    }
    float depth(int i) const { return (turn * face(i)).map(QVector3D(0, 0, dist)).z(); }
};
}
bool cubeFaceVisible(int i, int count, const CubeMotion &m, const CubeStyle &s)
{
    if ((s.alwaysClear ? m.progress : m.manual) > 0 && s.opacity < 1) return true;
    if (m.manual > 0 && (!s.caps || cubeLift(m, s) > 0)) return true;
    const Cube c(count, m, s);
    return c.front(i) || c.bend > 0;
}
void cubeGlass(Painter &p, const std::string &name, CubeFace &face, Blur blur, bool same)
{
    if (std::none_of(face.windows.begin(), face.windows.end(), [](const CubeWindow &w) { return w.glassy; })) return;
    const auto place = [](CubeWindow &one, Tex back) { one.glass.back = back; one.glass.map = one.place; one.glass.screen = false; };
    if (same) {
        bool all = true;
        for (size_t k = 0; k < face.windows.size(); ++k) if (face.windows[k].glassy) all = all && p.has(name + "/" + std::to_string(k) + "/1");
        if (all) {
            for (size_t k = 0; k < face.windows.size(); ++k) if (face.windows[k].glassy) place(face.windows[k], p.target(name + "/" + std::to_string(k) + "/1").tex);
            return;
        }
    }
    const int w = std::max(2, face.base.w / 2), h = std::max(2, face.base.h / 2);
    const std::string sum = name + "/sum";
    p.begin(sum, w, h, false); glDisable(GL_BLEND); p.copy(face.base, w, h);
    QMatrix4x4 flat; flat.ortho(0, 1, 1, 0, -1, 1);
    for (size_t k = 0; k < face.windows.size(); ++k) {
        CubeWindow &one = face.windows[k];
        if (one.glassy) {
            const Tex now = p.end();
            place(one, p.blur(name + "/" + std::to_string(k), now, blur, true, one.place));
            p.again(sum);
        }
        const QRectF &r = one.place; Mesh m;
        const auto v = [&](QPointF q, float a, float b) { V x{float(q.x()), float(q.y()), 0, a, b}; x.a = one.opacity; return x; };
        quad(m, v(r.topLeft(), 0, 0), v(r.topRight(), 1, 0), v(r.bottomRight(), 1, 1), v(r.bottomLeft(), 0, 1));
        Look look; look.tex = one.tex; look.glass = one.glassy ? &one.glass : nullptr; p.draw(flat, m, look);
    }
    p.end();
}
void drawCube(Painter &p, float w, float h, const std::vector<CubeFace> &faces, const CubeMotion &m, const CubeStyle &s, Tex wallpaper, Tex cap, float time)
{
    size_t most = 0;
    for (const CubeFace &f : faces) most = std::max(most, f.windows.size());
    const Cube c(faces.size(), m, s, most);
    const float clear = mix(1, s.opacity, s.alwaysClear ? std::max(m.progress, m.manual) : m.manual);

    // Behind it
    if (s.sky == 3 && wallpaper) p.copy(wallpaper, w, h);
    else if (s.sky == 1 || s.sky == 2) {
        QMatrix4x4 eye; eye.rotate(m.x, 0, 1, 0); eye.rotate(-m.y * 0.6f, 1, 0, 0);
        p.sky(eye, time, s.sky, w, h);
    } else { glClearColor(0, 0, 0, 1); glClear(GL_COLOR_BUFFER_BIT); }

    std::vector<int> back, front;
    for (int i = 0; i < c.n; ++i) (c.front(i) ? front : back).push_back(i);
    const auto far = [&](int a, int b) { return c.depth(a) < c.depth(b); };
    std::sort(back.begin(), back.end(), far); std::sort(front.begin(), front.end(), far);

    const auto sheet = [&](const QRectF &r, float up, float alpha, int cells) {
        Mesh mesh;
        const int nx = c.bend > 0 ? cells : 1, ny = c.bend > 0 && s.shape == 2 ? cells : 1;
        const auto at = [&](int i, int j) {
            const float a = float(i) / nx, b = float(j) / ny;
            const QVector3D q = c.point(r.x() + r.width() * a - 0.5f, 0.5f - (r.y() + r.height() * b), up);
            V v{q.x(), q.y(), q.z(), a, b}; v.a = alpha;
            return v;
        };
        for (int j = 0; j < ny; ++j) for (int i = 0; i < nx; ++i) quad(mesh, at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1));
        return mesh;
    };
    const auto drawFace = [&](const QMatrix4x4 &view, int i, bool isFront) {
        const CubeFace &f = faces[i];
        const QMatrix4x4 t = view * c.face(i);
        const auto base = [&] {
            Look look; look.tex = f.base;
            p.draw(t, sheet({0, 0, 1, 1}, 0, clear, 32), look);
        };
        const auto window = [&](size_t k) {
            const CubeWindow &one = f.windows[k];
            Look look; look.tex = one.tex; look.glass = one.glassy ? &one.glass : nullptr;
            // Those that float stay a little more solid than the face. Glass stays as it is: seen through,
            // everything sharp behind it would shine through its blur
            p.draw(t, sheet(one.place, (k + 1) * s.space * c.lift, one.opacity * (one.glassy ? 1 : mix(clear, 1, 0.5f * c.lift)), 16), look);
        };
        if (isFront) { base(); for (size_t k = 0; k < f.windows.size(); ++k) window(k); }
        else { for (size_t k = f.windows.size(); k-- > 0;) window(k); base(); }
    };
    const auto drawCap = [&](const QMatrix4x4 &view, bool top) {
        if (!s.caps || c.n < 3) return;
        Mesh mesh;
        const float y = top ? 0.5f : -0.5f, R = 2 * std::sqrt(0.25f + c.dist * c.dist);
        const int parts = c.bend > 0 ? 16 : 1, rings = c.bend > 0 && s.shape == 2 ? 8 : 1;
        for (int i = 0; i < c.n; ++i) {
            const QMatrix4x4 f = c.face(i);
            const auto at = [&](int k, int ring) {
                const float in = float(ring) / rings;
                QVector3D q = c.point(float(k) / parts - 0.5f, y, 0); q.setX(q.x() * in); q.setZ(q.z() * in);
                if (s.shape == 2) { const float up = std::sqrt(R * R / 4 + 0.25f - in * in * R * R / 4) - 0.5f; q.setY(q.y() + (top ? 1 : -1) * up * c.bend); }
                q = f.map(q);
                V v{q.x(), q.y(), q.z(), 0.5f + q.x() / R, 0.5f + (top ? 1 : -1) * q.z() / R};
                v.a = std::min(1.f, clear + 0.1f); v.r = v.g = v.b = top ? 1 : 0.8f;
                return v;
            };
            for (int k = 0; k < parts; ++k) for (int r = 0; r < rings; ++r) quad(mesh, at(k, r), at(k + 1, r), at(k + 1, r + 1), at(k, r + 1));
        }
        Look look; look.tex = cap;
        p.draw(view, mesh, look);
    };
    const auto all = [&](const QMatrix4x4 &view) {
        const bool open = clear < 1 || c.lift > 0 || !s.caps || c.bend > 0;
        if (open) for (int i : back) drawFace(view, i, false);
        // Which of the two looks at the viewer
        const float eyeUp = c.turn.transposed().mapVector(QVector3D(0, 0, ZCamera + c.dist - c.zMove)).y();
        const bool topSeen = eyeUp > 0.5f * c.scale;
        drawCap(view, !topSeen);
        if (eyeUp > -0.5f * c.scale && !topSeen) drawCap(view, true);
        for (int i : front) drawFace(view, i, true);
        if (topSeen) drawCap(view, true);
        else if (eyeUp < -0.5f * c.scale) drawCap(view, false);
    };
    if (s.reflection && m.progress > 0.001f) {
        // The floor is where the lowest corner is
        float floor = 0;
        for (int i = 0; i < c.n; ++i) floor = std::min(floor, (c.turn * c.face(i)).map(QVector3D(-0.5f, -0.5f, c.dist) * c.scale).y());
        all(c.view(true, floor));
        const QMatrix4x4 flat = camera();
        const float a = std::min(1.f, m.progress * 4);
        Mesh shade, ground;
        quad(shade, {-0.5f, 0, 0, 0, 0, 0, 0, 0, 0.2f * a}, {0.5f, 0, 0, 0, 0, 0, 0, 0, 0.2f * a}, {0.5f, -0.5f, 0, 0, 0, 0, 0, 0, a}, {-0.5f, -0.5f, 0, 0, 0, 0, 0, 0, a});
        quad(ground, {-0.5f, 0, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0}, {0.5f, 0, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0}, {0.5f, -0.5f, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0.55f * a}, {-0.5f, -0.5f, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0.55f * a});
        p.draw(flat, shade, {}); p.draw(flat, ground, {});
    }
    all(c.view(false, 0));
}
}
