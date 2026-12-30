// SPDX-License-Identifier: GPL-2.0-or-later
#include "show.h" // first: it brings the OpenGL functions
#include "item.h"
#include <QElapsedTimer>
#include <QOpenGLFramebufferObject>
#include <QQmlEngine>
#include <QQuickOpenGLUtils>
#include <QQuickWindow>

namespace
{
class Player : public QQuickFramebufferObject::Renderer
{
public:
    void synchronize(QQuickFramebufferObject *item) override
    {
        const auto p = static_cast<EffectPreview *>(item);
        if (p->m_effect != m_effect) m_show = std::make_unique<Koro::Show>(), m_effect = p->m_effect;
        if (m_show) m_show->set(p->m_effect, p->m_options, p->m_look);
        m_playing = p->m_playing;
    }
    QOpenGLFramebufferObject *createFramebufferObject(const QSize &size) override { return new QOpenGLFramebufferObject(size); }
    void render() override
    {
        // After a pause it goes on where it was
        const float ms = m_clock.isValid() ? std::min<float>(m_clock.restart(), 50) : (m_clock.start(), 16);
        const QSize s = framebufferObject()->size();
        if (!m_painter) m_painter = std::make_unique<Koro::Painter>();
        glDisable(GL_SCISSOR_TEST); glDisable(GL_STENCIL_TEST); glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE); glViewport(0, 0, s.width(), s.height());
        glClearColor(0, 0, 0, 1); glClear(GL_COLOR_BUFFER_BIT);
        if (m_show && !m_effect.isEmpty()) m_show->frame(*m_painter, s.width(), s.height(), ms);
        QQuickOpenGLUtils::resetOpenGLState();
        if (m_playing) update();
    }

private:
    std::unique_ptr<Koro::Painter> m_painter;
    std::unique_ptr<Koro::Show> m_show;
    QString m_effect;
    QElapsedTimer m_clock;
    bool m_playing = true;
};
}
EffectPreview::EffectPreview(QQuickItem *parent)
    : QQuickFramebufferObject(parent)
{
    setMirrorVertically(true);
    connect(this, &EffectPreview::changed, this, &QQuickItem::update);
}
QQuickFramebufferObject::Renderer *EffectPreview::createRenderer() const { return new Player; }
void EffectPreview::prepare() { QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL); }
void EffectPreview::add() { qmlRegisterType<EffectPreview>("org.koroui.effects", 1, 0, "EffectPreview"); }
