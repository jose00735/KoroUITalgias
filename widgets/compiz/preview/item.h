// EffectPreview: plays one effect on a small desktop inside a window of the settings. Needs Qt Quick on OpenGL.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QKeySequence>
#include <QQuickFramebufferObject>
#include <QVariantMap>

class EffectPreview : public QQuickFramebufferObject
{
    Q_OBJECT
    Q_PROPERTY(QString effect MEMBER m_effect NOTIFY changed)
    Q_PROPERTY(QVariantMap options MEMBER m_options NOTIFY changed)
    Q_PROPERTY(QString look MEMBER m_look NOTIFY changed)       // mac, mac-dark or win7
    Q_PROPERTY(bool playing MEMBER m_playing NOTIFY changed)
public:
    // Keys as KDE's files spell them, whatever language the desktop speaks
    Q_INVOKABLE QString spelled(const QKeySequence &keys) const { return keys.toString(QKeySequence::PortableText); }
    Q_INVOKABLE QKeySequence keys(const QString &text) const { return QKeySequence::fromString(text, QKeySequence::PortableText); }
    explicit EffectPreview(QQuickItem *parent = nullptr);
    Renderer *createRenderer() const override;
    static void prepare(); // before the application is made
    static void add();     // import org.koroui.effects
    QString m_effect, m_look;
    QVariantMap m_options;
    bool m_playing = true;
Q_SIGNALS:
    void changed();
};
