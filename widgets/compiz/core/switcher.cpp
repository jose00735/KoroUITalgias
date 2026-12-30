// SPDX-License-Identifier: GPL-2.0-or-later
#include "switcher.h"
#include <QVector3D>
#include <algorithm>
#include <cmath>

namespace Koro
{
static constexpr float Pi = 3.14159265f;
static float mix(float a, float b, float t) { return a + (b - a) * t; }

struct Slot { size_t window; float x, y, z, scale, turn, opacity = 1, light = 1, far = 0; bool main = true; };

static std::vector<Slot> places(float w, float h, const std::vector<SwitchWindow> &windows, float at, const SwitchStyle &s)
{
    std::vector<Slot> row;
    const int n = windows.size();
    const float tw = w * s.size, th = h * s.size, cx = w / 2, cy = h / 2;
    for (int k = 0; k < n; ++k) {
        const QRectF &f = windows[k].frame;
        const float fit = std::min({1.f, tw / float(f.width()), th / float(f.height())});
        if (s.kind == Switch::Ring) {
            const float ea = w * 0.7f / 2, eb = h * 0.6f / 2, a = 2 * Pi * (at - k) / n;
            Slot o{size_t(k), cx + ea * std::sin(a), cy + eb * std::cos(a), 0, 0, 0};
            const float near = (std::cos(a) + 1) / 2, small = std::min({1.f, w * 0.27f / float(f.width()), h * 0.30f / float(f.height())});
            o.scale = small * mix(0.4f, 1, near); o.light = mix(0.5f, 1, near); o.far = 1 - near;
            row.push_back(o);
            continue;
        }
        for (int i = 0; i < 2; ++i) {
            Slot o{size_t(k), cx, cy + th / 2 - float(f.height()) / 2 * fit, 0, fit, 0};
            float d = at - k;
            // Every window is there twice, so that the row has no end
            if (s.kind == Switch::Cover) {
                if (i) { d += n; if (d > n) d -= 2 * n; }
                const float half = std::floor(n / 2.f), space = tw * std::cos(std::sin(Pi / 4) * Pi / 3), pos = std::clamp(d, -1.f, 1.f);
                o.opacity = 1 - std::clamp(std::abs(d) - half, 0.f, 1.f);
                if (std::abs(d) < 1) {
                    o.x = cx + std::sin(pos * Pi / 2) * space; o.z = -std::abs(d) * tw / 2; o.turn = std::sin(pos * Pi / 2) * -60;
                } else {
                    const float rad = space / w / std::sin(Pi / 6), a = Pi / std::max(72.f, n * 2.f) * (d - pos) + pos * Pi / 6;
                    o.x = cx + std::sin(a) * rad * w; o.turn = -(90 - std::abs(a) * 180 / Pi) * pos;
                    o.z = -tw / 2 + (std::cos(a) - std::cos(Pi / 6)) * rad * w;
                }
                o.far = std::abs(d); o.main = std::abs(d) <= n / 2.f;
            } else {
                if (i) { d += n; if (d > 1) d -= 2 * n; }
                o.opacity = d > 0 ? std::max(0.f, 1 - d) : d < -(n - 1) ? std::max(0.f, n + d) : 1;
                const float a = Pi / 6;
                o.x = cx + std::sin(a) * d * tw / 2; o.z = std::cos(a) * d * (d > 0 ? 1.5f : 1) * tw / 2; o.turn = 30;
                o.far = -d; o.main = d <= 0 && d > -n;
            }
            if (o.opacity > 0) row.push_back(o);
        }
    }
    std::stable_sort(row.begin(), row.end(), [](const Slot &a, const Slot &b) { return a.far > b.far; });
    return row;
}
void drawSwitcher(Painter &p, float w, float h, const std::vector<SwitchWindow> &windows, float at, float open, const SwitchStyle &s, Tex title, const std::vector<int> &order, const std::vector<SwitchWindow> &still)
{
    const QMatrix4x4 view = pixelView(w, h);
    const float floor = h / 2 + h * s.size / 2;
    const auto row = places(w, h, windows, at, s);
    const auto draw = [&](const SwitchWindow &win, const Slot &o, bool mirrored) {
        const QPointF c = win.frame.center();
        // On the way there it comes from where it was. The second copy only appears
        const bool here = o.main && !win.minimized;
        const float e = here ? open : 1, alpha = o.opacity * win.opacity * (here ? mix(1, 1, open) : open);
        if (alpha <= 0.002f) return;
        QMatrix4x4 t = view;
        if (mirrored) { t.translate(0, 2 * floor, 0); t.scale(1, -1, 1); }
        t.translate(mix(c.x(), o.x, e), mix(c.y(), o.y, e), o.z * e);
        t.rotate(o.turn * e, 0, 1, 0);
        t.scale(mix(1, o.scale, e));
        const QRectF r = win.picture.translated(-c);
        const float l = mix(1, o.light, open);
        Mesh m;
        const auto v = [&](QPointF q, float a, float b) { V x{float(q.x()), float(q.y()), 0, a, b}; x.r = x.g = x.b = l; x.a = alpha; return x; };
        quad(m, v(r.topLeft(), 0, 0), v(r.topRight(), 1, 0), v(r.bottomRight(), 1, 1), v(r.bottomLeft(), 0, 1));
        Look look; look.tex = win.tex; look.glass = win.glassy ? &win.glass : nullptr;
        p.draw(t, m, look);
    };
    const auto one = [&](const Slot &o, bool mirrored) { draw(windows[o.window], o, mirrored); };
    if (s.reflection && s.kind != Switch::Ring && open > 0) {
        for (const Slot &o : row) { Slot q = o; q.opacity *= open * open * 0.45f; one(q, true); }
        // The floor of Compiz: a pale shine that grows towards the viewer
        Mesh g;
        quad(g, {0, h / 2, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0}, {w, h / 2, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0}, {w, h, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0.45f * open}, {0, h, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0.45f * open});
        p.draw(view, g, {});
    }
    if (order.empty()) for (const Slot &o : row) one(o, false);
    else {
        // Each window once at its place; its second copy, that only fades, below all
        std::vector<const Slot *> first(windows.size());
        for (const Slot &o : row) if (o.main && !first[o.window]) first[o.window] = &o;
        for (const Slot &o : row) if (first[o.window] != &o && !o.main) one(o, false);
        for (const int k : order) {
            if (k >= 0) { if (first[k]) one(*first[k], false); continue; }
            const SwitchWindow &win = still[-k - 1]; const QPointF c = win.frame.center();
            draw(win, Slot{0, float(c.x()), float(c.y()), 0, 1, 0}, false);
        }
    }
    if (title && open > 0) {
        const float x = std::round((w - title.w) / 2), y = std::round(s.kind == Switch::Ring ? (h - title.h) / 2 : std::min(h - title.h * 1.3f, floor + h * 0.06f));
        Mesh m; const auto v = [&](float a, float b) { V q{x + a * title.w, y + b * title.h, 0, a, b}; q.a = open; return q; };
        quad(m, v(0, 0), v(1, 0), v(1, 1), v(0, 1));
        Look look; look.tex = title; p.draw(view, m, look);
    }
}

// The wall in units of one desktop; the camera goes back until all of it can be seen
static QVector3D expoPoint(const ExpoWall &wall, float x, float y, float open, const ExpoStyle &s, float *back)
{
    const int columns = std::max(1, wall.columns), rows = std::max<int>(1, (wall.desktops.size() + columns - 1) / columns);
    const float gap = s.gap * open, W = columns + (columns - 1) * gap, H = rows + (rows - 1) * gap;
    const float need = std::max(W, H + (s.reflection ? 0.25f : 0.f)) * 1.12f;
    *back = -(need - 1) * ZCamera * open;
    const float cx = wall.current % columns, cy = wall.current / columns;
    x = mix(x - cx, x - (columns - 1) / 2.f, open) + (std::floor(x + 0.5f) - (columns - 1) / 2.f) * gap;
    y = mix(y - cy, y - (rows - 1) / 2.f, open) + (std::floor(y + 0.5f) - (rows - 1) / 2.f) * gap;
    const float bend = s.curve * open * 0.5f, z = bend > 0 && columns > 1 ? x * x * bend * 0.6f / std::max(1.f, W / 3) : 0;
    return {x, -y + (s.reflection ? 0.08f * need * open : 0), z};
}
static V expoVertex(const ExpoWall &wall, int i, float a, float b, float open, const ExpoStyle &s, float *back)
{
    // Not quite at the edge, so that rounding does not give it to the next desktop
    const int columns = std::max(1, wall.columns);
    const float x = i % columns + (a - 0.5f) * 0.9999f, y = i / columns + (b - 0.5f) * 0.9999f;
    const QVector3D q = expoPoint(wall, x, y, open, s, back);
    return {q.x(), q.y(), q.z(), a, b};
}
QPolygonF expoPlace(float w, float h, const ExpoWall &wall, int i, float open, const ExpoStyle &s)
{
    QPolygonF out;
    for (auto [a, b] : {std::pair{0.f, 0.f}, {1.f, 0.f}, {1.f, 1.f}, {0.f, 1.f}}) {
        float back; const V v = expoVertex(wall, i, a, b, open, s, &back);
        QMatrix4x4 t = camera(); t.translate(0, 0, back);
        const QVector3D q = t.map(QVector3D(v.x, v.y, v.z));
        out << QPointF((q.x() + 1) / 2 * w, (1 - q.y()) / 2 * h);
    }
    return out;
}
void drawExpo(Painter &p, float, float, const ExpoWall &wall, float open, const ExpoStyle &s)
{
    glClearColor(0, 0, 0, 1); glClear(GL_COLOR_BUFFER_BIT);
    const int columns = std::max(1, wall.columns), rows = std::max<int>(1, (wall.desktops.size() + columns - 1) / columns);
    const float gap = s.gap * open, need = std::max(columns + (columns - 1) * gap, rows + (rows - 1) * gap + (s.reflection ? 0.25f : 0.f)) * 1.12f;
    const float floor = -(rows + (rows - 1) * gap) / 2 + (s.reflection ? 0.08f * need : 0);
    const auto all = [&](bool mirrored) {
        for (size_t i = 0; i < wall.desktops.size(); ++i) {
            if (!wall.desktops[i] || (mirrored && int(i) / columns != rows - 1)) continue;
            Mesh m; float back = 0; const int cells = s.curve > 0 && columns > 1 ? 12 : 1;
            const float light = i < wall.light.size() ? wall.light[i] : 1;
            for (int k = 0; k < cells; ++k) {
                V v[4]; const float a = float(k) / cells, b = float(k + 1) / cells;
                v[0] = expoVertex(wall, i, a, 0, open, s, &back); v[1] = expoVertex(wall, i, b, 0, open, s, &back); v[2] = expoVertex(wall, i, b, 1, open, s, &back); v[3] = expoVertex(wall, i, a, 1, open, s, &back);
                for (V &q : v) { q.r = q.g = q.b = mix(1, light, open); if (mirrored) q.a = open * std::max(0.f, q.v - 0.45f); }
                quad(m, v[0], v[1], v[2], v[3]);
            }
            QMatrix4x4 t = camera(); t.translate(0, 0, back);
            if (mirrored) { t.translate(0, 2 * floor, 0); t.scale(1, -1, 1); }
            Look look; look.tex = wall.desktops[i]; p.draw(t, m, look);
        }
    };
    if (s.reflection && open > 0) {
        all(true);
        Mesh g; const float a = 0.35f * open;
        quad(g, {-0.5f, 0, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0}, {0.5f, 0, 0, 0, 0, 0.7f, 0.7f, 0.7f, 0}, {0.5f, -0.5f, 0, 0, 0, 0.7f, 0.7f, 0.7f, a}, {-0.5f, -0.5f, 0, 0, 0, 0.7f, 0.7f, 0.7f, a});
        p.draw(camera(), g, {});
    }
    all(false);
}
}
