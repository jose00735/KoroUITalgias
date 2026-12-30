// SPDX-License-Identifier: GPL-2.0-or-later
#include "elements.h"
#include <QPainter>
#include <cmath>

namespace Koro
{
static float between(std::mt19937 &r, float a, float b) { return std::uniform_real_distribution<float>(a, b)(r); }

// The numbers of Compiz: the pull of the neighbours 0.1964, what is left of a wave after a step 0.985
static const char *s_wave = R"(
in vec2 uv; out vec4 result;
uniform sampler2D picture; uniform vec2 dot;
void main()
{
    vec4 c = texture(picture, uv);
    float l = texture(picture, uv - vec2(dot.x, 0.0)).r, r = texture(picture, uv + vec2(dot.x, 0.0)).r, d = texture(picture, uv - vec2(0.0, dot.y)).r, u = texture(picture, uv + vec2(0.0, dot.y)).r;
    float next = (2.0 * c.r - c.g + (l + r + u + d - 4.0 * c.r) * 0.1964) * 0.985;
    result = vec4(next, c.r, 0.0, 1.0);
}
)";
static const char *s_drop = R"(
in vec2 uv; out vec4 result;
uniform vec4 where; uniform float strength; uniform float aspect; uniform float radius;
void main()
{
    vec2 p = vec2(uv.x * aspect, 1.0 - uv.y), a = vec2(where.x * aspect, where.y), b = vec2(where.z * aspect, where.w), ab = b - a;
    float t = dot(ab, ab) > 0.0 ? clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0) : 0.0, d = length(p - a - ab * t) / radius;
    if (d >= 1.0) discard;
    float h = strength * 0.5 * (1.0 + cos(d * 3.14159));
    result = vec4(h, h, 0.0, 0.0);
}
)";
static const char *s_bend = R"(
in vec2 uv; out vec4 result;
uniform sampler2D picture; uniform sampler2D wave; uniform vec2 flip; uniform vec2 dot; uniform float strength; uniform vec4 part;
void main()
{
    vec2 at0 = part.xy + uv * part.zw;
    vec2 n = vec2(texture(wave, at0 + vec2(dot.x, 0.0)).r - texture(wave, at0 - vec2(dot.x, 0.0)).r, texture(wave, at0 + vec2(0.0, dot.y)).r - texture(wave, at0 - vec2(0.0, dot.y)).r);
    vec2 at = clamp(uv - n * strength * vec2(0.055, 0.08), 0.001, 0.999);
    vec4 c = texture(picture, vec2(at.x, flip.x + flip.y * at.y));
    vec3 normal = normalize(vec3(n * 1.5, 0.75)), light = normalize(vec3(-0.5, 0.6, 0.65));
    float shine = pow(max(dot3(normal, light), 0.0), 18.0) - pow(light.z, 18.0);
    result = vec4(c.rgb + vec3(0.8, 0.9, 1.0) * shine * 0.9 * c.a, c.a);
}
)";
static GLuint bend(Painter &p)
{
    static const std::string code = [] { std::string s = s_bend; s.replace(s.find("void main"), 0, "float dot3(vec3 a, vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }\n"); return s; }();
    return p.program("bend", nullptr, code.c_str());
}
void Water::warm(Painter &p) { p.program("wave", nullptr, s_wave); p.program("drop", nullptr, s_drop); bend(p); }
void Water::drop(float x, float y, float strength) { m_drops.push_back({x, y, x, y, strength}); m_quiet = 0; }
void Water::line(QPointF a, QPointF b) { m_drops.push_back({float(a.x()), float(a.y()), float(b.x()), float(b.y()), 0.10f}); m_quiet = 0; }
bool Water::step(Painter &p, float w, float h, float ms)
{
    if (calm() && m_drops.empty()) return false;
    m_quiet += ms;
    p.enter();
    const int gh = 320, gw = std::max(16, int(gh * w / h));
    static const char *names[] = {"water/a", "water/b"};
    const GLuint wave = p.program("wave", nullptr, s_wave), put = p.program("drop", nullptr, s_drop);
    const auto open = [&](int i, bool clear) {
        Target *t = nullptr;
        p.begin(names[i], gw, gh, false); // makes it; then with numbers that may be below zero
        p.end();
        t = &p.target(names[i]);
        if (t->format != GL_RGBA16F) t->make(gw, gh, 1, false, GL_RGBA16F), clear = true;
        glBindFramebuffer(GL_FRAMEBUFFER, t->fbo); glViewport(0, 0, gw, gh);
        if (clear) { glClearColor(0, 0, 0, 0); glClear(GL_COLOR_BUFFER_BIT); }
    };
    if (m_fresh) { open(0, true); open(1, true); m_fresh = false; }
    if (!m_drops.empty()) {
        Target &t = p.target(names[m_at]);
        glBindFramebuffer(GL_FRAMEBUFFER, t.fbo); glViewport(0, 0, gw, gh);
        glEnable(GL_BLEND); glBlendFunc(GL_ONE, GL_ONE);
        for (const Drop &d : m_drops) {
            glUseProgram(put); Painter::set(put, "where", d.x, d.y, d.x2, d.y2); Painter::set(put, "strength", d.strength); Painter::set(put, "aspect", w / h); Painter::set(put, "radius", 0.02f);
            p.fill(put, gw, gh);
        }
        m_drops.clear();
    }
    glDisable(GL_BLEND);
    m_left = std::min(m_left + ms, 80.f);
    for (; m_left >= 8; m_left -= 8) {
        Target &from = p.target(names[m_at]), &to = p.target(names[1 - m_at]);
        glBindFramebuffer(GL_FRAMEBUFFER, to.fbo);
        glActiveTexture(GL_TEXTURE0); glBindTexture(GL_TEXTURE_2D, from.tex.id);
        glUseProgram(wave); Painter::set(wave, "picture", 0); Painter::set(wave, "dot", 1.f / gw, 1.f / gh);
        p.fill(wave, gw, gh);
        m_at = 1 - m_at;
    }
    p.leave();
    return true;
}
void Water::draw(Painter &p, Tex scene, float w, float h, float strength, const QRectF &part)
{
    if (m_fresh) { p.copy(scene, w, h); return; }
    const GLuint b = bend(p);
    const Tex wave = p.target(m_at ? "water/b" : "water/a").tex;
    glUseProgram(b); Painter::set(b, "picture", 0); Painter::set(b, "wave", 1); Painter::set(b, "flip", scene.flip ? 0.f : 1.f, scene.flip ? 1.f : -1.f);
    Painter::set(b, "dot", 1.f / wave.w, 1.f / wave.h); Painter::set(b, "strength", strength);
    Painter::set(b, "part", float(part.x()), float(1 - part.y() - part.height()), float(part.width()), float(part.height()));
    glActiveTexture(GL_TEXTURE1); glBindTexture(GL_TEXTURE_2D, wave.id); glActiveTexture(GL_TEXTURE0); glBindTexture(GL_TEXTURE_2D, scene.id);
    glDisable(GL_BLEND); p.fill(b, w, h);
}

void Snow::step(float w, float h, float ms, int count, float size, float speed)
{
    // In a room of Compiz's size: 400 points around the screen, 1000 deep
    const float dot = std::max(0.25f, h / 1080), box = 400 * dot;
    const auto fresh = [&](Flake &f, bool anywhere) {
        f.x = between(m_random, -box, w + box); f.y = anywhere ? between(m_random, -300 * dot, h) : between(m_random, -300 * dot, 0);
        f.z = between(m_random, -2, 0.1f); f.xs = between(m_random, -1, 1) / 5; f.ys = between(m_random, 1, 3); f.zs = between(m_random, -1, 1) / 500;
        f.ra = between(m_random, 0, 360); f.rs = between(m_random, -1, 1);
    };
    const size_t before = m_flakes.size();
    m_flakes.resize(count);
    for (size_t i = before; i < m_flakes.size(); ++i) fresh(m_flakes[i], true);
    m_size = size * dot;
    const float by = ms / 16 * speed * dot;
    for (Flake &f : m_flakes) {
        f.x += (f.xs + std::sin(f.ra / 57) * 0.25f) * by; f.y += f.ys * by; f.z += f.zs * by / dot; f.ra += ms / 10 * (0.5f + f.rs);
        if (f.y > h + box || f.x < -box || f.x > w + box || f.z < -2 || f.z > 0.3f) fresh(f, false);
    }
}
void Snow::draw(Painter &p, float w, float h)
{
    if (!p.uploaded("snowflake")) {
        QImage i(64, 64, QImage::Format_ARGB32_Premultiplied); i.fill(Qt::transparent);
        QPainter q(&i); q.setRenderHint(QPainter::Antialiasing); q.translate(32, 32);
        QRadialGradient soft(0, 0, 30); soft.setColorAt(0, QColor(255, 255, 255, 130)); soft.setColorAt(1, QColor(255, 255, 255, 0)); q.setBrush(soft); q.setPen(Qt::NoPen); q.drawEllipse(QPointF(), 30, 30);
        q.setPen(QPen(Qt::white, 3.4, Qt::SolidLine, Qt::RoundCap));
        for (int k = 0; k < 6; ++k) { q.drawLine(0, 0, 0, -27); q.drawLine(0, -14, -8, -22); q.drawLine(0, -14, 8, -22); q.rotate(60); }
        q.end(); p.upload("snowflake", i);
    }
    Mesh m;
    for (const Flake &f : m_flakes) {
        const float s = m_size, c = std::cos(f.ra / 57.3f) * s, d = std::sin(f.ra / 57.3f) * s, a = std::min(1.f, 1.1f + f.z * 0.25f);
        const auto at = [&](float x, float y, float u, float v) { V q{f.x + x, f.y + y, f.z * w, u, v}; q.a = a; return q; };
        quad(m, at(-c + d, -d - c, 0, 0), at(c + d, d - c, 1, 0), at(c - d, d + c, 1, 1), at(-c - d, -d + c, 0, 1));
    }
    Look look; look.tex = p.uploaded("snowflake");
    p.draw(pixelView(w, h), m, look);
}
void Rain::step(float w, float h, float ms, float amount, Water *water)
{
    const size_t count = 260 * amount;
    const auto fresh = [&](Drop &d, bool anywhere) { d.x = between(m_random, -0.1f, 1.15f) * w; d.z = between(m_random, 0.3f, 1); d.end = between(m_random, 0.35f, 1.1f) * h; d.y = anywhere ? between(m_random, -0.3f, 1) * d.end : -between(m_random, 0, 0.4f) * h; };
    const size_t before = m_drops.size();
    m_drops.resize(count);
    for (size_t i = before; i < count; ++i) fresh(m_drops[i], true);
    for (Drop &d : m_drops) {
        d.y += ms * h * 0.0016f * d.z; d.x -= ms * h * 0.00016f * d.z;
        if (d.y < d.end) continue;
        // Compiz lets a drop fall every quarter of a second; not every one that is seen makes waves
        if (water && between(m_random, 0, 1) < 0.10f && d.end < h && d.x > 0 && d.x < w) water->drop(d.x / w, d.end / h, 0.5f * d.z);
        fresh(d, false);
    }
}
void Rain::draw(Painter &p, float w, float h)
{
    Mesh m;
    for (const Drop &d : m_drops) {
        const float l = h * 0.045f * d.z, t = std::max(0.6f, h / 1080 * d.z), a = 0.34f * d.z;
        const auto at = [&](float x, float y, float a) { return V{x, y, 0, 0, 0, 0.8f, 0.88f, 1, a}; };
        quad(m, at(d.x + l * 0.1f, d.y - l, 0), at(d.x + l * 0.1f + t, d.y - l, 0), at(d.x + t, d.y, a), at(d.x, d.y, a));
    }
    p.draw(pixelView(w, h), m, {});
}
void Fire::line(QPointF a, QPointF b)
{
    // Compiz puts a point every 5 pixels
    const float far = std::hypot(b.x() - a.x(), b.y() - a.y()); const int n = std::max(1, int(far / 5));
    for (int i = 1; i <= n && m_points.size() < 20000; ++i) m_points.push_back(a + (b - a) * i / n);
}
bool Fire::step(float h, float ms, float size, bool mystical)
{
    const float dot = std::max(0.3f, h / 1080), life = 0.7f;
    if (m_fire.all.empty()) m_fire.all.resize(3000);
    m_fire.slowdown = 0.5f; m_fire.darken = 0.5f;
    if (!m_points.empty()) {
        float fresh = std::min({m_fire.all.size() * (ms / 50) * (1.05f - life), m_points.size() * 5.f, 400.f});
        for (Particle &p : m_fire.all) {
            if (fresh <= 0) break;
            if (p.life > 0) continue;
            p = {}; const auto rnd = [&] { return between(m_random, 0, 1); };
            const QPointF &at = m_points[std::min(m_points.size() - 1, size_t(rnd() * m_points.size()))];
            p.life = 1; p.fade = rnd() * (1 - life) + 0.2f * (1.01f - life); p.w = size * dot; p.h = p.w * 1.5f; p.wMod = p.hMod = 1.5f * rnd();
            p.x = p.xo = at.x(); p.y = at.y(); p.xi = (rnd() * 20 - 10) * dot; p.yi = (rnd() * 20 - 15) * dot; p.xg = -1; p.yg = -3 * dot; p.a = 1;
            const float c = rnd() / 1.7f;
            if (mystical) { p.r = rnd(); p.g = rnd(); p.b = rnd(); } else { p.r = 1 - c; p.g = 0.2f * (1 - c); p.b = 0.02f * (1 - c); }
            --fresh;
        }
    }
    m_fire.step(ms);
    m_dark = std::clamp(m_dark + (m_points.empty() ? -ms : ms) / 400, 0.f, 1.f);
    return burning() || m_dark > 0;
}
void Fire::draw(Painter &p, float w, float h)
{
    const QMatrix4x4 view = pixelView(w, h);
    if (background > 0 && m_dark > 0) { Mesh m; const float a = background / 100.f * m_dark; quad(m, {0, 0, 0, 0, 0, 0, 0, 0, a}, {w, 0, 0, 0, 0, 0, 0, 0, a}, {w, h, 0, 0, 0, 0, 0, 0, a}, {0, h, 0, 0, 0, 0, 0, 0, a}); p.draw(view, m, {}); }
    Mesh light, dark; m_fire.mesh(light, dark);
    Look look; look.round = true; p.draw(view, dark, look);
    look.add = true; p.draw(view, light, look);
}
}
