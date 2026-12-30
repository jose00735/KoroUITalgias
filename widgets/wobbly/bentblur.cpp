// SPDX-FileCopyrightText: 2010 Fredrik Höglund, 2011 Philipp Knechtges, 2018 Alex Nemeth (KWin's blur)
// SPDX-License-Identifier: GPL-2.0-or-later
#include "bentblur.h"

#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "effect/effect.h"
#include "effect/effecthandler.h"
#include "effect/effectwindow.h"
#include "main.h"
#include "scene/borderradius.h"
#include "wayland/surface.h"
#include "window.h"
#include "x11window.h"

#include <KConfigGroup>
#include <KDecoration3/Decoration>
#include <KSharedConfig>

#include <cmath>
#include <xcb/xcb.h>

namespace KWin
{

static const QByteArray s_vertex = R"(#version 140
uniform mat4 modelViewProjectionMatrix;
in vec2 position;
in vec2 texcoord;
out vec2 uv;
void main(void)
{
    gl_Position = modelViewProjectionMatrix * vec4(position, 0.0, 1.0);
    uv = texcoord;
}
)";
static const QByteArray s_down = R"(#version 140
uniform sampler2D texUnit;
uniform float offset;
uniform vec2 halfpixel;
in vec2 uv;
out vec4 fragColor;
void main(void)
{
    vec4 sum = texture(texUnit, uv) * 4.0;
    sum += texture(texUnit, uv - halfpixel.xy * offset);
    sum += texture(texUnit, uv + halfpixel.xy * offset);
    sum += texture(texUnit, uv + vec2(halfpixel.x, -halfpixel.y) * offset);
    sum += texture(texUnit, uv - vec2(halfpixel.x, -halfpixel.y) * offset);
    fragColor = sum / 8.0;
}
)";
static const QByteArray s_sample = R"(
vec4 blurred(vec2 uv)
{
    vec4 sum = texture(texUnit, uv + vec2(-halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(texUnit, uv + vec2(-halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, uv + vec2(0.0, halfpixel.y * 2.0) * offset);
    sum += texture(texUnit, uv + vec2(halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, uv + vec2(halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(texUnit, uv + vec2(halfpixel.x, -halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, uv + vec2(0.0, -halfpixel.y * 2.0) * offset);
    sum += texture(texUnit, uv + vec2(-halfpixel.x, -halfpixel.y) * offset) * 2.0;
    return sum / 12.0;
}
)";
static const QByteArray s_up = R"(#version 140
uniform sampler2D texUnit;
uniform float offset;
uniform vec2 halfpixel;
in vec2 uv;
out vec4 fragColor;
)" + s_sample + R"(
void main(void)
{
    fragColor = blurred(uv);
}
)";
// position: where the point is on the screen. texcoord: where it is in the straight window, which is what the round corners belong to
static const QByteArray s_bentVertex = R"(#version 140
uniform mat4 modelViewProjectionMatrix;
uniform vec4 background;
in vec2 position;
in vec2 texcoord;
out vec2 uv;
out vec2 inWindow;
void main(void)
{
    gl_Position = modelViewProjectionMatrix * vec4(position, 0.0, 1.0);
    uv = vec2((position.x - background.x) / background.z, 1.0 - (position.y - background.y) / background.w);
    inWindow = texcoord;
}
)";
static const QByteArray s_bent = R"(#version 140
uniform sampler2D texUnit;
uniform mat4 colorMatrix;
uniform float offset;
uniform vec2 halfpixel;
uniform vec2 halfSize;
uniform vec4 cornerRadius;
uniform float opacity;
uniform float noise;
in vec2 uv;
in vec2 inWindow;
out vec4 fragColor;
)" + s_sample + R"(
void main(void)
{
    // cornerRadius: top left, top right, bottom right, bottom left
    vec2 p = inWindow - halfSize;
    float r = p.x < 0.0 ? (p.y < 0.0 ? cornerRadius.x : cornerRadius.w) : (p.y < 0.0 ? cornerRadius.y : cornerRadius.z);
    vec2 q = abs(p) - halfSize + r;
    float f = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    float inside = 1.0 - clamp(0.5 + f / max(fwidth(f), 0.0001), 0.0, 1.0);

    vec4 color = blurred(uv) * colorMatrix * opacity;
    // Against bands in the smooth colors, the same amount as KWin's
    color.rgb += floor(fract(sin(dot(floor(gl_FragCoord.xy), vec2(12.9898, 78.233))) * 43758.5453) * noise) / 255.0 * opacity;
    fragColor = color * inside;
}
)";

static QMatrix4x4 saturationMatrix(qreal s)
{
    const float r = (1 - s) * 0.2126, g = (1 - s) * 0.7152, b = (1 - s) * 0.0722, v = s;
    return QMatrix4x4(r + v, r, r, 0, g, g + v, g, 0, b, b, b + v, 0, 0, 0, 0, 1);
}

BentBlur::BentBlur(Effect *effect)
{
    if (effects->xcbConnection()) {
        m_atom = effects->announceSupportProperty(QByteArrayLiteral("_KDE_NET_WM_BLUR_BEHIND_REGION"), effect);
    }
    QObject::connect(effects, &EffectsHandler::xcbConnectionChanged, effect, [this, effect]() {
        m_atom = effects->xcbConnection() ? effects->announceSupportProperty(QByteArrayLiteral("_KDE_NET_WM_BLUR_BEHIND_REGION"), effect) : 0;
    });
}

void BentBlur::readSettings()
{
    m_on = effects->isEffectLoaded(QStringLiteral("blur"));
    const auto config = effects->config();
    config->reparseConfiguration();
    const KConfigGroup group = config->group(QStringLiteral("Effect-blur"));
    // KWin's scale of 1 to 15: how often the picture is halved, and how far apart the samples are
    struct Step { int count; float from, to; };
    static constexpr Step scale[] = {{2, 1, 2}, {2, 2, 3}, {5, 2, 5}, {6, 3, 8}};
    int strength = std::clamp(group.readEntry("BlurStrength", 15), 1, 15);
    for (int i = 0; i < 4; ++i) {
        if (strength <= scale[i].count) {
            m_steps = i + 1;
            m_offset = scale[i].from + (scale[i].to - scale[i].from) / scale[i].count * strength;
            break;
        }
        strength -= scale[i].count;
    }
    m_noise = std::max(0, group.readEntry("NoiseStrength", 5));
    m_color = saturationMatrix(group.readEntry("Saturation", 150) / 100.0);
}

bool BentBlur::loadShaders()
{
    if (!m_tried) {
        m_tried = true;
        m_down = ShaderManager::instance()->generateCustomShader(ShaderTrait::MapTexture, s_vertex, s_down);
        m_up = ShaderManager::instance()->generateCustomShader(ShaderTrait::MapTexture, s_vertex, s_up);
        m_bent = ShaderManager::instance()->generateCustomShader(ShaderTrait::MapTexture, s_bentVertex, s_bent);
        if (!m_down || !m_up || !m_bent) {
            qWarning("koroui_wobbly: the shaders of the blur do not work here, so wobbling windows have none");
        }
    }
    return m_down && m_up && m_bent;
}

void BentBlur::add(EffectWindow *w)
{
    readSettings();
    Glass &glass = m_windows[w];
    glass.x11 = x11Region(w);
}

void BentBlur::remove(const EffectWindow *w)
{
    if (auto it = m_windows.find(w); it != m_windows.end()) {
        effects->makeOpenGLContextCurrent();
        m_windows.erase(it);
    }
}

void BentBlur::propertyChanged(EffectWindow *w, long atom)
{
    if (auto it = m_windows.find(w); it != m_windows.end() && m_atom && atom == m_atom) {
        it->second.x11 = x11Region(w);
    }
}

std::optional<RegionF> BentBlur::x11Region(EffectWindow *w) const
{
    const auto window = qobject_cast<X11Window *>(w->window());
    xcb_connection_t *c = effects->xcbConnection();
    if (!window || !c || !m_atom) {
        return std::nullopt;
    }
    std::optional<RegionF> found;
    if (auto reply = xcb_get_property_reply(c, xcb_get_property(c, false, window->window(), m_atom, XCB_ATOM_CARDINAL, 0, 32768), nullptr)) {
        const auto v = static_cast<const uint32_t *>(xcb_get_property_value(reply));
        const int count = reply->format == 32 ? xcb_get_property_value_length(reply) / 4 : 0;
        if (reply->type == XCB_ATOM_CARDINAL && (count < 2 || count % 4 == 0)) {
            RegionF region;
            const qreal scale = kwinApp()->xwaylandScale();
            for (int i = 0; i + 3 < count; i += 4) {
                region += RectF(v[i] / scale, v[i + 1] / scale, v[i + 2] / scale, v[i + 3] / scale);
            }
            found = region;
        }
        free(reply);
    }
    return found;
}

// What has to be blurred, seen from the window's corner. The same rules as KWin's blur
RegionF BentBlur::region(EffectWindow *w, const Glass &glass) const
{
    std::optional<RegionF> content = glass.x11;
    if (SurfaceInterface *surface = w->surface(); surface && !surface->blurRegion().isEmpty()) {
        content = surface->blurRegion();
    }
    RegionF region;
    if (content) {
        if (content->isEmpty()) {
            region = w->contentsRect();
        } else {
            region = (w->decoration() ? content->translated(w->contentsRect().topLeft()) : *content) & w->contentsRect();
        }
    }
    if (w->decorationHasAlpha() && w->decoration() && !w->decoration()->blurRegion().isNull()) {
        region += (RegionF(w->decoration()->rect()) - w->contentsRect()).intersected(RegionF(w->decoration()->blurRegion()));
    }
    return region;
}

void BentBlur::draw(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, const WindowPaintData &data, bool forced, const std::function<QPointF(QPointF)> &bend)
{
    const auto it = m_windows.find(w);
    if (it == m_windows.end() || !m_on || w->isDesktop() || (effects->activeFullScreenEffect() && !forced) || !loadShaders()) {
        return;
    }
    Glass &glass = it->second;
    const RegionF shape = region(w, glass);
    if (shape.isEmpty()) {
        return;
    }

    // The mesh, in pixels of the screen, at the very place where the window itself is drawn
    const qreal scale = viewport.scale(), width = w->width(), height = w->height();
    const QPointF corner(std::round(w->x() * scale), std::round(w->y() * scale));
    constexpr int cells = 20;
    std::vector<GLVertex2D> mesh;
    float left = INFINITY, top = INFINITY, right = -INFINITY, bottom = -INFINITY;
    const auto vertex = [&](qreal x, qreal y) {
        const QPointF p = bend(QPointF(x, y));
        const QVector2D at((p.x() * data.xScale() + data.xTranslation()) * scale + corner.x(), (p.y() * data.yScale() + data.yTranslation()) * scale + corner.y());
        left = std::min(left, at.x()), right = std::max(right, at.x()), top = std::min(top, at.y()), bottom = std::max(bottom, at.y());
        return GLVertex2D{.position = at, .texcoord = QVector2D(x * scale, y * scale)};
    };
    const auto cuts = [](qreal from, qreal to, qreal size) {
        std::vector<qreal> list{from};
        for (int i = std::floor(from / size * cells) + 1; i * size / cells < to - 0.01; ++i) {
            if (i * size / cells > from + 0.01) {
                list.push_back(i * size / cells);
            }
        }
        list.push_back(to);
        return list;
    };
    for (const RectF &rect : shape.rects()) {
        const auto xs = cuts(rect.left(), rect.right(), width), ys = cuts(rect.top(), rect.bottom(), height);
        std::vector<GLVertex2D> above, row;
        for (size_t j = 0; j < ys.size(); ++j) {
            row.clear();
            for (qreal x : xs) {
                row.push_back(vertex(x, ys[j]));
            }
            for (size_t i = 0; j > 0 && i + 1 < xs.size(); ++i) {
                mesh.insert(mesh.end(), {above[i], row[i + 1], row[i], above[i], above[i + 1], row[i + 1]});
            }
            std::swap(above, row);
        }
    }

    // What is behind it now: the straight rectangle around the bent window
    const Rect background = RectF(left / scale, top / scale, (right - left) / scale, (bottom - top) / scale).rounded();
    if (background.width() < (1 << m_steps) || background.height() < (1 << m_steps)) {
        return;
    }
    const GLenum format = target.texture() ? target.texture()->internalFormat() : GL_RGBA8;
    if (glass.textures.size() != size_t(m_steps + 1) || glass.textures[0]->size() != background.size() || glass.textures[0]->internalFormat() != format) {
        glass.framebuffers.clear();
        glass.textures.clear();
        for (int i = 0; i <= m_steps; ++i) {
            auto texture = GLTexture::allocate(format, background.size() / (1 << i));
            if (!texture) {
                glass.framebuffers.clear();
                glass.textures.clear();
                return;
            }
            texture->setFilter(GL_LINEAR);
            texture->setWrapMode(GL_CLAMP_TO_EDGE);
            glass.framebuffers.push_back(std::make_unique<GLFramebuffer>(texture.get()));
            glass.textures.push_back(std::move(texture));
        }
    }
    // Parts outside the screen are black, as with KWin's blur
    GLFramebuffer::pushFramebuffer(glass.framebuffers[0].get());
    glClearColor(0, 0, 0, 0);
    glClear(GL_COLOR_BUFFER_BIT);
    GLFramebuffer::popFramebuffer();
    const Rect seen = background & viewport.renderRect().roundedOut();
    if (seen.isEmpty()) {
        return;
    }
    glass.framebuffers[0]->blitFromRenderTarget(target, viewport, seen, seen.translated(-background.topLeft()));

    GLVertexBuffer *vbo = GLVertexBuffer::streamingBuffer();
    vbo->reset();
    vbo->setAttribLayout(std::span(GLVertexBuffer::GLVertex2DLayout), sizeof(GLVertex2D));
    const auto map = vbo->map<GLVertex2D>(6 + mesh.size());
    if (!map) {
        return;
    }
    const float bw = background.width(), bh = background.height();
    const GLVertex2D a{{0, 0}, {0, 1}}, b{{bw, 0}, {1, 1}}, c{{bw, bh}, {1, 0}}, d{{0, bh}, {0, 0}};
    std::ranges::copy(std::array{a, c, d, a, b, c}, map->begin());
    std::ranges::copy(mesh, map->begin() + 6);
    vbo->unmap();
    vbo->bindArrays();

    const auto half = [](const GLTexture *t) { return QVector2D(0.5 / t->width(), 0.5 / t->height()); };
    QMatrix4x4 flat;
    flat.ortho(QRectF(0, 0, bw, bh));
    const auto pass = [&](GLShader *shader, int read, int draw) {
        shader->setUniform("halfpixel", half(glass.textures[read].get()));
        glass.textures[read]->bind();
        GLFramebuffer::pushFramebuffer(glass.framebuffers[draw].get());
        vbo->draw(GL_TRIANGLES, 0, 6);
        GLFramebuffer::popFramebuffer();
    };
    for (GLShader *shader : {m_down.get(), m_up.get()}) {
        ShaderBinder binder(shader);
        shader->setUniform("modelViewProjectionMatrix", flat);
        shader->setUniform("offset", float(m_offset));
        if (shader == m_down.get()) {
            for (int i = 1; i <= m_steps; ++i) {
                pass(shader, i - 1, i);
            }
        } else {
            for (int i = m_steps; i > 1; --i) {
                pass(shader, i, i - 1);
            }
        }
    }

    const float opacity = w->opacity() * data.opacity();
    const BorderRadius radius = w->window()->borderRadius().scaled(scale);
    ShaderBinder binder(m_bent.get());
    m_bent->setUniform("modelViewProjectionMatrix", viewport.projectionMatrix());
    m_bent->setUniform("background", QVector4D(background.x() * scale, background.y() * scale, bw * scale, bh * scale));
    m_bent->setUniform("colorMatrix", m_color);
    m_bent->setUniform("offset", float(m_offset));
    m_bent->setUniform("halfpixel", half(glass.textures[1].get()));
    m_bent->setUniform("halfSize", QVector2D(width * scale / 2, height * scale / 2));
    m_bent->setUniform("cornerRadius", QVector4D(radius.topLeft(), radius.topRight(), radius.bottomRight(), radius.bottomLeft()));
    m_bent->setUniform("opacity", opacity * opacity);
    m_bent->setUniform("noise", float(m_noise));
    glass.textures[1]->bind();
    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    vbo->draw(GL_TRIANGLES, 6, mesh.size());
    glDisable(GL_BLEND);
    vbo->unbindArrays();
}

}
