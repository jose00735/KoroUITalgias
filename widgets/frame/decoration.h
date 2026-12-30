/*
    SPDX-FileCopyrightText: 2009, 2010, 2012 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2025 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "decorationbuttongroup.h"

#include <KDecoration3/Decoration>
#include <KSharedConfig>

namespace KSvg
{
class FrameSvg;
}

namespace KorouiFrame
{

class DecorationTheme;
class Pieces;

class Decoration : public KDecoration3::Decoration
{
    Q_OBJECT

public:
    explicit Decoration(QObject *parent = nullptr, const QVariantList &args = QVariantList());
    ~Decoration() override;

    qreal buttonSizeFactor() const;
    void setButtonSizeFactor(qreal factor);

    void paint(QPainter *painter, const QRectF &repaintRegion) override;

public Q_SLOTS:
    bool init() override;

Q_SIGNALS:
    void buttonSizeFactorChanged();

private:
    void onWindowActiveChanged();
    void onWindowSizeChanged();
    void onWindowMaximizedChanged();
    void onWindowCaptionChanged();
    void onWindowScaleChanged();

    void onDecorationBordersChanged();
    void onDecorationSettingsChanged();

    KDecoration3::DecorationButton *instantiateButton(KDecoration3::DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent) const;

    void updateButtonSizeFactor();
    void updateBorders();
    void updateResizeOnlyBorders();
    void updateTitleBar();
    void updateCaption();
    void positionButtons();
    void updateDecoration();
    void updateBlur();

    KSharedConfigPtr m_auroraerc;
    std::shared_ptr<DecorationTheme> m_theme;
    QString m_themeName;

    std::shared_ptr<Pieces> m_pieces;
    QString m_active, m_inactive, m_maximized, m_maximizedInactive, m_current;
    bool m_hasMask = false;

    std::unique_ptr<DecorationButtonGroup> m_leftButtons;
    std::unique_ptr<DecorationButtonGroup> m_rightButtons;
    std::unique_ptr<QTimer> m_buttonsTimer;

    QRectF m_captionRect;
    qreal m_buttonSizeFactor = 1.0;
};

} // namespace KorouiFrame
