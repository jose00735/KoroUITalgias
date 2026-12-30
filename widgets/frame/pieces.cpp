// SPDX-License-Identifier: GPL-2.0-or-later
#include "pieces.h"

#include <QBitmap>
#include <cmath>

namespace KorouiFrame
{
std::shared_ptr<Pieces> Pieces::of(const QString &file)
{
    static QHash<QString, std::weak_ptr<Pieces>> all;
    auto p = all[file].lock();
    if (!p) all[file] = p = std::make_shared<Pieces>(file);
    return p;
}
Pieces::Pieces(const QString &file)
    : m_file(file)
{
    m_svg.setImagePath(file);
    m_svg.setContainsMultipleImages(true); // otherwise every piece is painted in its own size and enlarged
    m_svg.setDevicePixelRatio(1); // sizes are given in real pixels here
}
QSizeF Pieces::size(const QString &element)
{
    auto i = m_sizes.find(element);
    if (i == m_sizes.end()) i = m_sizes.insert(element, m_svg.hasElement(element) ? QSizeF(m_svg.elementSize(element)) : QSizeF(0, 0));
    return *i;
}
QMarginsF Pieces::sides(const QString &p)
{
    return QMarginsF(size(p + QLatin1String("-left")).width(), size(p + QLatin1String("-top")).height(), size(p + QLatin1String("-right")).width(), size(p + QLatin1String("-bottom")).height());
}
bool Pieces::hint(const QString &prefix, const char *name)
{
    const QString own = prefix + QLatin1Char('-') + QLatin1String(name);
    auto i = m_hints.find(own);
    if (i == m_hints.end()) i = m_hints.insert(own, m_svg.hasElement(own) || m_svg.hasElement(QLatin1String(name)));
    return *i;
}
const QPixmap &Pieces::piece(const QString &element, qreal scale)
{
    const QString key = element + QLatin1Char('@') + QString::number(scale);
    if (const auto i = m_pieces.constFind(key); i != m_pieces.constEnd()) return *i;
    if (m_pieces.size() > 120) m_pieces.clear(); // screens with many different scales
    const QSizeF s = size(element) * scale;
    QPixmap px(std::max(1, int(std::ceil(s.width()))), std::max(1, int(std::ceil(s.height()))));
    px.fill(Qt::transparent);
    if (!s.isEmpty()) {
        QPainter p(&px);
        p.setCompositionMode(QPainter::CompositionMode_Source);
        m_svg.paint(&p, QRectF(px.rect()), element);
    }
    return *m_pieces.insert(key, px);
}
void Pieces::draw(QPainter *painter, const QString &prefix, bool borders, const QSizeF &window, const QMarginsF &padding, qreal scale, const QRectF &part)
{
    const qreal dpr = painter->device()->devicePixelRatio();
    const QTransform toDevice = painter->deviceTransform();
    const QRectF wanted = toDevice.mapRect(part);
    // In whole pixels, and the far sides counted from the far edge: the line around the window must be there at every size
    const QPoint near = toDevice.map(QPointF()).toPoint(), far = toDevice.map(QPointF(window.width(), window.height())).toPoint();
    const QMarginsF m = (borders ? sides(prefix) : QMarginsF()) * scale;
    const int x0 = near.x() - qRound(padding.left() * scale), x3 = far.x() + qRound(padding.right() * scale), x1 = x0 + int(std::ceil(m.left())), x2 = x3 - int(std::ceil(m.right()));
    const int y0 = near.y() - qRound(padding.top() * scale), y3 = far.y() + qRound(padding.bottom() * scale), y1 = y0 + int(std::ceil(m.top())), y2 = y3 - int(std::ceil(m.bottom()));

    painter->save();
    // From here on one unit is one real pixel. What is there was cleared, and pieces that meet must not shine through each other
    painter->setWorldTransform(QTransform::fromScale(1 / dpr, 1 / dpr));
    painter->setCompositionMode(QPainter::CompositionMode_Source);
    painter->setRenderHint(QPainter::SmoothPixmapTransform);
    const auto fill = [&](const char *name, int left, int top, int right, int bottom, bool tile) {
        const QString element = prefix + QLatin1Char('-') + QLatin1String(name);
        const QRect to(left, top, right - left, bottom - top);
        if (to.width() <= 0 || to.height() <= 0 || !wanted.intersects(to) || size(element).isEmpty()) return;
        const QPixmap &px = piece(element, scale);
        if (tile) painter->drawTiledPixmap(to, px); else if (px.size() == to.size()) painter->drawPixmap(to.topLeft(), px); else painter->drawPixmap(to, px);
    };
    fill("center", x1, y1, x2, y2, hint(prefix, "hint-tile-center"));
    if (borders) {
        const bool tile = !hint(prefix, "hint-stretch-borders");
        fill("left", x0, y1, x1, y2, tile);
        fill("right", x2, y1, x3, y2, tile);
        fill("top", x1, y0, x2, y1, tile);
        fill("bottom", x1, y2, x2, y3, tile);
        fill("topleft", x0, y0, x1, y1, false);
        fill("topright", x2, y0, x3, y1, false);
        fill("bottomleft", x0, y2, x1, y3, false);
        fill("bottomright", x2, y2, x3, y3, false);
    }
    painter->restore();
}
QImage Pieces::whole(const QString &prefix, const QSize &size)
{
    QImage image(size, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter p(&image);
    draw(&p, prefix, true, size, QMarginsF(), 1, image.rect());
    return image;
}
QRegion Pieces::mask(const QString &prefix, const QSize &size)
{
    const auto solid = [&](const QSize &s) { return QRegion(QPixmap::fromImage(whole(prefix, s)).mask()); };
    const QMarginsF m = sides(prefix);
    const QPoint cut(std::ceil(m.left()) + 1, std::ceil(m.top()) + 1);
    const QSize small(cut.x() + 1 + std::ceil(m.right()), cut.y() + 1 + std::ceil(m.bottom()));
    if (size.width() < small.width() || size.height() < small.height()) return solid(size);
    auto i = m_masks.find(prefix);
    if (i == m_masks.end()) i = m_masks.insert(prefix, {small, solid(small)});
    // The smallest one, with its middle pulled apart
    const int dx = size.width() - small.width(), dy = size.height() - small.height();
    QRegion out;
    for (const QRect &r : i->second) {
        const int x = r.x() < cut.x() ? r.x() : r.x() + dx, y = r.y() < cut.y() ? r.y() : r.y() + dy;
        const int x2 = r.x() + r.width(), y2 = r.y() + r.height();
        out += QRect(QPoint(x, y), QPoint((x2 <= cut.x() ? x2 : x2 + dx) - 1, (y2 <= cut.y() ? y2 : y2 + dy) - 1));
    }
    return out;
}
std::shared_ptr<KDecoration3::DecorationShadow> Pieces::shadow(const QString &prefix, const QMarginsF &padding)
{
    auto &s = m_shadows[prefix];
    if (s) return s;
    // Only as large as its corners: KWin pulls the middle apart, on the graphics card
    const QMarginsF m = sides(prefix);
    const QPoint cut(std::ceil(std::max(m.left(), padding.left())), std::ceil(std::max(m.top(), padding.top())));
    const QSize size(cut.x() + 2 + std::ceil(std::max(m.right(), padding.right())), cut.y() + 2 + std::ceil(std::max(m.bottom(), padding.bottom())));
    QImage image = whole(prefix, size);
    {
        QPainter p(&image);
        p.setCompositionMode(QPainter::CompositionMode_DestinationOut);
        p.fillRect(QRectF(QPointF(), QSizeF(size)).marginsRemoved(padding), Qt::black);
    }
    s = std::make_shared<KDecoration3::DecorationShadow>();
    s->setShadow(image);
    s->setPadding(padding);
    s->setInnerShadowRect(QRectF(cut, QSizeF(2, 2)));
    return s;
}
}
