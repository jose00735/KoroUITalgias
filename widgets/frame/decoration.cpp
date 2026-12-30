/*
    SPDX-FileCopyrightText: 2009, 2010, 2012 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2025 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    Changed for KoroUITalgias: the frame is put together from ready pieces, see pieces.h

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "decoration.h"
#include "pieces.h"
#include "decorationbutton.h"
#include "decorationbuttongroup.h"
#include "decorationtheme.h"
#include "decorationthemeprovider.h"
#include "util.h"

#include <KConfigGroup>
#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>
#include <KPluginFactory>

#include <QDebug>
#include <QMouseEvent>
#include <QPainter>
#include <QTimer>

K_PLUGIN_FACTORY_WITH_JSON(KorouiFrameFactory,
                           "frame.json",
                           registerPlugin<KorouiFrame::Decoration>();
                           registerPlugin<KorouiFrame::DecorationThemeProvider>();)

namespace KorouiFrame
{

// glass.sh looks for this to see if it has to be compiled again
extern "C" __attribute__((used, visibility("default"))) const char koroui_frame_built_for[] = "koroui frame for KDecoration " BUILT_FOR ";";

Decoration::Decoration(QObject *parent, const QVariantList &args)
    : KDecoration3::Decoration(parent, args)
{
    if (!args.isEmpty()) {
        const auto map = args.first().toMap();
        m_themeName = map.value(QStringLiteral("theme")).toString().mid(QLatin1String("__aurorae__svg__").size());
    }
}

Decoration::~Decoration()
{
}

qreal Decoration::buttonSizeFactor() const
{
    return m_buttonSizeFactor;
}

void Decoration::setButtonSizeFactor(qreal factor)
{
    if (m_buttonSizeFactor != factor) {
        m_buttonSizeFactor = factor;
        Q_EMIT buttonSizeFactorChanged();
    }
}

bool Decoration::init()
{
    m_theme = DecorationTheme::open(m_themeName);
    if (!m_theme->isValid()) {
        return false;
    }

    m_auroraerc = KSharedConfig::openConfig(QStringLiteral("auroraerc"));
    updateButtonSizeFactor();

    m_pieces = Pieces::of(m_theme->decorationPath());
    const auto one = [this](const char *name, const QString &otherwise) { return m_pieces->has(QLatin1String(name)) ? QString(QLatin1String(name)) : otherwise; };
    m_active = QStringLiteral("decoration");
    m_inactive = one("decoration-inactive", m_active);
    m_maximized = one("decoration-maximized", m_active);
    m_maximizedInactive = one("decoration-maximized-inactive", m_maximized);
    m_hasMask = m_pieces->has(QStringLiteral("mask"));

    m_leftButtons = std::make_unique<DecorationButtonGroup>(DecorationButtonGroup::Position::Left, this, std::bind_front(&Decoration::instantiateButton, this));
    m_leftButtons->setSpacing(m_theme->buttonSpacing());
    m_leftButtons->setButtonGroupHover(m_theme->buttonGroupHover());

    m_rightButtons = std::make_unique<DecorationButtonGroup>(DecorationButtonGroup::Position::Right, this, std::bind_front(&Decoration::instantiateButton, this));
    m_rightButtons->setSpacing(m_theme->buttonSpacing());
    m_rightButtons->setButtonGroupHover(m_theme->buttonGroupHover());

    m_buttonsTimer = std::make_unique<QTimer>();
    m_buttonsTimer->setSingleShot(true);
    connect(m_buttonsTimer.get(), &QTimer::timeout, this, &Decoration::positionButtons);
    connect(m_leftButtons.get(), &DecorationButtonGroup::geometryChanged, m_buttonsTimer.get(), qOverload<>(&QTimer::start));
    connect(m_rightButtons.get(), &DecorationButtonGroup::geometryChanged, m_buttonsTimer.get(), qOverload<>(&QTimer::start));

    updateBorders();
    updateResizeOnlyBorders();
    updateTitleBar();
    updateCaption();
    positionButtons();
    updateDecoration();
    updateBlur();

    connect(window(), &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::onWindowActiveChanged);
    connect(window(), &KDecoration3::DecoratedWindow::sizeChanged, this, &Decoration::onWindowSizeChanged);
    connect(window(), &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::onWindowMaximizedChanged);
    connect(window(), &KDecoration3::DecoratedWindow::captionChanged, this, &Decoration::onWindowCaptionChanged);
    connect(window(), &KDecoration3::DecoratedWindow::scaleChanged, this, &Decoration::onWindowScaleChanged);

    connect(settings().get(), &KDecoration3::DecorationSettings::reconfigured, this, &Decoration::onDecorationSettingsChanged);

    connect(this, &KDecoration3::Decoration::bordersChanged, this, &Decoration::onDecorationBordersChanged);

    return true;
}

KDecoration3::DecorationButton *Decoration::instantiateButton(KDecoration3::DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent) const
{
    switch (type) {
    case KDecoration3::DecorationButtonType::Menu: {
        if (!m_theme->menuButtonPath().isEmpty()) {
            auto button = new MenuDecorationButton(decoration, parent);
            button->setImagePath(m_theme->menuButtonPath(), m_theme->menuButtonSize() * buttonSizeFactor());
            connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
                button->setImplicitSize(m_theme->menuButtonSize() * buttonSizeFactor());
            });
            return button;
        } else {
            auto button = new FallbackMenuDecorationButton(decoration, parent);
            button->setImplicitSize(m_theme->menuButtonSize() * buttonSizeFactor());
            connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
                button->setImplicitSize(m_theme->menuButtonSize() * buttonSizeFactor());
            });
            return button;
        }
    }
    case KDecoration3::DecorationButtonType::ApplicationMenu: {
        if (!m_theme->appMenuButtonPath().isEmpty()) {
            auto button = new AppMenuDecorationButton(decoration, parent);
            button->setImagePath(m_theme->appMenuButtonPath(), m_theme->appMenuButtonSize() * buttonSizeFactor());
            connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
                button->setImplicitSize(m_theme->appMenuButtonSize() * buttonSizeFactor());
            });
            return button;
        } else {
            auto button = new FallbackAppMenuDecorationButton(decoration, parent);
            button->setImplicitSize(m_theme->appMenuButtonSize() * buttonSizeFactor());
            connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
                button->setImplicitSize(m_theme->appMenuButtonSize() * buttonSizeFactor());
            });
            return button;
        }
    }
    case KDecoration3::DecorationButtonType::OnAllDesktops: {
        if (m_theme->allDesktopsButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new OnAllDesktopsDecorationButton(decoration, parent);
        button->setImagePath(m_theme->allDesktopsButtonPath(), m_theme->allDesktopsButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->allDesktopsButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::Minimize: {
        if (m_theme->minimizeButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new MinimizeDecorationButton(decoration, parent);
        button->setImagePath(m_theme->minimizeButtonPath(), m_theme->minimizeButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->minimizeButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::Maximize: {
        if (m_theme->maximizeButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new MaximizeDecorationButton(decoration, parent);
        button->setImagePath(m_theme->maximizeButtonPath(), m_theme->restoreButtonPath(), m_theme->maximizeRestoreButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->maximizeRestoreButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::Close: {
        if (m_theme->closeButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new CloseDecorationButton(decoration, parent);
        button->setImagePath(m_theme->closeButtonPath(), m_theme->closeButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->closeButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::ContextHelp: {
        if (m_theme->helpButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new HelpDecorationButton(decoration, parent);
        button->setImagePath(m_theme->helpButtonPath(), m_theme->helpButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->helpButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::Shade: {
        if (m_theme->shadeButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new ShadeDecorationButton(decoration, parent);
        button->setImagePath(m_theme->shadeButtonPath(), m_theme->shadeButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->shadeButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::KeepBelow: {
        if (m_theme->keepBelowButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new KeepBelowDecorationButton(decoration, parent);
        button->setImagePath(m_theme->keepBelowButtonPath(), m_theme->keepBelowButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->keepBelowButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::KeepAbove: {
        if (m_theme->keepAboveButtonPath().isEmpty()) {
            return nullptr;
        }
        auto button = new KeepAboveDecorationButton(decoration, parent);
        button->setImagePath(m_theme->keepAboveButtonPath(), m_theme->keepAboveButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->keepAboveButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    case KDecoration3::DecorationButtonType::Spacer: {
        auto button = new SpacerButton(decoration, parent);
        button->setImplicitSize(m_theme->spacerButtonSize() * buttonSizeFactor());
        connect(this, &Decoration::buttonSizeFactorChanged, button, [this, button]() {
            button->setImplicitSize(m_theme->spacerButtonSize() * buttonSizeFactor());
        });
        return button;
    }
    default:
        return nullptr;
    }
}

void Decoration::onWindowActiveChanged()
{
    updateDecoration();
}

void Decoration::onWindowSizeChanged()
{
    updateTitleBar();
    positionButtons();
    updateCaption();
    updateBlur();
}

void Decoration::onWindowMaximizedChanged()
{
    updateBorders();
    updateResizeOnlyBorders();
    updateTitleBar();
    positionButtons();
    updateCaption();
    updateDecoration();
    updateBlur();
}

void Decoration::onWindowCaptionChanged()
{
    if (!m_captionRect.isEmpty()) {
        update(m_captionRect);
    }
}

void Decoration::onWindowScaleChanged()
{
    update();
}

void Decoration::onDecorationBordersChanged()
{
    updateTitleBar();
    positionButtons();
    updateCaption();
    updateBlur();
}

void Decoration::onDecorationSettingsChanged()
{
    m_auroraerc->reparseConfiguration();

    updateButtonSizeFactor();
    updateBorders();
    updateResizeOnlyBorders();
    updateTitleBar();
    positionButtons();
}

void Decoration::updateButtonSizeFactor()
{
    const KConfigGroup group(m_auroraerc, m_themeName);
    const int buttonSize = group.readEntry("ButtonSize", 1);
    setButtonSizeFactor(1.0 + (buttonSize - 1) * 0.2);
}

void Decoration::updateBorders()
{
    if (window()->isMaximized()) {
        setBorders(m_theme->maximizedBorders(buttonSizeFactor()));
    } else {
        setBorders(m_theme->borders(settings()->borderSize(), buttonSizeFactor()));
    }
}

void Decoration::updateResizeOnlyBorders()
{
    const qreal extSize = settings()->largeSpacing();
    QMarginsF resizeOnlyBorders(0, extSize, 0, 0);

    if (settings()->borderSize() == KDecoration3::BorderSize::None) {
        if (!window()->isMaximizedHorizontally()) {
            resizeOnlyBorders.setLeft(extSize);
            resizeOnlyBorders.setRight(extSize);
        }
        if (!window()->isMaximizedVertically()) {
            resizeOnlyBorders.setBottom(extSize);
        }
    } else if (settings()->borderSize() == KDecoration3::BorderSize::NoSides && !window()->isMaximizedHorizontally()) {
        resizeOnlyBorders.setLeft(extSize);
        resizeOnlyBorders.setRight(extSize);
    }

    setResizeOnlyBorders(resizeOnlyBorders);
}

void Decoration::updateTitleBar()
{
    if (window()->isMaximized()) {
        const QMarginsF borders = m_theme->maximizedBorders(buttonSizeFactor());
        setTitleBar(QRectF(borders.left(), 0, window()->width(), borders.top()));
    } else {
        const QMarginsF borders = m_theme->borders(settings()->borderSize(), buttonSizeFactor());
        setTitleBar(QRectF(borders.left(), 0, window()->width(), borders.top()));
    }
}

void Decoration::updateCaption()
{
    const qreal top = window()->isMaximized() ? m_theme->titleEdgesMaximized().top() : m_theme->titleEdges().top();
    const qreal left = m_leftButtons->geometry().right() + m_theme->titleBorderLeft();
    const qreal right = m_rightButtons->geometry().left() - m_theme->titleBorderRight();
    const qreal height = std::max(m_theme->titleHeight(), m_theme->buttonHeight());

    const QRectF captionRect(left, top, right - left, height);
    if (m_captionRect == captionRect) {
        return;
    }

    m_captionRect = captionRect;
    update(m_captionRect);
}

void Decoration::positionButtons()
{
    m_buttonsTimer->stop();

    const QMarginsF edges = window()->isMaximized() ? m_theme->titleEdgesMaximized() : m_theme->titleEdges();
    const qreal buttonMargin = window()->isMaximized() ? m_theme->buttonMarginTopMaximized() : m_theme->buttonMarginTop();

    const QRectF innerTitleRect = QRectF(0, 0, size().width(), borders().top()).marginsRemoved(edges);
    m_leftButtons->setPos(QPointF(innerTitleRect.x(), innerTitleRect.y() + buttonMargin));
    m_rightButtons->setPos(QPointF(innerTitleRect.x() + innerTitleRect.width() - m_rightButtons->geometry().width(), innerTitleRect.y() + buttonMargin));
}

void Decoration::updateDecoration()
{
    const bool active = window()->isActive();
    const QString now = window()->isMaximized() ? (active ? m_maximized : m_maximizedInactive) : (active ? m_active : m_inactive);
    if (m_current != now) {
        m_current = now;
        update();
    }
    setShadow(m_theme->padding().isNull() || window()->isMaximized() ? nullptr : m_pieces->shadow(m_current, m_theme->padding()));
}

void Decoration::updateBlur()
{
    if (!m_hasMask) {
        return;
    }

    if (window()->isMaximized()) {
        setBlurRegion(QRegion(QRect(QPoint(), size().toSize())));
    } else {
        const QMarginsF padding = m_theme->padding();
        const QSizeF full = size().grownBy(padding).shrunkBy(QMarginsF(1, 1, 1, 1));
        setBlurRegion(m_pieces->mask(QStringLiteral("mask"), QSize(std::ceil(full.width()), std::ceil(full.height()))).translated(QPoint(-padding.left() + 1, -padding.top() + 1)));
    }
}

void Decoration::paint(QPainter *painter, const QRectF &repaintRegion)
{
    const qreal scale = frameSvgScale(window()->scale());
    const bool maximized = window()->isMaximized();
    m_pieces->draw(painter, m_current, !maximized, size(), maximized ? QMarginsF() : m_theme->padding(), scale, repaintRegion);

    if (m_captionRect.intersects(repaintRegion)) {
        painter->save();
        painter->setFont(settings()->font());
        painter->setPen(window()->isActive() ? m_theme->activeTextColor() : m_theme->inactiveTextColor());
        const QString elidedCaption = painter->fontMetrics().elidedText(window()->caption(), Qt::ElideMiddle, m_captionRect.width());
        painter->drawText(m_captionRect, m_theme->alignment() | m_theme->verticalAlignment() | Qt::TextSingleLine, elidedCaption);
        painter->restore();
    }

    if (m_leftButtons->geometry().intersects(repaintRegion)) {
        m_leftButtons->paint(painter, repaintRegion);
    }
    if (m_rightButtons->geometry().intersects(repaintRegion)) {
        m_rightButtons->paint(painter, repaintRegion);
    }
}

} // namespace KorouiFrame

#include "decoration.moc"
#include "moc_decoration.cpp"
