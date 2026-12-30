// Compiz Fusion's "reflex": light that stands still on the screen and glides over the windows that move under it
// SPDX-License-Identifier: GPL-2.0-or-later
#include "stage.h"

#include "opengl/glshader.h"
#include "opengl/glshadermanager.h"
#include "opengl/glvertexbuffer.h"
#include "scene/borderradius.h"
#include "window.h"

#include <QPainter>
#include <QTimer>
#include <cmath>

namespace KWin
{
class KorouiReflection : public Effect
{
    Q_OBJECT
public:
    KorouiReflection() { reconfigure(ReconfigureAll); }
    ~KorouiReflection() override { if (m_streaks) effects->makeOpenGLContextCurrent(); }
    static bool supported() { return effects->isOpenGLCompositing(); }
    void reconfigure(ReconfigureFlags) override
    {
        const KConfigGroup c = effectConfig("koroui_reflection");
        m_strength = std::clamp(c.readEntry("Strength", 35), 0, 100) / 100.f;
        m_whole = c.readEntry("WholeWindow", false);
        effects->addRepaintFull();
    }
    // Behind the wobbly windows, so that the light bends with them
    int requestedEffectChainPosition() const override { return 90; }
    bool isActive() const override { return m_strength > 0; }
    bool blocksDirectScanout() const override { return false; }
    bool drawWindow(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &region, WindowPaintData &data) override
    {
        const bool ok = effects->drawWindow(target, viewport, w, mask, region, data);
        if (ok && !w->isFullScreen() && w->decoration() && (w->isNormalWindow() || w->isDialog())) shine(target, viewport, w, region, data);
        return ok;
    }
    QString debug(const QString &parameter) const override { return tryEffect(this, parameter); }

public Q_SLOTS:
    void tryOut(const QString &) {}

private:
    void shine(const RenderTarget &target, const RenderViewport &viewport, EffectWindow *w, const Region &region, const WindowPaintData &data)
    {
        if (!m_streaks) {
            QImage i(1024, 256, QImage::Format_ARGB32_Premultiplied); i.fill(Qt::black);
            QPainter q(&i); q.setRenderHint(QPainter::Antialiasing); q.setPen(Qt::NoPen); q.setCompositionMode(QPainter::CompositionMode_Plus);
            for (const auto &[x, wide, light] : {std::tuple{60, 120, 150}, {210, 40, 90}, {420, 200, 120}, {650, 30, 170}, {700, 70, 80}, {880, 100, 140}}) for (int o : {-1024, 0, 1024}) {
                QLinearGradient g(0, 0, 0, 256); g.setColorAt(0, QColor(light, light, light)); g.setColorAt(1, QColor(light / 4, light / 4, light / 4)); q.setBrush(g);
                q.drawPolygon(QPolygonF({QPointF(x + o + 110, 0), QPointF(x + o + wide + 110, 0), QPointF(x + o + wide, 256), QPointF(x + o, 256)}));
            }
            q.end();
            m_streaks = GLTexture::upload(i);
            if (!m_streaks) return;
            m_streaks->setFilter(GL_LINEAR); m_streaks->setWrapMode(GL_REPEAT);
        }
        const qreal scale = viewport.scale(), radius = w->window()->borderRadius().topLeft();
        const RectF frame = w->frameGeometry(), inner = w->contentsRect();
        const float bar = m_whole ? frame.height() : std::max(0.0, inner.y());
        if (bar < 1) return;
        const float width = 900, W = frame.width();
        std::vector<GLVertex2D> v;
        const auto strip = [&](float y0, float y1) {
            // Round corners: a little shorter in the first lines, and the last ones if it is the whole window
            const auto inset = [&](float y) { const float d = std::min(y, m_whole ? float(frame.height()) - y : y); return d >= radius ? 0.f : float(radius - std::sqrt(std::max(0.0, radius * radius - (radius - d) * (radius - d)))); };
            const float in = inset((y0 + y1) / 2);
            const auto at = [&](float x, float y) {
                return GLVertex2D{.position = QVector2D((frame.x() + data.xTranslation() + x * data.xScale()) * scale, (frame.y() + data.yTranslation() + y * data.yScale()) * scale), .texcoord = QVector2D((frame.x() + x) / width, m_whole ? 1 - y / bar : 1 - y / bar)};
            };
            v.insert(v.end(), {at(in, y0), at(W - in, y1), at(in, y1), at(in, y0), at(W - in, y0), at(W - in, y1)});
        };
        const float round = std::min<float>(radius, bar);
        for (float y = 0; y < round; y += 0.5f) strip(y, std::min(round, y + 0.5f));
        if (m_whole) { strip(round, bar - round); for (float y = bar - round; y < bar; y += 0.5f) strip(y, std::min(bar, y + 0.5f)); } else if (bar > round) strip(round, bar);
        GLVertexBuffer *vbo = GLVertexBuffer::streamingBuffer();
        vbo->reset();
        vbo->setAttribLayout(std::span(GLVertexBuffer::GLVertex2DLayout), sizeof(GLVertex2D));
        const auto map = vbo->map<GLVertex2D>(v.size());
        if (!map) return;
        std::ranges::copy(v, map->begin());
        vbo->unmap();
        vbo->bindArrays();
        GLShader *shader = ShaderManager::instance()->shader(ShaderTrait::MapTexture | ShaderTrait::Modulate | ShaderTrait::TransformColorspace);
        ShaderBinder binder(shader);
        const float s = m_strength * w->opacity() * data.opacity() * data.brightness();
        shader->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, viewport.projectionMatrix());
        shader->setUniform(GLShader::Vec4Uniform::ModulationConstant, QVector4D(s, s, s, 1));
        shader->setColorspaceUniforms(ColorDescription::sRGB, target.colorDescription(), RenderingIntent::Perceptual);
        const bool clipping = region != Region::infinite();
        const Region clip = clipping ? viewport.transform().map(region, target.transformedSize()) : Region::infinite();
        if (clipping) glEnable(GL_SCISSOR_TEST);
        glEnable(GL_BLEND);
        // Light only: it never makes the window less see-through
        glBlendFuncSeparate(GL_ONE, GL_ONE, GL_ZERO, GL_ONE);
        m_streaks->bind();
        vbo->draw(clip, GL_TRIANGLES, 0, v.size(), clipping);
        m_streaks->unbind();
        glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
        glDisable(GL_BLEND);
        if (clipping) glDisable(GL_SCISSOR_TEST);
        vbo->unbindArrays();
    }
    std::unique_ptr<GLTexture> m_streaks;
    float m_strength = 0.35f;
    bool m_whole = false;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiReflection, "reflection.json", return KorouiReflection::supported();, return false;)
}
#include "reflection_effect.moc"
