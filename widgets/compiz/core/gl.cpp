// SPDX-License-Identifier: GPL-2.0-or-later
#include "gl.h"
#include <algorithm>
#include <cmath>
#include <cstddef>

namespace Koro
{
static const char *s_vertex = R"(
in vec3 position;
in vec2 texcoord;
in vec4 color;
in float glass;
uniform mat4 matrix;
uniform vec2 flip;
out vec2 uv;
out vec2 straight;
out vec4 tint;
out float amount;
void main()
{
    gl_Position = matrix * vec4(position, 1.0);
    straight = texcoord;
    uv = vec2(texcoord.x, flip.x + flip.y * texcoord.y);
    tint = color;
    amount = glass;
}
)";
static const char *s_fragment = R"(
in vec2 uv;
in vec2 straight;
in vec4 tint;
in float amount;
out vec4 result;
uniform sampler2D picture;
uniform sampler2D back;
uniform int kind;          // 0 picture, 1 colour, 2 round
uniform int glassy;        // 0 none, 1 what is behind on the screen, 2 by the window's own coordinates
uniform vec2 screen;
uniform vec4 map;
uniform vec4 rect;
uniform vec2 size;
uniform float radius;
uniform float offset;
uniform vec2 halfpixel;
uniform mat4 colors;
vec4 blurred(vec2 p)
{
    vec4 sum = texture(back, p + vec2(-halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(back, p + vec2(-halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(back, p + vec2(0.0, halfpixel.y * 2.0) * offset);
    sum += texture(back, p + vec2(halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(back, p + vec2(halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(back, p + vec2(halfpixel.x, -halfpixel.y) * offset) * 2.0;
    sum += texture(back, p + vec2(0.0, -halfpixel.y * 2.0) * offset);
    sum += texture(back, p + vec2(-halfpixel.x, -halfpixel.y) * offset) * 2.0;
    return sum / 12.0;
}
void main()
{
    vec4 c = vec4(1.0);
    if (kind == 0) c = texture(picture, uv);
    if (kind == 2) { float d = 1.0 - min(1.0, length(straight * 2.0 - 1.0)); c = vec4(d * d * (3.0 - 2.0 * d)); }
    if (glassy > 0 && amount > 0.0) {
        vec2 p = straight * size - rect.xy - rect.zw * 0.5;
        vec2 q = abs(p) - rect.zw * 0.5 + radius;
        float f = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
        float inside = 1.0 - clamp(0.5 + f / max(fwidth(f), 0.0001), 0.0, 1.0);
        vec2 s = glassy == 1 ? gl_FragCoord.xy / screen : vec2(map.x + straight.x * map.z, 1.0 - (map.y + straight.y * map.w));
        vec4 b = vec4(clamp((blurred(s) * colors).rgb, 0.0, 1.0), 1.0);
        c += b * (1.0 - c.a) * inside * amount;
    }
    result = vec4(c.rgb * tint.rgb * tint.a, c.a * tint.a);
    if (result.a < 0.003 && max(result.r, max(result.g, result.b)) < 0.003) discard;
}
)";
static const char *s_flat = R"(
in vec3 position;
out vec2 uv;
void main() { gl_Position = vec4(position.xy, 0.0, 1.0); uv = position.xy * 0.5 + 0.5; }
)";
static const char *s_down = R"(
in vec2 uv; out vec4 result;
uniform sampler2D picture; uniform float offset; uniform vec2 halfpixel; uniform vec2 flip;
void main()
{
    vec2 p = vec2(uv.x, flip.x + flip.y * uv.y);
    vec4 sum = texture(picture, p) * 4.0;
    sum += texture(picture, p - halfpixel * offset);
    sum += texture(picture, p + halfpixel * offset);
    sum += texture(picture, p + vec2(halfpixel.x, -halfpixel.y) * offset);
    sum += texture(picture, p - vec2(halfpixel.x, -halfpixel.y) * offset);
    result = sum / 8.0;
}
)";
static const char *s_up = R"(
in vec2 uv; out vec4 result;
uniform sampler2D picture; uniform float offset; uniform vec2 halfpixel;
void main()
{
    vec4 sum = texture(picture, uv + vec2(-halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(picture, uv + vec2(-halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(picture, uv + vec2(0.0, halfpixel.y * 2.0) * offset);
    sum += texture(picture, uv + vec2(halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(picture, uv + vec2(halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(picture, uv + vec2(halfpixel.x, -halfpixel.y) * offset) * 2.0;
    sum += texture(picture, uv + vec2(0.0, -halfpixel.y * 2.0) * offset);
    sum += texture(picture, uv + vec2(-halfpixel.x, -halfpixel.y) * offset) * 2.0;
    result = sum / 12.0;
}
)";
static const char *s_copy = R"(
in vec2 uv; out vec4 result;
uniform sampler2D picture; uniform vec2 flip;
void main() { result = texture(picture, vec2(uv.x, flip.x + flip.y * uv.y)); }
)";
// Compiz's sky dome is a gradient; this one also has clouds, or stars, that turn with the cube
static const char *s_sky = R"(
in vec2 uv; out vec4 result;
uniform mat4 eye; uniform float time; uniform int kind;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x)
{
    vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float cloud(vec3 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; ++i) { s += a * noise(p); p = p * 2.03 + 1.7; a *= 0.5; } return s; }
void main()
{
    vec3 d = normalize((eye * vec4((uv.x - 0.5) * 1.1547, (uv.y - 0.5) * 1.1547 * 0.6, -1.0, 0.0)).xyz);
    vec3 c;
    if (kind == 2) {
        vec3 g = floor(d * 90.0); float h = hash(g + 7.0);
        float star = smoothstep(0.985, 1.0, h) * smoothstep(0.7, 0.0, length(fract(d * 90.0) - 0.5) * 1.6);
        float m = cloud(d * 2.2 + 3.0);
        c = vec3(0.012, 0.016, 0.045) + vec3(0.20, 0.10, 0.32) * pow(m, 3.0) + vec3(0.05, 0.14, 0.26) * pow(cloud(d * 3.1), 3.0) + star * vec3(1.0, 0.96, 0.9) * (0.4 + 0.6 * hash(g));
    } else {
        // The two colours of Compiz's gradient
        float t = clamp(0.5 - d.y * 1.1, 0.0, 1.0);
        c = mix(vec3(0.051, 0.45, 0.86), vec3(0.93, 0.97, 0.98), t * t);
        vec3 p = d / (0.25 + abs(d.y)); float m = smoothstep(0.42, 0.78, cloud(p * 1.6 + vec3(time * 0.02, 0.0, 0.0)));
        c = mix(c, vec3(1.0), m * 0.85 * smoothstep(-0.05, 0.25, abs(d.y) + 0.1));
    }
    result = vec4(c, 1.0);
}
)";

void quad(Mesh &m, const V &a, const V &b, const V &c, const V &d) { m.insert(m.end(), {a, d, b, b, d, c}); }

QMatrix4x4 camera()
{
    QMatrix4x4 m;
    m.perspective(60, 1, 0.1f, 100);
    m.translate(0, 0, -ZCamera);
    return m;
}
QMatrix4x4 pixelView(float w, float h)
{
    QMatrix4x4 m = camera();
    m.translate(-0.5f, 0.5f, 0);
    m.scale(1 / w, -1 / h, 1 / w);
    return m;
}
Blur blurStrength(int strength)
{
    struct Step { int count; float from, to; };
    static constexpr Step scale[] = {{2, 1, 2}, {2, 2, 3}, {5, 2, 5}, {6, 3, 8}};
    strength = std::clamp(strength, 1, 15);
    for (int i = 0; i < 4; ++i) {
        if (strength <= scale[i].count) return {i + 1, scale[i].from + (scale[i].to - scale[i].from) / scale[i].count * strength};
        strength -= scale[i].count;
    }
    return {4, 8};
}
QMatrix4x4 saturation(float s)
{
    const float r = (1 - s) * 0.2126f, g = (1 - s) * 0.7152f, b = (1 - s) * 0.0722f;
    return QMatrix4x4(r + s, r, r, 0, g, g + s, g, 0, b, b, b + s, 0, 0, 0, 0, 1);
}

Target::~Target() { clear(); }
void Target::clear()
{
    if (tex.id) glDeleteTextures(1, &tex.id);
    if (fbo) glDeleteFramebuffers(1, &fbo);
    if (msaa) glDeleteFramebuffers(1, &msaa);
    if (color) glDeleteRenderbuffers(1, &color);
    if (zbuf) glDeleteRenderbuffers(1, &zbuf);
    tex = {}; fbo = msaa = color = zbuf = 0;
}
bool Target::make(int nw, int nh, int ns, bool depth, GLenum nf)
{
    if (fbo && nw == w && nh == h && ns == samples && nf == format) return true;
    clear();
    w = nw; h = nh; samples = ns; format = nf;
    glGenTextures(1, &tex.id); tex.w = w; tex.h = h;
    glBindTexture(GL_TEXTURE_2D, tex.id);
    const bool real = nf == GL_RGBA16F;
    glTexImage2D(GL_TEXTURE_2D, 0, nf, w, h, 0, GL_RGBA, real ? GL_HALF_FLOAT : GL_UNSIGNED_BYTE, nullptr);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR); glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE); glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex.id, 0);
    if (samples > 1) {
        glGenFramebuffers(1, &msaa); glBindFramebuffer(GL_FRAMEBUFFER, msaa);
        glGenRenderbuffers(1, &color); glBindRenderbuffer(GL_RENDERBUFFER, color);
        glRenderbufferStorageMultisample(GL_RENDERBUFFER, samples, nf, w, h);
        glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, color);
    }
    if (depth) {
        glGenRenderbuffers(1, &zbuf); glBindRenderbuffer(GL_RENDERBUFFER, zbuf);
        if (samples > 1) glRenderbufferStorageMultisample(GL_RENDERBUFFER, samples, GL_DEPTH_COMPONENT24, w, h);
        else glRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH_COMPONENT24, w, h);
        glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, zbuf);
    }
    glBindRenderbuffer(GL_RENDERBUFFER, 0);
    return glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
}

Painter::Painter()
{
    enter();
    glGenVertexArrays(1, &m_vao);
    glGenBuffers(1, &m_vbo);
    m_main = program("main", s_vertex, s_fragment);
    m_ok = m_main;
    leave();
}
Painter::~Painter()
{
    for (auto &[n, t] : m_uploads) glDeleteTextures(1, &t.id);
    for (auto &[n, p] : m_programs) glDeleteProgram(p);
    glDeleteVertexArrays(1, &m_vao);
    glDeleteBuffers(1, &m_vbo);
}
GLuint Painter::program(const std::string &name, const char *vertex, const char *fragment)
{
    if (auto i = m_programs.find(name); i != m_programs.end()) return i->second;
    const std::string head = epoxy_is_desktop_gl() ? "#version 140\n" : "#version 300 es\nprecision highp float;\nprecision highp int;\n";
    const GLuint p = glCreateProgram();
    bool good = true;
    for (auto [kind, code] : {std::pair{GL_VERTEX_SHADER, vertex ? vertex : s_flat}, std::pair{GL_FRAGMENT_SHADER, fragment}}) {
        const GLuint s = glCreateShader(kind);
        const std::string all = head + code; const char *c = all.c_str();
        glShaderSource(s, 1, &c, nullptr); glCompileShader(s);
        GLint state; glGetShaderiv(s, GL_COMPILE_STATUS, &state);
        if (!state) { char log[2000] = ""; glGetShaderInfoLog(s, sizeof log, nullptr, log); qWarning("koroui: shader %s: %s", name.c_str(), log); good = false; }
        glAttachShader(p, s); glDeleteShader(s);
    }
    const char *names[] = {"position", "texcoord", "color", "glass"};
    for (int i = 0; i < 4; ++i) glBindAttribLocation(p, i, names[i]);
    glLinkProgram(p);
    GLint state; glGetProgramiv(p, GL_LINK_STATUS, &state);
    if (!good || !state) { glDeleteProgram(p); return m_programs[name] = 0; }
    return m_programs[name] = p;
}
void Painter::enter()
{
    Saved s;
    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &s.fbo); glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &s.readFbo); glGetIntegerv(GL_VIEWPORT, s.view);
    glGetIntegerv(GL_CURRENT_PROGRAM, &s.program); glGetIntegerv(GL_VERTEX_ARRAY_BINDING, &s.vao); glGetIntegerv(GL_ARRAY_BUFFER_BINDING, &s.vbo);
    glGetIntegerv(GL_ACTIVE_TEXTURE, &s.active);
    glActiveTexture(GL_TEXTURE1); glGetIntegerv(GL_TEXTURE_BINDING_2D, &s.tex1);
    glActiveTexture(GL_TEXTURE0); glGetIntegerv(GL_TEXTURE_BINDING_2D, &s.tex0);
    glGetIntegerv(GL_BLEND_SRC_RGB, &s.src); glGetIntegerv(GL_BLEND_DST_RGB, &s.dst); glGetIntegerv(GL_BLEND_SRC_ALPHA, &s.srcA); glGetIntegerv(GL_BLEND_DST_ALPHA, &s.dstA);
    glGetIntegerv(GL_CULL_FACE_MODE, &s.cull); glGetIntegerv(GL_DEPTH_FUNC, &s.depthFunc);
    s.blend = glIsEnabled(GL_BLEND); s.depth = glIsEnabled(GL_DEPTH_TEST); s.culling = glIsEnabled(GL_CULL_FACE); s.scissor = glIsEnabled(GL_SCISSOR_TEST);
    glGetBooleanv(GL_DEPTH_WRITEMASK, &s.mask); glGetFloatv(GL_COLOR_CLEAR_VALUE, s.clear);
    glDisable(GL_SCISSOR_TEST); glDisable(GL_DEPTH_TEST); glDisable(GL_CULL_FACE); glDepthMask(GL_TRUE);
    m_saved.push_back(s);
}
void Painter::leave()
{
    const Saved s = m_saved.back(); m_saved.pop_back();
    const auto on = [](GLenum what, bool yes) { yes ? glEnable(what) : glDisable(what); };
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, s.fbo); glBindFramebuffer(GL_READ_FRAMEBUFFER, s.readFbo); glViewport(s.view[0], s.view[1], s.view[2], s.view[3]);
    glUseProgram(s.program); glBindVertexArray(s.vao); glBindBuffer(GL_ARRAY_BUFFER, s.vbo);
    glActiveTexture(GL_TEXTURE1); glBindTexture(GL_TEXTURE_2D, s.tex1); glActiveTexture(GL_TEXTURE0); glBindTexture(GL_TEXTURE_2D, s.tex0); glActiveTexture(s.active);
    glBlendFuncSeparate(s.src, s.dst, s.srcA, s.dstA); glCullFace(s.cull); glDepthFunc(s.depthFunc); glDepthMask(s.mask);
    on(GL_BLEND, s.blend); on(GL_DEPTH_TEST, s.depth); on(GL_CULL_FACE, s.culling); on(GL_SCISSOR_TEST, s.scissor);
    glClearColor(s.clear[0], s.clear[1], s.clear[2], s.clear[3]);
}
void Painter::bind(Target &t)
{
    glBindFramebuffer(GL_FRAMEBUFFER, t.msaa ? t.msaa : t.fbo);
    glViewport(0, 0, t.w, t.h);
}
void Painter::begin(const std::string &name, int w, int h, bool smooth)
{
    enter();
    auto &t = m_targets[name];
    if (!t) t = std::make_unique<Target>();
    t->make(std::max(1, w), std::max(1, h), smooth ? 4 : 1, smooth);
    bind(*t);
    glClearColor(0, 0, 0, 0);
    glClear(GL_COLOR_BUFFER_BIT | (t->zbuf ? GL_DEPTH_BUFFER_BIT : 0));
    m_open.push_back(name);
}
void Painter::again(const std::string &name)
{
    enter(); bind(*m_targets[name]); m_open.push_back(name);
}
Tex Painter::end()
{
    Target &t = *m_targets[m_open.back()]; m_open.pop_back();
    if (t.msaa) {
        glBindFramebuffer(GL_READ_FRAMEBUFFER, t.msaa); glBindFramebuffer(GL_DRAW_FRAMEBUFFER, t.fbo);
        glBlitFramebuffer(0, 0, t.w, t.h, 0, 0, t.w, t.h, GL_COLOR_BUFFER_BIT, GL_NEAREST);
    }
    leave();
    return t.tex;
}
void Painter::forget(const std::string &prefix)
{
    std::erase_if(m_targets, [&](auto &t) { return t.first.starts_with(prefix); });
    std::erase_if(m_uploads, [&](auto &t) { if (!t.first.starts_with(prefix)) return false; glDeleteTextures(1, &t.second.id); return true; });
}
void Painter::rest() { m_targets.clear(); }
void Painter::warm(bool withSky)
{
    if (!m_ok) return;
    enter();
    const Tex a = [&] { begin("warm/a", 32, 32, false); return end(); }();
    const Tex b = blur("warm/blur", a, {2, 1}), half = blur("warm/half", a, {1, 1}, true);
    for (const bool smooth : {false, true}) {
        begin(smooth ? "warm/smooth" : "warm/plain", 32, 32, smooth);
        if (withSky) for (int kind : {1, 2}) sky(QMatrix4x4(), 0, kind, 32, 32);
        copy(a, 32, 32);
        const QMatrix4x4 view = pixelView(32, 32);
        Mesh m; quad(m, {0, 0, 0, 0, 0}, {32, 0, 0, 1, 0}, {32, 32, 0, 1, 1}, {0, 32, 0, 0, 1});
        Glass glass; glass.rect = QRectF(0, 0, 32, 32); glass.map = QRectF(0, 0, 1, 1); glass.back = b ? b : half;
        for (const bool deep : {false, true}) {
            Look look; look.depth = deep; draw(view, m, look);
            look.tex = a; draw(view, m, look);
            for (const bool screen : {false, true}) { glass.screen = screen; look.glass = &glass; draw(view, m, look); }
            look.glass = nullptr; look.tex = {}; look.round = true; draw(view, m, look); look.add = true; draw(view, m, look);
        }
        end();
    }
    leave();
    forget("warm/");
}
void Painter::draw(const QMatrix4x4 &m, const Mesh &mesh, const Look &look)
{
    if (mesh.empty() || !m_main) return;
    glUseProgram(m_main);
    set(m_main, "matrix", m);
    set(m_main, "kind", look.round ? 2 : look.tex ? 0 : 1);
    set(m_main, "picture", 0); set(m_main, "back", 1);
    set(m_main, "flip", look.tex.flip ? 1.f : 0.f, look.tex.flip ? -1.f : 1.f);
    const Glass *g = look.glass && look.glass->back ? look.glass : nullptr;
    set(m_main, "glassy", g ? (g->screen ? 1 : 2) : 0);
    if (g) {
        glActiveTexture(GL_TEXTURE1); glBindTexture(GL_TEXTURE_2D, g->back.id);
        GLint view[4]; glGetIntegerv(GL_VIEWPORT, view);
        set(m_main, "screen", float(view[2]), float(view[3]));
        set(m_main, "map", g->map.x(), g->map.y(), g->map.width(), g->map.height());
        set(m_main, "rect", g->rect.x(), g->rect.y(), g->rect.width(), g->rect.height());
        set(m_main, "size", float(look.tex.w), float(look.tex.h));
        set(m_main, "radius", g->radius); set(m_main, "offset", g->offset);
        set(m_main, "halfpixel", 0.5f / g->back.w, 0.5f / g->back.h);
        set(m_main, "colors", g->color);
    }
    glActiveTexture(GL_TEXTURE0);
    if (look.tex) glBindTexture(GL_TEXTURE_2D, look.tex.id);
    glBindVertexArray(m_vao); glBindBuffer(GL_ARRAY_BUFFER, m_vbo);
    glBufferData(GL_ARRAY_BUFFER, mesh.size() * sizeof(V), mesh.data(), GL_STREAM_DRAW);
    const int parts[][2] = {{3, offsetof(V, x)}, {2, offsetof(V, u)}, {4, offsetof(V, r)}, {1, offsetof(V, glass)}};
    for (int i = 0; i < 4; ++i) { glEnableVertexAttribArray(i); glVertexAttribPointer(i, parts[i][0], GL_FLOAT, GL_FALSE, sizeof(V), reinterpret_cast<void *>(size_t(parts[i][1]))); }
    glEnable(GL_BLEND);
    // Light adds to what is there and does not cover it
    if (look.add) glBlendFuncSeparate(GL_ONE, GL_ONE, GL_ZERO, GL_ONE); else glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    look.depth ? glEnable(GL_DEPTH_TEST) : glDisable(GL_DEPTH_TEST);
    glDepthFunc(GL_LEQUAL); glDepthMask(look.add ? GL_FALSE : GL_TRUE);
    if (look.side) { glEnable(GL_CULL_FACE); glFrontFace(GL_CCW); glCullFace(look.side > 0 ? GL_BACK : GL_FRONT); } else glDisable(GL_CULL_FACE);
    glDrawArrays(GL_TRIANGLES, 0, mesh.size());
    glDisable(GL_CULL_FACE); glDepthMask(GL_TRUE);
}
void Painter::fill(GLuint p, int w, int h)
{
    glUseProgram(p);
    glViewport(0, 0, w, h);
    const float all[] = {-1, -1, 0, 3, -1, 0, -1, 3, 0};
    glBindVertexArray(m_vao); glBindBuffer(GL_ARRAY_BUFFER, m_vbo);
    glBufferData(GL_ARRAY_BUFFER, sizeof all, all, GL_STREAM_DRAW);
    for (int i = 1; i < 4; ++i) glDisableVertexAttribArray(i);
    glEnableVertexAttribArray(0); glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, 0, nullptr);
    glDrawArrays(GL_TRIANGLES, 0, 3);
}
void Painter::copy(Tex from, int w, int h)
{
    const GLuint p = program("copy", nullptr, s_copy);
    glUseProgram(p); set(p, "picture", 0); set(p, "flip", from.flip ? 0.f : 1.f, from.flip ? 1.f : -1.f);
    glActiveTexture(GL_TEXTURE0); glBindTexture(GL_TEXTURE_2D, from.id);
    fill(p, w, h);
}
void Painter::sky(const QMatrix4x4 &eye, float time, int kind, float w, float h)
{
    const GLuint p = program("sky", nullptr, s_sky);
    glUseProgram(p); set(p, "eye", eye); set(p, "time", time); set(p, "kind", kind);
    glDisable(GL_BLEND); fill(p, w, h);
}
Tex Painter::blur(const std::string &name, Tex from, Blur how, bool half, const QRectF &part)
{
    enter();
    glDisable(GL_BLEND);
    const bool some = part.width() < 0.9 || part.height() < 0.9;
    if (some) glEnable(GL_SCISSOR_TEST);
    const auto level = [&](int i) -> Target & {
        auto &t = m_targets[name + "/" + std::to_string(i)];
        if (!t) t = std::make_unique<Target>();
        const int by = 1 << (half ? i - 1 : i);
        t->make(std::max(1, from.w / by), std::max(1, from.h / by), 1, false);
        return *t;
    };
    const auto pass = [&](GLuint p, Tex a, Target &b, float offset) {
        bind(b);
        glActiveTexture(GL_TEXTURE0); glBindTexture(GL_TEXTURE_2D, a.id);
        glUseProgram(p); set(p, "picture", 0); set(p, "offset", offset); set(p, "halfpixel", 0.5f / a.w, 0.5f / a.h); set(p, "flip", a.flip ? 0.f : 1.f, a.flip ? 1.f : -1.f);
        if (some) {
            // The blur reaches a little further than what is seen
            const float over = 24 * how.offset + 8;
            const int x = part.x() * b.w - over, y = (1 - part.bottom()) * b.h - over;
            glScissor(x, y, std::ceil(part.width() * b.w + 2 * over + 1), std::ceil(part.height() * b.h + 2 * over + 1));
        }
        fill(p, b.w, b.h);
    };
    const GLuint down = program("down", nullptr, s_down), up = program("up", nullptr, s_up);
    for (int i = 1; i <= how.steps; ++i) { Target &t = level(i); pass(down, i == 1 ? from : level(i - 1).tex, t, half && i == 1 ? 0 : how.offset); }
    for (int i = how.steps; i > 1; --i) { Target &t = level(i - 1); pass(up, level(i).tex, t, how.offset); }
    leave();
    return level(1).tex;
}
Tex Painter::upload(const std::string &name, const QImage &image, bool mipmap)
{
    const QImage i = image.convertToFormat(QImage::Format_RGBA8888_Premultiplied);
    Tex &t = m_uploads[name];
    GLint old; glGetIntegerv(GL_TEXTURE_BINDING_2D, &old);
    if (!t.id) glGenTextures(1, &t.id);
    glBindTexture(GL_TEXTURE_2D, t.id);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, i.width(), i.height(), 0, GL_RGBA, GL_UNSIGNED_BYTE, i.constBits());
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, mipmap ? GL_LINEAR_MIPMAP_LINEAR : GL_LINEAR); glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE); glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    if (mipmap) glGenerateMipmap(GL_TEXTURE_2D);
    glBindTexture(GL_TEXTURE_2D, old);
    t.w = i.width(); t.h = i.height(); t.flip = false;
    return t;
}
}
