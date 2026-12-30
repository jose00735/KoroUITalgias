// The pieces of a window frame (corners, sides, middle), painted once and then only put together.
// KSvg paints a picture of the whole window for every new size, on the processor: at 4K that takes 40 ms and more, and resizing stutters.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <KDecoration3/DecorationShadow>
#include <KSvg/Svg>
#include <QHash>
#include <QPainter>
#include <QPixmap>
#include <QRegion>
#include <memory>

namespace KorouiFrame
{
class Pieces
{
public:
    // The same for all windows with this theme, for as long as there is one
    static std::shared_ptr<Pieces> of(const QString &file);
    explicit Pieces(const QString &file);
    bool has(const QString &prefix) { return m_svg.hasElement(prefix + QLatin1String("-center")); }
    // The frame of a window of that size, with "padding" around it for the shadow; only what touches "part"
    void draw(QPainter *painter, const QString &prefix, bool sides, const QSizeF &window, const QMarginsF &padding, qreal scale, const QRectF &part);
    // Where the mask is solid
    QRegion mask(const QString &prefix, const QSize &size);
    std::shared_ptr<KDecoration3::DecorationShadow> shadow(const QString &prefix, const QMarginsF &padding);

private:
    QSizeF size(const QString &element);
    QMarginsF sides(const QString &prefix);
    bool hint(const QString &prefix, const char *name);
    const QPixmap &piece(const QString &element, qreal scale);
    QImage whole(const QString &prefix, const QSize &size);
    QString m_file;
    KSvg::Svg m_svg;
    QHash<QString, QSizeF> m_sizes;
    QHash<QString, bool> m_hints;
    QHash<QString, QPixmap> m_pieces;
    QHash<QString, std::pair<QSize, QRegion>> m_masks;
    QHash<QString, std::shared_ptr<KDecoration3::DecorationShadow>> m_shadows;
};
}
