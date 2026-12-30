// The drawing shared by the effects in KWin and by their previews in the settings: coloured, textured triangles, blurred glass
// behind them, and pictures to draw into. Plain OpenGL, nothing of KWin.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <epoxy/gl.h>
#include <QImage>
#include <QMatrix4x4>
#include <QRectF>
#include <map>
#include <memory>
#include <string>
#include <vector>

namespace Koro
{
constexpr float ZCamera = 0.866025404f; // Compiz: where the camera is for a view of 60 degrees

struct Tex {
    GLuint id = 0;
    int w = 0, h = 0;
    bool flip = true; // the first row in memory is the lowest one, as in everything OpenGL drew
    explicit operator bool() const { return id; }
};
// The colour is multiplied with the picture; a also with r, g and b. glass: how much of the blurred glass is there
struct V {
    float x, y, z, u, v;
    float r = 1, g = 1, b = 1, a = 1, glass = 1;
};
using Mesh = std::vector<V>;
void quad(Mesh &m, const V &a, const V &b, const V &c, const V &d); // clockwise from the top left

struct Glass {
    Tex back;                  // blurred, half as large as what it shows
    bool screen = true;        // the glass shows what is behind it on the screen; otherwise "map" places it by the window's own coordinates
    QRectF map{0, 0, 1, 1};
    QRectF rect{0, 0, 1, 1};   // where there is glass, in pixels of the window's picture
    float radius = 0;
    float offset = 1;
    QMatrix4x4 color;
};
struct Look {
    Tex tex;
    const Glass *glass = nullptr;
    bool add = false;          // light: fire, beams
    bool depth = false;
    int side = 0;              // 1 only what faces the viewer, -1 only what faces away
    bool round = false;        // a soft dot instead of a picture
};
struct Target {
    ~Target();
    void clear();
    bool make(int w, int h, int samples, bool depth, GLenum format = GL_RGBA8);
    Tex tex;
    int w = 0, h = 0, samples = 0;
    GLuint fbo = 0, msaa = 0, color = 0, zbuf = 0;
    GLenum format = 0;
};
// KWin's strength of 1 to 15 in its own numbers
struct Blur { int steps; float offset; };
Blur blurStrength(int strength);
QMatrix4x4 saturation(float s);

class Painter
{
public:
    Painter();
    ~Painter();
    bool ok() const { return m_ok; }
    // Everything between the two leaves OpenGL as it was
    void enter();
    void leave();
    // Draws into a picture with this name until end(), which gives the picture back
    void begin(const std::string &name, int w, int h, bool smooth = true);
    void again(const std::string &name); // go on with it
    Tex end();
    Target &target(const std::string &name) { return *m_targets[name]; }
    bool has(const std::string &name) const { return m_targets.contains(name); }
    void forget(const std::string &prefix);
    void rest();            // the large pictures go, what was uploaded stays
    // Every shader is made and used once, so that the first picture of an effect does not have to wait for it
    void warm(bool sky = false);

    void draw(const QMatrix4x4 &m, const Mesh &mesh, const Look &look);
    void sky(const QMatrix4x4 &eye, float time, int kind, float w, float h);
    // Half as large, then blurred like KWin does. If it is already half as large, only blurred
    // part: only this much of it is needed, 0 to 1 from the top left
    Tex blur(const std::string &name, Tex from, Blur how, bool half = false, const QRectF &part = QRectF(0, 0, 1, 1));
    Tex upload(const std::string &name, const QImage &image, bool mipmap = true);
    Tex uploaded(const std::string &name) const { auto i = m_uploads.find(name); return i == m_uploads.end() ? Tex{} : i->second; }
    GLuint program(const std::string &name, const char *vertex, const char *fragment);
    void fill(GLuint program, int w, int h); // the whole picture, for shaders of one's own
    void copy(Tex from, int w, int h);
    static void set(GLuint p, const char *n, float a) { glUniform1f(glGetUniformLocation(p, n), a); }
    static void set(GLuint p, const char *n, int a) { glUniform1i(glGetUniformLocation(p, n), a); }
    static void set(GLuint p, const char *n, float a, float b) { glUniform2f(glGetUniformLocation(p, n), a, b); }
    static void set(GLuint p, const char *n, float a, float b, float c, float d) { glUniform4f(glGetUniformLocation(p, n), a, b, c, d); }
    static void set(GLuint p, const char *n, const QMatrix4x4 &m) { glUniformMatrix4fv(glGetUniformLocation(p, n), 1, GL_FALSE, m.constData()); }

private:
    struct Saved { GLint fbo, readFbo, view[4], program, vao, vbo, active, tex0, tex1, src, dst, srcA, dstA, cull, depthFunc; GLboolean blend, depth, culling, scissor, mask; float clear[4]; };
    void bind(Target &t);
    std::vector<Saved> m_saved;
    std::vector<std::string> m_open;
    std::map<std::string, std::unique_ptr<Target>> m_targets;
    std::map<std::string, Tex> m_uploads;
    std::map<std::string, GLuint> m_programs;
    GLuint m_vao = 0, m_vbo = 0, m_main = 0;
    bool m_ok = false;
};
// Pixels from the top left corner, with depth: the camera of Compiz. z is in pixels too, larger is nearer
QMatrix4x4 pixelView(float w, float h);
// Compiz's camera on its own: the screen is 1 wide and 1 high
QMatrix4x4 camera();
}
