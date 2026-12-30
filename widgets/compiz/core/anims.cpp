// SPDX-License-Identifier: GPL-2.0-or-later
#include "anims.h"
#include <QQuaternion>
#include <algorithm>
#include <cmath>

namespace Koro
{
static constexpr float Pi = 3.14159265f;
static float sigmoid(float x, float s = 10) { return 1 / (1 + std::exp(-s * 2 * (x - 0.5f))); }
static float eased(float x) { return (sigmoid(x) - sigmoid(0)) / (sigmoid(1) - sigmoid(0)); }
static float sigmoid2(float x, float s) { return 1 / (1 + std::exp(-s * 2 * (x - 0.5f))); }
static float decelerate(float p) { const float x = 1 - p; return 1 - (sigmoid2(0.5f + x * 0.25f, 8) - sigmoid2(0.5f, 8)) / (sigmoid2(0.75f, 8) - sigmoid2(0.5f, 8)); }
static float unit(float x) { return std::clamp(x, 0.f, 1.f); }
static float mix(float a, float b, float t) { return a + (b - a) * t; }

struct Kind { const char *name; float ms; };
static constexpr Kind kinds[] = {
    {"airplane", 1300}, {"beam", 600}, {"burn", 700}, {"curvedfold", 350}, {"domino", 900}, {"dream", 400}, {"explode", 900}, {"fold", 800}, {"glide", 250},
    {"horizontalfolds", 400}, {"leafspread", 950}, {"magiclamp", 350}, {"razr", 800}, {"sidekick", 450}, {"skewer", 800}, {"vacuum", 350}, {"wave", 400}, {"zoom", 250},
};
const QStringList &Animation::names()
{
    static const QStringList list = [] { QStringList l; for (const Kind &k : kinds) l << QString::fromLatin1(k.name); return l; }();
    return list;
}
float Animation::duration(const QString &name)
{
    for (const Kind &k : kinds) if (name == QLatin1String(k.name)) return k.ms;
    return 300;
}

void Particles::step(float ms)
{
    // Compiz moves them a step per picture, meant for 60 a second
    const float speed = ms / 50, step = ms / 16.7f / (slowdown * 10);
    active = false;
    for (Particle &p : all) {
        if (p.life <= 0) continue;
        p.x += p.xi * step; p.y += p.yi * step;
        p.xi += p.xg * speed; p.yi += p.yg * speed;
        p.xg = p.x < p.xo ? 1 : -1;
        p.life -= p.fade * speed;
        active |= p.life > 0;
    }
}
void Particles::mesh(Mesh &light, Mesh &dark) const
{
    for (const Particle &p : all) {
        if (p.life <= 0) continue;
        const float w = p.w / 2 * (1 + p.wMod * p.life), h = p.h / 2 * (1 + p.hMod * p.life), a = p.life * p.a;
        const auto put = [&](Mesh &m, float r, float g, float b, float a) {
            quad(m, {p.x - w, p.y - h, 0, 0, 0, r, g, b, a}, {p.x + w, p.y - h, 0, 1, 0, r, g, b, a}, {p.x + w, p.y + h, 0, 1, 1, r, g, b, a}, {p.x - w, p.y + h, 0, 0, 1, r, g, b, a});
        };
        if (darken > 0) put(dark, 0, 0, 0, a * darken);
        put(light, std::max(0.f, p.r), std::max(0.f, p.g), std::max(0.f, p.b), a);
    }
}

Animation::Animation(const QString &name, const Scene &scene)
    : m_name(name)
    , m(scene)
    , m_random(scene.seed)
{
    if (!names().contains(name)) m_name = names()[scene.seed % names().size()]; // "random"
    setup();
}
V Animation::vertex(const QVector3D &p, QPointF at, float light, float alpha, bool) const
{
    V v{p.x(), p.y(), p.z(), float((at.x() - m.picture.x()) / m.picture.width()), float((at.y() - m.picture.y()) / m.picture.height())};
    v.r = v.g = v.b = light; v.a = alpha;
    return v;
}
void Animation::tiles(int nx, int ny, float thickness)
{
    m_thickness = thickness;
    const float w = m.window.width() / nx, h = m.window.height() / ny;
    for (int j = 0; j < ny; ++j) for (int i = 0; i < nx; ++i) {
        Piece p;
        p.corners = {{-w / 2, -h / 2, 0}, {w / 2, -h / 2, 0}, {w / 2, h / 2, 0}, {-w / 2, h / 2, 0}};
        p.middle = QVector3D(m.window.x() + (i + 0.5f) * w, m.window.y() + (j + 0.5f) * h, 0);
        p.rel = QPointF((i + 0.5) / nx, (j + 0.5) / ny);
        p.i = j * nx + i;
        m_pieces.push_back(p);
    }
}
void Animation::setup()
{
    const float W = m.window.width(), H = m.window.height(), far = 0.8f * ZCamera * m.w, dot = std::max(1.f, m.h / 1080);
    if (m_name == u"domino" || m_name == u"razr") {
        const bool razr = m_name == u"razr";
        // The pieces fall towards the edge that is nearest
        const bool down = m.window.center().y() < m.h / 2;
        const float least = std::min(30 * dot, W);
        const int nx = std::max(1, W / 20 < least ? int(W / least) : 20);
        const float cw = W / nx;
        const int ny = std::max(1, int(H / (cw * (razr ? 1 : 1.25f))));
        const float ch = H / ny, thick = std::min(cw, ch) / 3.5f, startEdge = 0.5f / ny, randMax = 0.2f;
        tiles(nx, ny, thick);
        const float rise = razr ? (1 - randMax) / ny : 0.2f, fade = razr ? rise / 2 : 0.18f;
        std::vector<float> seeds(nx); for (float &s : seeds) s = rnd();
        for (Piece &p : m_pieces) {
            p.axis = QVector3D(down ? -1 : 1, 0, 0);
            const float edge = down ? 1 - p.rel.y() : p.rel.y(), late = seeds[std::min(nx - 1, int(p.rel.x() * nx))] * randMax;
            const float part = ny > 1 ? (edge - startEdge) / (1 - 2 * startEdge) : 1;
            p.length = rise;
            p.start = part * (1 - rise - randMax) + late;
            if (razr) { p.turn = -180; p.pivot = QVector3D(0, down ? -ch / 2 : ch / 2, thick / 2); p.fadeStart = p.start + rise / 2; }
            else { p.turn = -90; p.by = QVector3D(0, (down ? -1 : 1) * (ch / 2 + thick), ch / 2 - thick / 2); p.fadeStart = p.start + rise - late + 0.03f; }
            p.fadeStart = std::min(p.fadeStart, 1 - fade); p.fadeLength = fade;
        }
    } else if (m_name == u"explode") {
        tiles(13, 10, 15 * dot);
        for (Piece &p : m_pieces) {
            p.axis = QVector3D(rnd(), rnd(), rnd()).normalized();
            const float speed = far / 10 * (0.2f + rnd()), xx = 2 * (p.rel.x() - 0.5), yy = 2 * (p.rel.y() - 0.5);
            const float middle = std::max(0.f, 1 - std::sqrt(xx * xx + yy * yy) / 1.41421f);
            p.by = QVector3D(speed * 2 * (xx + 0.5f * (rnd() - 0.5f)), speed * 2 * (yy + 0.5f * (rnd() - 0.5f)), speed * 10 * (0.1f + rnd() * std::sqrt(middle)) * 0.5f);
            p.turn = rnd() * 540 - 270;
        }
        m_allFade = 0.3f;
    } else if (m_name == u"leafspread") {
        tiles(20, 14, 15 * dot * 0.4f);
        const float fade = 0.26f, late = 0.07f, fx = W / (800 * dot), fy = H / (800 * dot), fz = (fx + fy) / 2;
        for (Piece &p : m_pieces) {
            p.axis = QVector3D(rnd(), rnd(), rnd()).normalized();
            const float speed = far / 10 * (0.2f + rnd()), xx = 2 * (p.rel.x() - 0.5), yy = 2 * (p.rel.y() - 0.5);
            p.by = QVector3D(speed * fx * 3.5f * (xx + 0.5f * (rnd() - 0.5f)), speed * fy * 3.5f * (yy + 0.5f * (rnd() - 0.5f)), speed * fz * 7 * (rnd() - 0.5f) * 2 * 0.5f);
            p.start = p.rel.y() * (1 - fade - late) + late * rnd(); p.length = 1;
            p.fadeStart = std::min(p.start + 0.4f, 1 - fade); p.fadeLength = fade;
            p.turn = 150;
        }
    } else if (m_name == u"skewer") {
        tiles(6, 4, 0);
        std::vector<int> times(m_pieces.size()); for (size_t i = 0; i < times.size(); ++i) times[i] = i;
        std::shuffle(times.begin(), times.end(), m_random);
        for (Piece &p : m_pieces) {
            p.by = QVector3D(0, 0, (rnd() < 0.5f ? -1 : 0.9f) * far);
            p.start = 0.8f / m_pieces.size() * times[p.i]; p.length = 1 - p.start;
            p.fadeStart = p.start + 0.2f; p.fadeLength = 1 - p.fadeStart;
        }
        m_square = true; m_decelerate = false; m_wholePerspective = true;
    } else if (m_name == u"glide") {
        m_flyAway = true;
    } else if (m_name == u"burn") {
        m_particles.all.resize(1000); m_particles.slowdown = 0.5f; m_particles.darken = 0.5f;
    } else if (m_name == u"beam") {
        m_particles.all.resize(std::max(20, int(W / (5 * dot)))); m_particles.slowdown = 1; m_particles.darken = 0;
    }
}
// A window as a net of points that are moved one by one. Compiz has the net include the shadow
void Animation::grid(int nx, int ny, const Place &place, Mesh &out, float alpha, bool shade) const
{
    std::vector<V> net; net.reserve((nx + 1) * (ny + 1));
    for (int j = 0; j <= ny; ++j) for (int i = 0; i <= nx; ++i) {
        const QPointF at(m.picture.x() + m.picture.width() * i / nx, m.picture.y() + m.picture.height() * j / ny);
        float light = 1;
        const QVector3D p = place(at, light);
        net.push_back(vertex(p, at, shade ? light : 1, alpha));
    }
    for (int j = 0; j < ny; ++j) for (int i = 0; i < nx; ++i) {
        const int k = j * (nx + 1) + i;
        quad(out, net[k], net[k + 1], net[k + nx + 2], net[k + nx + 1]);
    }
}
void Animation::pieces(float f, Mesh &out)
{
    const float D = ZCamera * m.w, t = m_thickness * std::min(1.f, f / 0.05f);
    const QVector3D sun = QVector3D(-0.35f, -0.45f, 0.82f).normalized();
    for (const Piece &p : m_pieces) {
        float move = unit((f - p.start) / std::max(0.0001f, p.length));
        move = m_square ? move * move : m_decelerate ? decelerate(move) : move;
        float alpha = f > p.fadeStart ? 1 - unit((f - p.fadeStart) / p.fadeLength) : 1;
        if (m_allFade > 0) alpha *= f > 1 - m_allFade ? (1 - f) / m_allFade : 1;
        if (alpha <= 0) continue;
        const QQuaternion turn = QQuaternion::fromAxisAndAngle(p.axis, move * p.turn);
        const QVector3D middle = p.middle + p.by * move;
        const float cx = (m_wholePerspective ? float(m.window.center().x()) : middle.x()) - m.w / 2, cy = (m_wholePerspective ? float(m.window.center().y()) : middle.y()) - m.h / 2;
        const auto at = [&](const QVector3D &c, float z) {
            QVector3D q = middle + p.pivot + turn.rotatedVector(c + QVector3D(0, 0, z) - p.pivot);
            // Every piece is seen as if it were in the middle of the screen
            return QVector3D(q.x() - cx * q.z() / D, q.y() - cy * q.z() / D, q.z());
        };
        const auto light = [&](const QVector3D &n) { return mix(1, 0.55f + 0.45f * std::abs(QVector3D::dotProduct(turn.rotatedVector(n), sun)) / 0.82f, std::min(1.f, move * 4)); };
        const auto put = [&](const QVector3D &c, float z, float l) { return vertex(at(c, z), QPointF(p.middle.x() + c.x(), p.middle.y() + c.y()), std::min(1.15f, l), alpha); };
        const auto &c = p.corners;
        const float front = light({0, 0, 1});
        quad(out, put(c[0], t / 2, front), put(c[1], t / 2, front), put(c[2], t / 2, front), put(c[3], t / 2, front));
        if (t > 0.5f) {
            quad(out, put(c[1], -t / 2, front * 0.8f), put(c[0], -t / 2, front * 0.8f), put(c[3], -t / 2, front * 0.8f), put(c[2], -t / 2, front * 0.8f));
            for (int i = 0; i < 4; ++i) {
                const QVector3D &a = c[i], &b = c[(i + 1) % 4];
                const float l = 0.8f * light(QVector3D::crossProduct(b - a, {0, 0, 1}).normalized());
                quad(out, put(a, -t / 2, l), put(b, -t / 2, l), put(b, t / 2, l), put(a, t / 2, l));
            }
        }
    }
}
// Fold: rows are folded up, then the last row from both sides
void Animation::fold(float f, Mesh &out)
{
    const int nx = 3, ny = 3;
    const float w = m.window.width() / nx, h = m.window.height() / ny, D = ZCamera * m.w;
    const float part = 1.f / (ny + 2 * (nx / 2) + 1), rows = (ny - 1) * part;
    const auto put = [&](int column, int row, const std::function<QVector3D(float, float)> &place, float light, float alpha) {
        const auto corner = [&](float a, float b) {
            QVector3D q = place(a * w, b * h);
            const float cx = m.window.center().x() - m.w / 2, cy = m.window.center().y() - m.h / 2;
            q += QVector3D(-cx * q.z() / D, -cy * q.z() / D, 0);
            return vertex(q, QPointF(m.window.x() + (column + a) * w, m.window.y() + (row + b) * h), light, alpha);
        };
        quad(out, corner(0, 0), corner(1, 0), corner(1, 1), corner(0, 1));
    };
    const float x0 = m.window.x(), y0 = m.window.y();
    for (int row = 0; row < ny - 1; ++row) for (int c = 0; c < nx; ++c) {
        // Turns around its lower edge until it lies on the next row, and goes on with that one
        const float a = unit((f - row * part) / (2 * part)) * Pi, alpha = 1 - unit((f - row * part - part) / part);
        if (alpha <= 0) continue;
        const float hinge = y0 + (row + 1) * h;
        put(c, row, [&](float x, float y) { const float r = h - y; return QVector3D(x0 + c * w + x, hinge - std::cos(a) * r, std::sin(a) * r); }, 1 - 0.35f * std::sin(a), alpha);
    }
    for (int c = 0; c < nx; ++c) {
        const int order = c == 0 ? 0 : c == 2 ? 1 : 2;
        const float start = rows + order * part * 0.75f, a = unit((f - start) / (part * 1.5f)) * (c == 1 ? Pi / 2 : Pi), alpha = 1 - unit((f - start - part * 0.75f) / (part * 0.75f));
        if (alpha <= 0) continue;
        put(c, ny - 1, [&](float x, float y) {
            const float py = y0 + (ny - 1) * h + y;
            if (c == 0) return QVector3D(x0 + w - std::cos(a) * (w - x), py, std::sin(a) * (w - x));
            if (c == 2) return QVector3D(x0 + 2 * w + std::cos(a) * x, py, std::sin(a) * x);
            return QVector3D(x0 + 1.5f * w + std::cos(a) * (x - w / 2), py, std::sin(a) * (x - w / 2));
        }, 1 - 0.35f * std::abs(std::sin(a)), alpha);
    }
}
// The window folds itself into a paper plane and flies to the icon, or to the pointer
void Animation::airplane(float f, Mesh &out)
{
    const float W = m.window.width(), H2 = m.window.height() / 2, H3 = m.window.height() / 3, H6 = m.window.height() / 6, H4 = m.window.height() / 4, R = W - H2, D = ZCamera * m.w;
    struct Part { float x[4], y[4]; QVector3D pivot, axis; float turn, a, b, pivotB; };
    // top left, bottom left, bottom right, top right
    const Part parts[] = {
        {{-H2, -H2, -H3, -H3}, {0, H2, H2, H6}, {-H4, H4, 0}, {1, 1, 0}, 179.5f, 84, 0, 0},
        {{-H3, -H3, 0, 0}, {H6, H2, H2, H2}, {-H4, H4, 0}, {1, 1, 0}, 179.5f, 84, -84, H6},
        {{-H3, 0, R, R}, {H6, H2, H2, H6}, {}, {1, 0, 0}, 0, 84, -84, H6},
        {{-H2, -H3, R, R}, {0, H6, H6, 0}, {}, {1, 0, 0}, 0, 84, 0, 0},
        {{-H3, -H2, R, R}, {-H6, 0, 0, -H6}, {}, {1, 0, 0}, 0, -84, 0, 0},
        {{0, -H3, R, R}, {-H2, -H6, -H6, -H2}, {}, {1, 0, 0}, 0, -84, 84, -H6},
        {{-H3, -H3, -H3, 0}, {-H2, -H6, -H6, -H2}, {-H4, -H4, 0}, {1, -1, 0}, -179.5f, -84, 84, -H6},
        {{-H2, -H2, -H3, -H3}, {-H2, 0, -H6, -H2}, {-H4, -H4, 0}, {1, -1, 0}, -179.5f, -84, 0, 0},
    };
    const float one = unit(f / 0.19f), two = unit((f - 0.19f) / 0.19f), three = unit((f - 0.38f) / 0.19f), four = unit((f - 0.58f) / 0.09f), five = unit((f - 0.59f) / 0.41f);
    const bool opening = m.event == Event::Open || m.event == Event::Unminimize;
    const float theta = -five * Pi / 2, side = opening ? -1 : 1;
    const QVector3D start(m.window.x() + H2, m.window.y() + H2, 0);
    QVector3D middle = start + QVector3D(side * m.w * 0.4f * std::sin(2 * theta) + (m.icon.center().x() - start.x()) * five, (m.icon.center().y() - start.y()) * -std::sin(theta), 0);
    float heading = ((std::atan(2.f) + Pi / 2) * std::sin(theta) - Pi / 2) * 180 / Pi + 90;
    if (!opening) heading = -heading;
    const float scale = 1 / (1 + five * 6 * W / (m.w / 2)), alpha = f > 0.9f ? (1 - f) / 0.1f : 1;
    QMatrix4x4 fly;
    fly.rotate(four * 90, 1, 0, 0); fly.rotate(-four * 10, 0, 1, 0); fly.rotate(four > 0 ? heading : 0, 0, 0, 1); fly.scale(scale);
    for (const Part &p : parts) {
        QMatrix4x4 t = fly;
        t.rotate(two * p.a, 1, 0, 0);
        t.translate(0, p.pivotB); t.rotate(three * p.b, 1, 0, 0); t.translate(0, -p.pivotB);
        t.translate(p.pivot); t.rotate(one * p.turn, p.axis); t.translate(-p.pivot);
        const QVector3D n = t.mapVector({0, 0, 1}).normalized();
        const float light = mix(1, 0.6f + 0.4f * std::abs(QVector3D::dotProduct(n, QVector3D(-0.3f, -0.5f, 0.8f).normalized())), std::min(1.f, f * 6));
        V v[4];
        for (int i = 0; i < 4; ++i) {
            QVector3D q = middle + t.map(QVector3D(p.x[i], p.y[i], 0));
            q += QVector3D(-(middle.x() - m.w / 2) * q.z() / D, -(middle.y() - m.h / 2) * q.z() / D, 0);
            v[i] = vertex(q, QPointF(start.x() + p.x[i], start.y() + p.y[i]), light, alpha);
        }
        quad(out, v[0], v[3], v[2], v[1]);
    }
}
void Animation::clip(const QRectF &r, float alpha, Mesh &out) const
{
    const QRectF c = r & m.picture;
    if (c.isEmpty()) return;
    const auto at = [&](QPointF p) { return vertex(QVector3D(p.x(), p.y(), 0), p, 1, alpha); };
    quad(out, at(c.topLeft()), at(c.topRight()), at(c.bottomRight()), at(c.bottomLeft()));
}
void Animation::fire(float y, float height, float ms)
{
    const float life = 0.7f, dot = std::max(0.3f, m.h / 1080), size = m.window.width() / 40 / dot;
    float fresh = std::min(m_particles.all.size() * (ms / 50) * (1.05f - life), m_particles.all.size() / 5.f);
    for (Particle &p : m_particles.all) {
        if (fresh <= 0) break;
        if (p.life > 0) continue;
        p = {};
        p.life = 1; p.fade = rnd() * (1 - life) + 0.2f * (1.01f - life);
        p.w = 5 * dot; p.h = p.w * 1.5f; p.wMod = p.hMod = size * rnd();
        p.x = p.xo = m.window.x() + rnd() * m.window.width(); p.y = y + rnd() * std::max(1.f, height);
        p.xi = (rnd() * 20 - 10) * dot; p.yi = (rnd() * 20 - 15) * dot;
        const float c = rnd() / 1.7f;
        p.r = 1 - c; p.g = 0.2f - c * 0.2f; p.b = 0.0208f - c * 0.0208f; p.a = 1;
        p.xg = -1; p.yg = -3 * dot;
        --fresh;
    }
}
void Animation::beam(float height, float ms)
{
    const float life = 0.7f, dot = std::max(0.3f, m.h / 1080), size = m.window.width() / 40 / dot;
    float fresh = m_particles.all.size() * (ms / 50) * (1.05f - life);
    for (Particle &p : m_particles.all) {
        if (fresh <= 0) break;
        if (p.life > 0) continue;
        const float c = rnd();
        p = {};
        p.life = 1; p.fade = c * (1 - life) + 0.2f * (1.01f - life);
        p.w = 2.5f * 8 * dot; p.h = height; p.wMod = size * 0.2f / 4; p.hMod = size * 0.02f / 4;
        p.x = p.xo = m.window.x() + rnd() * m.window.width(); p.y = m.window.center().y();
        const float k = 0.5f - c * 0.5f / 1.7f;
        p.r = k * 0.9f; p.g = k; p.b = k * 1.25f; p.a = 1;
        --fresh;
    }
}
bool Animation::step(float time, float ms, Drawing &out)
{
    out.window.clear(); out.light.clear(); out.dark.clear(); out.depth = false;
    const bool opening = m.event == Event::Open || m.event == Event::Unminimize;
    const bool toIcon = m.event == Event::Minimize || m.event == Event::Unminimize;
    const float f = opening ? 1 - unit(time) : unit(time);
    const QRectF &w = m.window;
    const QPointF c = w.center(), i = m.icon.center();
    const float D = ZCamera * m.w;
    // Compiz takes a window that is minimized to its icon on top of the effect itself
    const float go = toIcon ? eased(f) : 0, small = toIcon ? mix(1, std::max(0.02f, float(m.icon.width() / w.width())), go) : 1;
    const auto zoomed = [&](QVector3D p) {
        if (!toIcon) return p;
        return QVector3D(mix(c.x(), i.x(), go) + (p.x() - c.x()) * small, mix(c.y(), i.y(), go) + (p.y() - c.y()) * small, p.z() * small);
    };
    const auto centred = [&](QVector3D p) { return QVector3D(p.x() - (c.x() - m.w / 2) * p.z() / D, p.y() - (c.y() - m.h / 2) * p.z() / D, p.z()); };
    bool alive = time < 1;

    if (!m_pieces.empty()) {
        if (alive) pieces(f, out.window);
        out.depth = true;
    } else if (m_name == u"fold") {
        if (alive) fold(f, out.window);
        out.depth = true;
    } else if (m_name == u"airplane") {
        if (alive) airplane(f, out.window);
        out.depth = true;
    } else if (m_name == u"burn") {
        const float y = w.y() + f * w.height(), was = std::abs(f - m_last) * w.height();
        if (alive) { clip(f < 0.001f ? m.picture : QRectF(m.picture.x(), y, m.picture.width(), m.picture.bottom() - y), 1, out.window); fire(y, was, ms); }
        else if (opening) clip(m.picture, 1, out.window);
    } else if (m_name == u"beam") {
        const float a = opening ? 1 - f * f * f * f : 1 - f, open = std::pow(time, 4.f);
        const QRectF r(w.x() + f / 2 * w.width(), w.y() + f / 2 * w.height(), (1 - f) * w.width(), (1 - f) * w.height());
        if (alive) { clip(f < 0.001f ? m.picture : r, opening ? std::max(a * open, 0.f) : a, out.window); beam((opening ? 1 - f / 2 : 1 - f) * w.height(), ms); }
        else if (opening) clip(m.picture, 1, out.window);
    } else if (!alive) {
        // The rest has nothing that goes on after the window
    } else if (m_name == u"magiclamp" || m_name == u"vacuum") {
        const QRectF &icon = m.icon;
        const bool up = c.y() > icon.center().y();
        const float shadow = icon.width() / w.width(), s0 = sigmoid(0), s1 = sigmoid(1);
        const float iconFar = up ? icon.top() : icon.bottom(), iconClose = up ? icon.bottom() : icon.top(), winFar = up ? m.picture.bottom() : m.picture.top();
        const float winClose = up ? std::max<float>(m.picture.top(), iconClose) : std::min<float>(m.picture.bottom(), iconClose), pre = 0.22f;
        const float all = (iconClose - winFar) + (iconClose - winClose);
        const float stretchEnd = std::max(pre + 0.1f, pre + (1 - pre) * (std::abs(all) > 1 ? (iconClose - winClose) / all : 0));
        const float shape = f < pre ? 1 - decelerate(1 - f / pre) : 1, stretch = std::min(1.f, f / stretchEnd), post = f > stretchEnd ? (f - stretchEnd) / (1 - stretchEnd) : 0;
        const bool lamp = m_name == u"magiclamp";
        grid(lamp ? 8 : 2, 60, [&](QPointF at, float &) {
            const float gx = (at.x() - m.picture.x()) / m.picture.width(), gy = (at.y() - m.picture.y()) / m.picture.height();
            const float left = icon.x() - (w.x() - m.picture.x()) * shadow, ix = left + m.picture.width() * shadow * gx, iy = icon.y() + icon.height() * gy;
            const float stretched = up ? gy * at.y() + (1 - gy) * iy : (1 - gy) * at.y() + gy * iy;
            float y = post > 0 ? mix(stretched, stretched + (iconClose - winFar), post) : mix(at.y(), stretched, stretch);
            const float fx = std::abs(iconClose - winFar) > 1 ? (iconClose - y) / (iconClose - winFar) : 0;
            const float target = (sigmoid(fx) - s0) / (s1 - s0) * (at.x() - ix) + ix;
            y = up ? std::max(y, iconFar) : std::min(y, iconFar);
            return QVector3D(mix(at.x(), target, shape), y, 0);
        }, out.window, f > 0.85f ? (1 - f) / 0.15f : 1, false);
    } else if (m_name == u"dream") {
        const float amp = std::min(w.width(), w.height()) * 0.125f;
        grid(1, 60, [&](QPointF at, float &) {
            const float gy = (at.y() - m.picture.y()) / m.picture.height();
            return zoomed({float(at.x()) + f * amp * std::sin(gy * Pi * 10 + 7 * f), float(at.y()), 0});
        }, out.window, 1 - f, false);
    } else if (m_name == u"curvedfold" || m_name == u"horizontalfolds") {
        const bool curved = m_name == u"curvedfold";
        const int halves = 6;
        const float amp = curved ? 0.4f * std::pow(m.picture.height() / m.h, 0.4f) : 0.3f * std::pow(w.height() / halves / m.h, 0.3f), s = std::sin(f * Pi / 2);
        grid(1, curved ? 40 : 60, [&](QPointF at, float &light) {
            const float rel = std::clamp<float>((at.y() - w.y()) / w.height(), 0, 1);
            // 1 at the folds that go away from the viewer, 0 at those that stay
            const float deep = curved ? 1 - std::pow(std::pow(2 * std::abs(rel - 0.5f), 1.3f), 2.f) : 1 - std::abs(std::fmod(rel * halves, 2.f) - 1);
            const float slope = curved ? (rel - 0.5f) * 2 : (std::fmod(rel * halves, 2.f) < 1 ? 1 : -1) * 0.6f;
            light = 1 - s * (0.25f * deep + 0.2f * std::max(0.f, slope));
            return zoomed(centred({float(at.x()), mix(at.y(), float(c.y()), f), -s * deep * amp * m.w}));
        }, out.window, 1 - f, true);
    } else if (m_name == u"wave") {
        const float half = m.picture.height() * 0.7f / 2, amp = 0.02f * std::pow(m.picture.height() / m.h, 0.4f) * m.w * 2.5f, at0 = m.picture.y() - half + (1 - f) * (m.picture.height() + 2 * half);
        grid(1, 50, [&](QPointF at, float &light) {
            float z = 0; const float d = at.y() - at0;
            if (std::abs(d) < half) { z = amp * (std::cos(d * Pi / half) + 1) / 2; light = 1 + 0.12f * std::sin(d * Pi / half); }
            return zoomed(centred({float(at.x()), float(at.y()), z}));
        }, out.window, toIcon ? 1 - f : 1 - unit((f - 0.5f) * 2), true);
    } else if (m_name == u"glide") {
        // Glide 2: away from the viewer and tilted
        const float e = decelerate(f), angle = -45 * e * Pi / 180, away = -0.4f * 0.8f * ZCamera * m.w * e;
        grid(1, 1, [&](QPointF at, float &) {
            const float dy = at.y() - c.y();
            return zoomed(centred({float(at.x()), float(c.y()) + dy * std::cos(angle), away + dy * std::sin(angle)}));
        }, out.window, 1 - e, false);
    } else { // zoom and sidekick
        const bool kick = m_name == u"sidekick";
        const float e = eased(f), s = mix(1, toIcon ? std::max(0.02f, float(m.icon.width() / w.width())) : kick ? 0.05f : 0.55f, e), turn = kick ? e * Pi : 0;
        const QPointF to = toIcon || kick ? i : c;
        grid(1, 1, [&](QPointF at, float &) {
            const float dx = (at.x() - c.x()) * s, dy = (at.y() - c.y()) * s;
            return QVector3D(mix(c.x(), to.x(), e) + dx * std::cos(turn) - dy * std::sin(turn), mix(c.y(), to.y(), e) + dx * std::sin(turn) + dy * std::cos(turn), 0);
        }, out.window, 1 - e, false);
    }
    m_last = f;
    if (!m_particles.all.empty()) {
        m_particles.step(ms);
        m_particles.mesh(out.light, out.dark);
        alive |= m_particles.active;
    }
    return alive;
}
}
