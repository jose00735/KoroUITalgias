// SPDX-License-Identifier: GPL-2.0-or-later
#include "show.h"
#include <QPainter>
#include <QPainterPath>
#include <cmath>

namespace Koro
{
static constexpr float W = 960, H = 600, Edge = 30; // the small desktop, and the room for a window's shadow
static constexpr float Pi = 3.14159265f;
static float mix(float a, float b, float t) { return a + (b - a) * t; }
static float smooth(float t) { t = std::clamp(t, 0.f, 1.f); return t * t * (3 - 2 * t); }
static float part(float t, float a, float b) { return smooth((t - a) / (b - a)); }

void Show::set(const QString &what, const QVariantMap &options, const QString &look)
{
    if (what != m_what) { restart(); m_water.stop(); m_fire.clear(); m_knots.clear(); m_motion.rest(0, 3); }
    else if (options != m_options && what == u"animations") { m_anim.reset(); m_step = 0; m_time = 0; }
    m_what = what; m_options = options; m_look = look;
}

// ---- What is seen: a wallpaper, windows and a bar, drawn here so that nothing of anybody else is needed
static QImage canvas(QSizeF s) { QImage i((s * 2).toSize(), QImage::Format_ARGB32_Premultiplied); i.setDevicePixelRatio(2); i.fill(Qt::transparent); return i; }
static QImage wallpaper(const QString &look)
{
    QImage i = canvas({W, H}); QPainter q(&i); q.setRenderHint(QPainter::Antialiasing);
    const bool seven = look == u"win7", dark = look == u"mac-dark";
    QLinearGradient sky(0, 0, 0, H);
    if (seven) { sky.setColorAt(0, QColor(0x0b, 0x4f, 0x9e)); sky.setColorAt(0.6, QColor(0x2f, 0x9b, 0xd8)); sky.setColorAt(1, QColor(0x0c, 0x5a, 0xa5)); }
    else if (dark) { sky.setColorAt(0, QColor(0x10, 0x16, 0x30)); sky.setColorAt(0.6, QColor(0x49, 0x3a, 0x6d)); sky.setColorAt(1, QColor(0x14, 0x12, 0x28)); }
    else { sky.setColorAt(0, QColor(0x1e, 0x4a, 0x7e)); sky.setColorAt(0.55, QColor(0x7f, 0xb8, 0xd6)); sky.setColorAt(1, QColor(0xe9, 0xc9, 0x9a)); }
    q.fillRect(QRectF(0, 0, W, H), sky);
    if (seven) {
        QRadialGradient glow(W / 2, H * 0.52, W * 0.5); glow.setColorAt(0, QColor(190, 240, 255, 190)); glow.setColorAt(1, QColor(190, 240, 255, 0)); q.fillRect(QRectF(0, 0, W, H), glow);
        q.setPen(Qt::NoPen);
        for (int k = 0; k < 4; ++k) { QPainterPath a; const float y = H * (0.75f + k * 0.06f); a.moveTo(0, y); a.cubicTo(W * 0.3, y - 190 + k * 40, W * 0.6, y + 70, W, y - 150 + k * 30); a.lineTo(W, y - 135 + k * 32); a.cubicTo(W * 0.6, y + 90, W * 0.3, y - 170 + k * 40, 0, y + 14); q.setBrush(QColor(255, 255, 255, 46)); q.drawPath(a); }
    } else {
        const QColor hills[] = {dark ? QColor(0x2c, 0x27, 0x4d) : QColor(0x4d, 0x7f, 0x9b), dark ? QColor(0x1f, 0x1c, 0x3a) : QColor(0x2f, 0x5d, 0x73), dark ? QColor(0x12, 0x11, 0x26) : QColor(0x1a, 0x3b, 0x4a)};
        q.setPen(Qt::NoPen);
        for (int k = 0; k < 3; ++k) { QPainterPath a; const float y = H * (0.62f + k * 0.12f); a.moveTo(0, H); a.lineTo(0, y); for (int x = 0; x <= 24; ++x) a.lineTo(x * W / 24, y - std::abs(std::sin(x * 0.55 + k * 1.7)) * (74 - k * 18) - std::sin(x * 1.9 + k) * 11); a.lineTo(W, H); q.setBrush(hills[k]); q.drawPath(a); }
    }
    return i;
}
static QImage window(const QString &look, const QString &name, QSizeF size)
{
    QImage i = canvas(size + QSizeF(Edge * 2, Edge * 2)); QPainter q(&i); q.setRenderHint(QPainter::Antialiasing); q.translate(Edge, Edge);
    const bool seven = look == u"win7", dark = look == u"mac-dark";
    const QRectF all(QPointF(), size); const double r = seven ? 7 : 6, top = seven ? 28 : 24;
    q.setPen(Qt::NoPen);
    for (int k = 14; k > 0; --k) { q.setBrush(QColor(0, 0, 0, 5)); q.drawRoundedRect(all.adjusted(-k * 1.5, -k * 1.5 + 6, k * 1.5, k * 1.5 + 6), r + k * 1.5, r + k * 1.5); }
    q.setCompositionMode(QPainter::CompositionMode_Clear); q.setBrush(Qt::black); q.drawRoundedRect(all, r, r); q.setCompositionMode(QPainter::CompositionMode_SourceOver);
    QRectF inside;
    const bool black = name.startsWith(u"terminal");
    if (seven) {
        QLinearGradient g(0, 0, 0, size.height()); g.setColorAt(0, QColor(170, 210, 245, 120)); g.setColorAt(0.08, QColor(120, 170, 220, 90)); g.setColorAt(1, QColor(120, 175, 225, 110));
        q.setBrush(g); q.setPen(QPen(QColor(20, 40, 70, 190), 1)); q.drawRoundedRect(all.adjusted(0.5, 0.5, -0.5, -0.5), r, r);
        q.setPen(QPen(QColor(255, 255, 255, 170), 1)); q.setBrush(Qt::NoBrush); q.drawRoundedRect(all.adjusted(1.5, 1.5, -1.5, -1.5), r - 1, r - 1);
        const double b = size.width() - 104;
        QLinearGradient red(0, 1, 0, 19); red.setColorAt(0, QColor(230, 160, 140)); red.setColorAt(0.5, QColor(195, 70, 45)); red.setColorAt(1, QColor(225, 110, 70));
        q.setPen(QPen(QColor(20, 40, 70, 160), 1)); q.setBrush(QColor(255, 255, 255, 60)); q.drawRect(QRectF(b, 0.5, 27, 17)); q.drawRect(QRectF(b + 27, 0.5, 25, 17)); q.setBrush(red); q.drawRect(QRectF(b + 52, 0.5, 44, 17));
        q.setPen(QPen(Qt::white, 2)); q.drawLine(QPointF(b + 9, 12), QPointF(b + 18, 12)); q.setPen(QPen(Qt::white, 1.6)); q.drawRect(QRectF(b + 35, 5, 9, 7)); q.drawLine(QPointF(b + 70, 5), QPointF(b + 78, 13)); q.drawLine(QPointF(b + 78, 5), QPointF(b + 70, 13));
        inside = all.adjusted(8, top, -8, -8);
        q.setPen(QPen(QColor(20, 40, 70, 130), 1));
    } else {
        QPainterPath shape; shape.addRoundedRect(all, r, r);
        q.setClipPath(shape);
        QLinearGradient g(0, 0, 0, top); g.setColorAt(0, dark ? QColor(74, 74, 77) : QColor(236, 236, 236)); g.setColorAt(1, dark ? QColor(54, 54, 57) : QColor(206, 206, 206));
        q.fillRect(QRectF(0, 0, size.width(), top), g); q.fillRect(QRectF(0, top - 1, size.width(), 1), dark ? QColor(20, 20, 20) : QColor(160, 160, 160));
        const QColor lights[] = {{0xff, 0x5f, 0x57}, {0xfe, 0xbc, 0x2e}, {0x28, 0xc8, 0x40}};
        for (int k = 0; k < 3; ++k) { q.setPen(QPen(lights[k].darker(118), 0.7)); q.setBrush(lights[k]); q.drawEllipse(QPointF(15 + k * 19, 12), 5.6, 5.6); }
        inside = all.adjusted(0, top, 0, 0); q.setPen(Qt::NoPen);
    }
    q.setBrush(black ? QColor(8, 14, 12, 120) : dark ? QColor(38, 38, 40) : QColor(252, 252, 252)); q.drawRect(inside);
    q.setClipRect(inside, Qt::IntersectClip); q.translate(inside.topLeft()); q.setPen(Qt::NoPen);
    const double w = inside.width(), h = inside.height(); const QColor ink = dark ? QColor(190, 190, 196) : QColor(130, 138, 150);
    if (black) {
        const int lines[] = {46, 30, 62, 20, 54, 38, 26, 58, 34, 48, 22};
        for (int k = 0; k < 11; ++k) { q.setBrush(k % 4 == 0 ? QColor(120, 255, 150) : QColor(70, 200, 105, 220)); q.drawRoundedRect(QRectF(14, 14 + k * 17, w * lines[k] / 100., 6), 3, 3); }
    } else if (name.startsWith(u"photo")) {
        QLinearGradient g(0, 0, 0, h); g.setColorAt(0, QColor(0xf6, 0x9a, 0x5a)); g.setColorAt(0.6, QColor(0xe2, 0x5a, 0x6e)); g.setColorAt(1, QColor(0x5b, 0x2a, 0x6e)); q.fillRect(QRectF(0, 0, w, h), g);
        q.setBrush(QColor(255, 236, 190)); q.drawEllipse(QPointF(w * 0.62, h * 0.5), h * 0.13, h * 0.13); q.setBrush(QColor(50, 24, 66)); QPainterPath a; a.moveTo(0, h); a.lineTo(0, h * 0.8); a.lineTo(w * 0.3, h * 0.48); a.lineTo(w * 0.52, h * 0.78); a.lineTo(w * 0.72, h * 0.62); a.lineTo(w, h * 0.85); a.lineTo(w, h); q.drawPath(a);
    } else if (name.startsWith(u"files")) {
        q.setBrush(dark ? QColor(48, 48, 52) : QColor(228, 234, 242)); q.drawRect(QRectF(0, 0, w * 0.24, h));
        q.setBrush(ink); for (int k = 0; k < 6; ++k) q.drawRoundedRect(QRectF(12, 16 + k * 20, w * (0.12 + 0.03 * (k % 3)), 6), 3, 3);
        for (int k = 0; k < 12; ++k) { const double x = w * 0.24 + 22 + k % 4 * (w * 0.76 - 30) / 4, y = 16 + k / 4 * 72; q.setBrush(seven ? QColor(0xf5, 0xd1, 0x73) : QColor(0x7d, 0xb9, 0xe8)); q.drawRoundedRect(QRectF(x, y, 22, 10), 3, 3); q.drawRoundedRect(QRectF(x, y + 5, 50, 34), 4, 4); q.setBrush(ink); q.drawRoundedRect(QRectF(x + 6, y + 46, 38, 5), 2.5, 2.5); }
    } else {
        q.setBrush(QColor(0x3f, 0x86, 0xd8)); q.drawRoundedRect(QRectF(20, 18, w * 0.45, 14), 4, 4);
        q.setBrush(ink); for (int k = 0; k < 14; ++k) q.drawRoundedRect(QRectF(20, 48 + k * 16, (w - 40) * (k % 5 == 4 ? 0.5 : 0.86 + 0.13 * std::sin(k * 2.1)), 6), 3, 3);
    }
    return i;
}
static QImage barPicture(const QString &look)
{
    QImage i = canvas({W, H}); QPainter q(&i); q.setRenderHint(QPainter::Antialiasing);
    const QColor icons[] = {{0x4a, 0xa3, 0xf0}, {0xf2, 0x8c, 0x3a}, {0x5a, 0xc4, 0x6b}, {0xe8, 0x5a, 0x6a}, {0x9a, 0x77, 0xe0}, {0xf0, 0xc8, 0x45}, {0x52, 0xc7, 0xc7}};
    if (look == u"win7") {
        QLinearGradient g(0, H - 36, 0, H); g.setColorAt(0, QColor(150, 195, 235, 170)); g.setColorAt(0.1, QColor(60, 105, 155, 190)); g.setColorAt(1, QColor(30, 65, 110, 210)); q.fillRect(QRectF(0, H - 36, W, 36), g); q.fillRect(QRectF(0, H - 36, W, 1), QColor(255, 255, 255, 140));
        QRadialGradient orb(24, H - 24, 20); orb.setColorAt(0, QColor(150, 225, 255)); orb.setColorAt(1, QColor(15, 70, 140)); q.setPen(QPen(QColor(10, 40, 80), 1)); q.setBrush(orb); q.drawEllipse(QPointF(26, H - 19), 17, 17); q.setPen(Qt::NoPen);
        for (int k = 0; k < 5; ++k) { q.setBrush(QColor(255, 255, 255, 50)); q.drawRoundedRect(QRectF(56 + k * 48, H - 34, 44, 32), 3, 3); q.setBrush(icons[k]); q.drawRoundedRect(QRectF(68 + k * 48, H - 28, 20, 20), 4, 4); }
    } else {
        q.fillRect(QRectF(0, 0, W, 16), look == u"mac-dark" ? QColor(30, 30, 34, 220) : QColor(248, 248, 250, 225));
        q.setPen(Qt::NoPen); q.setBrush(look == u"mac-dark" ? Qt::white : Qt::black); q.drawEllipse(QPointF(16, 8), 4, 4); for (int k = 0; k < 5; ++k) q.drawRoundedRect(QRectF(32 + k * 42, 6, 28, 4), 2, 2);
        const double x = (W - 7 * 46 - 14) / 2; q.setBrush(QColor(255, 255, 255, 80)); q.drawRoundedRect(QRectF(x, H - 52, 7 * 46 + 14, 48), 9, 9);
        for (int k = 0; k < 7; ++k) { QLinearGradient g(0, H - 46, 0, H - 8); g.setColorAt(0, icons[k].lighter(125)); g.setColorAt(1, icons[k].darker(112)); q.setBrush(g); q.drawRoundedRect(QRectF(x + 12 + k * 46, H - 47, 36, 36), 9, 9); }
    }
    return i;
}
static const std::pair<const char *, QSizeF> arts[] = {{"terminal", {400, 230}}, {"photo", {420, 300}}, {"files", {470, 310}}, {"text", {380, 330}}, {"photo2", {300, 210}}, {"terminal2", {330, 200}}};
static QRectF icon(const QString &look, int k) { return look == u"win7" ? QRectF(56 + k * 48, H - 34, 44, 32) : QRectF((W - 7 * 46 - 14) / 2 + 12 + k * 46, H - 47, 36, 36); }

void Show::art(Painter &p)
{
    if (m_drawn == m_look && p.uploaded("art/wall")) return;
    m_drawn = m_look;
    p.upload("art/wall", wallpaper(m_look)); p.upload("art/bar", barPicture(m_look));
    for (const auto &[n, size] : arts) p.upload("art/" + std::string(n), window(m_look, QString::fromLatin1(n), size));
    QImage c = canvas({24, 24}); { QPainter q(&c); q.setRenderHint(QPainter::Antialiasing); QPainterPath a; a.moveTo(2, 1); a.lineTo(2, 17); a.lineTo(6, 13.5); a.lineTo(8.8, 20); a.lineTo(11.6, 18.8); a.lineTo(8.8, 12.6); a.lineTo(14, 12.4); a.closeSubpath(); const bool seven = m_look == u"win7"; q.setPen(QPen(seven ? Qt::black : Qt::white, 1.2)); q.setBrush(seven ? Qt::white : Qt::black); q.drawPath(a); }
    p.upload("art/pointer", c);
    QImage top(256, 256, QImage::Format_ARGB32_Premultiplied); { QPainter q(&top); QRadialGradient g(128, 128, 180); g.setColorAt(0, QColor(0x8a, 0xd8, 0x6a)); g.setColorAt(1, QColor(0x1f, 0x6e, 0x4a)); q.fillRect(top.rect(), g); q.setRenderHint(QPainter::Antialiasing); q.setPen(QPen(QColor(255, 255, 255, 90), 5)); q.setBrush(Qt::NoBrush); q.drawEllipse(QPointF(128, 128), 48, 48); }
    p.upload("art/cap", top);
}
Glass Show::glass(Painter &, const Window &w, bool screen, Tex back) const
{
    Glass g; g.back = back; g.screen = screen; g.offset = 2; g.color = saturation(1.5f); g.radius = 12;
    g.rect = QRectF(Edge * 2, Edge * 2, w.frame.width() * 2, w.frame.height() * 2);
    return g;
}
void Show::put(Painter &p, const Window &w, const Pose &pose, bool solid)
{
    const bool glassy = !solid && (m_look == u"win7" || w.art.startsWith(u"terminal"));
    Glass g;
    if (glassy) {
        const Tex now = p.end(); g = glass(p, w, true, p.blur("show/back", now, blurStrength(number("_blur", 8)))); p.again(m_stage);
    }
    Mesh m; const QRectF r = w.frame.adjusted(-Edge, -Edge, Edge, Edge);
    const auto v = [&](QPointF q, float a, float b) { V x{float(q.x()), float(q.y()), 0, a, b}; x.r = x.g = x.b = pose.light; x.a = pose.opacity * w.opacity; return x; };
    quad(m, v(r.topLeft(), 0, 0), v(r.topRight(), 1, 0), v(r.bottomRight(), 1, 1), v(r.bottomLeft(), 0, 1));
    Look look; look.tex = picture(p, w.art); look.glass = glassy ? &g : nullptr;
    p.draw(m_view * pose.m, m, look);
}
static void full(Painter &p, const QMatrix4x4 &view, Tex tex, float dx = 0, float alpha = 1)
{
    Mesh m; V a{dx, 0, 0, 0, 0}, b{dx + W, 0, 0, 1, 0}, c{dx + W, H, 0, 1, 1}, d{dx, H, 0, 0, 1}; for (V *v : {&a, &b, &c, &d}) v->a = alpha;
    quad(m, a, b, c, d); Look look; look.tex = tex; p.draw(view, m, look);
}
void Show::wall(Painter &p) { full(p, m_view, picture(p, QStringLiteral("wall"))); }
void Show::bar(Painter &p) { full(p, m_view, picture(p, QStringLiteral("bar"))); }
void Show::pointer(Painter &p, QPointF at)
{
    Mesh m; const float x = at.x(), y = at.y(); quad(m, {x, y, 0, 0, 0}, {x + 30, y, 0, 1, 0}, {x + 30, y + 30, 0, 1, 1}, {x, y + 30, 0, 0, 1});
    Look look; look.tex = picture(p, QStringLiteral("pointer")); p.draw(m_view, m, look);
}
static QList<std::pair<QString, QRectF>> on(int desktop)
{
    using L = QList<std::pair<QString, QRectF>>;
    switch (desktop) {
    case 0: return L{{QStringLiteral("files"), {90, 70, 470, 310}}, {QStringLiteral("terminal"), {430, 250, 400, 230}}};
    case 1: return L{{QStringLiteral("photo"), {330, 60, 420, 300}}, {QStringLiteral("text"), {110, 170, 380, 330}}};
    default: return L{{QStringLiteral("text"), {490, 80, 380, 330}}, {QStringLiteral("photo2"), {110, 90, 300, 210}}, {QStringLiteral("terminal2"), {300, 290, 330, 200}}};
    }
}
void Show::desktop(Painter &p, int number, const char *into)
{
    m_stage = "room";
    p.begin("room", 2 * W, 2 * H, false); wall(p);
    for (const auto &[a, r] : on(number)) put(p, {a, r});
    bar(p);
    const Tex t = p.end(); m_stage = "show";
    p.begin(into, 2 * W, 2 * H, false); glDisable(GL_BLEND); p.copy(t, 2 * W, 2 * H); p.end();
}

// ---- The effects
void Show::animation(Painter &p, float ms)
{
    // Opens, closes, is minimized and comes back, each the way that was chosen
    static const char *keys[] = {"Open", "Close", "Minimize", "Minimize"};
    static const Event events[] = {Event::Open, Event::Close, Event::Minimize, Event::Unminimize};
    const QStringList only = option("_events", QStringList()).toStringList();
    const Window w{QStringLiteral("terminal"), {250, 130, 400, 230}};
    const auto wanted = [&](int i) { return option(keys[i], QStringLiteral("none")).toString() != u"none" && (only.isEmpty() || only.contains(QLatin1String(keys[i]))); };
    if (!m_anim) for (int i = 0; i < 4 && !wanted(m_step); ++i) m_step = (m_step + 1) % 4;
    bool shown = m_step == 1 || m_step == 2; // before it starts
    if (!m_anim) {
        m_time += ms;
        if (m_time > (shown ? 900 : 500)) {
            if (!wanted(m_step)) { put(p, w); return; }
            Scene s; s.w = W; s.h = H; s.window = w.frame; s.picture = w.frame.adjusted(-Edge, -Edge, Edge, Edge); s.event = events[m_step]; s.seed = unsigned(m_turn += 1) * 7919;
            s.icon = m_step < 2 ? QRectF(700, 420, 30, 30) : icon(m_look, 2);
            m_anim = std::make_unique<Animation>(option(keys[m_step], QString()).toString(), s);
            m_time = 0;
            shown = m_step == 1 || m_step == 2;
        }
    }
    if (!m_anim) { if (shown) put(p, w); return; }
    m_time += ms;
    const QString name = option(keys[m_step], QString()).toString();
    const float length = (Animation::names().contains(name) ? Animation::duration(name) : 700) * number("Duration", 100) / 100;
    Drawing d;
    const bool alive = m_anim->step(m_time / length, ms, d);
    const Tex now = p.end(); Glass g = glass(p, w, true, p.blur("show/back", now, blurStrength(number("_blur", 8)))); p.again("show");
    Look look; look.tex = picture(p, w.art); look.glass = &g; look.depth = d.depth; glClear(GL_DEPTH_BUFFER_BIT);
    p.draw(m_view, d.window, look);
    Look dot; dot.round = true; p.draw(m_view, d.dark, dot); dot.add = true; p.draw(m_view, d.light, dot);
    if (!alive) {
        const bool now = m_step == 0 || m_step == 3;
        if (now && d.window.empty()) put(p, w);
        m_anim.reset(); m_time = 0; m_step = (m_step + 1) % 4;
    }
}
void Show::cube(Painter &p, float ms, int w, int h)
{
    static const char *names[] = {"desk/0", "desk/1", "desk/2"};
    m_motion.speed = number("Speed", 2); m_motion.acceleration = number("Acceleration", 4);
    CubeStyle s; s.shape = number("Shape", 0); s.sky = number("Sky", 1); s.zoom = number("Zoom", 40) / 100; s.opacity = number("Opacity", 70) / 100; s.alwaysClear = option("AlwaysTransparent", false).toBool();
    s.caps = option("Caps", true).toBool(); s.reflection = option("Reflection", true).toBool(); s.lift = option("Windows3D", true).toBool(); s.alwaysLift = option("Always3D", false).toBool(); s.space = number("Space", 8) / 100;
    m_time += ms; m_turn += ms;
    // Two switches, then a turn by hand
    if (m_step == 0 && m_time > 700) { m_motion.turnTo((m_motion.desktop() + 1) % 3); m_step = 1; }
    else if (m_step == 1 && m_time > 2300) { m_motion.turnTo((m_motion.desktop() + 1) % 3); m_step = 2; }
    else if (m_step == 2 && m_time > 4000) { m_motion.grab(); m_step = 3; }
    else if (m_step == 3) { const float t = (m_time - 4000) / 3600; m_motion.drag(-ms * 0.22f * std::sin(t * Pi), ms * 0.16f * std::cos(t * 2 * Pi) * (t < 1 ? 1 : 0)); if (t >= 1) { m_motion.release(); m_step = 4; } }
    else if (m_step == 4 && m_time > 9600) { m_step = 0; m_time = 0; }
    m_motion.step(ms);
    std::vector<CubeFace> faces(3);
    for (int i = 0; i < 3; ++i) {
        desktop(p, i, names[i]);
        faces[i].base = p.target(names[i]).tex;
        if (cubeLift(m_motion, s) <= 0) continue;
        // The windows apart from the desktop they float over
        p.begin("room", 2 * W, 2 * H, false); wall(p); bar(p); const Tex bare = p.end();
        p.begin(names[i], 2 * W, 2 * H, false); glDisable(GL_BLEND); p.copy(bare, 2 * W, 2 * H); p.end();
        for (const auto &[a, r] : on(i)) {
            const QRectF all = r.adjusted(-Edge, -Edge, Edge, Edge);
            CubeWindow c; c.tex = picture(p, a); c.place = QRectF(all.x() / W, all.y() / H, all.width() / W, all.height() / H); c.glassy = m_look == u"win7" || a.startsWith(u"terminal"); c.glass = glass(p, {a, r}, false, {});
            faces[i].windows.push_back(c);
        }
        cubeGlass(p, std::string("glass") + char('0' + i), faces[i], blurStrength(number("_blur", 8)));
    }
    p.begin("show", w, h);
    drawCube(p, w, h, faces, m_motion, s, picture(p, QStringLiteral("wall")), picture(p, QStringLiteral("cap")), m_turn / 1000);
}
void Show::switcher(Painter &p, float ms, int w, int h)
{
    m_time += ms;
    const float t = std::fmod(m_time, 5200.f);
    std::vector<SwitchWindow> list;
    const std::pair<const char *, QRectF> all[] = {{"terminal", {430, 250, 400, 230}}, {"photo", {330, 60, 420, 300}}, {"files", {90, 70, 470, 310}}, {"text", {490, 80, 380, 330}}, {"photo2", {110, 250, 300, 210}}};
    wall(p); for (int i = 4; i >= 0; --i) if (t < 300 || t > 5000) put(p, {QString::fromLatin1(all[i].first), all[i].second});
    const float open = part(t, 300, 650) * (1 - part(t, 4650, 5000));
    bar(p);
    Mesh dim; const float a = 0.5f * open; quad(dim, {0, 0, 0, 0, 0, 0, 0, 0, a}, {W, 0, 0, 0, 0, 0, 0, 0, a}, {W, H, 0, 0, 0, 0, 0, 0, a}, {0, H, 0, 0, 0, 0, 0, 0, a}); p.draw(m_view, dim, {});
    if (open <= 0) return;
    const Tex now = p.end(), back = p.blur("show/back", now, blurStrength(8)); p.again("show");
    for (const auto &[n, r] : all) { SwitchWindow o; const QString art = QString::fromLatin1(n); o.tex = picture(p, art); o.frame = r; o.picture = r.adjusted(-Edge, -Edge, Edge, Edge); o.glassy = m_look == u"win7" || art.startsWith(u"terminal"); o.glass = glass(p, {art, r}, true, back); list.push_back(o); }
    const float at = part(t, 1000, 1500) + part(t, 1900, 2400) + part(t, 2800, 3300) - part(t, 3700, 4200) * 3;
    SwitchStyle s; s.kind = Switch(int(number("Style", 0))); s.size = number("Size", 50) / 100; s.reflection = option("Reflection", true).toBool();
    glClear(GL_DEPTH_BUFFER_BIT);
    drawSwitcher(p, W, H, list, at, open, s, {});
    Q_UNUSED(w); Q_UNUSED(h);
}
void Show::expo(Painter &p, float ms, int w, int h)
{
    static const char *names[] = {"desk/0", "desk/1", "desk/2"};
    m_time += ms; const float t = std::fmod(m_time, 5000.f), open = part(t, 500, 1000) * (1 - part(t, 4000, 4500));
    ExpoWall wall; wall.columns = 3; wall.current = t < 3900 ? 0 : 2; 
    for (int i = 0; i < 3; ++i) { if (m_drawn != m_look || !m_step) desktop(p, i, names[i]); wall.desktops.push_back(p.target(names[i]).tex); wall.light.push_back(i == (t < 1700 ? 0 : t < 2700 ? 1 : 2) ? 1.f : number("Dim", 75) / 100); }
    m_step = 1;
    ExpoStyle s; s.curve = number("Curve", 50) / 100; s.reflection = option("Reflection", true).toBool(); s.gap = number("Gap", 10) / 100;
    p.begin("show", w, h);
    drawExpo(p, w, h, wall, open, s);
}
// Compiz's net of 4 x 4 points and springs: spring 8, friction 3, mass 15
void Show::wobbly(Painter &p, float ms)
{
    const Window w{QStringLiteral("terminal"), {280, 160, 400, 230}};
    m_time += ms; const float t = std::fmod(m_time, 4600.f);
    const float way = t < 2600 ? std::sin(t / 2600 * 2 * Pi) * 190 : 0; const QPointF off(way, t < 2600 ? std::sin(t / 2600 * 4 * Pi) * 70 : 0);
    const QRectF f = w.frame.translated(off), r = f.adjusted(-Edge, -Edge, Edge, Edge);
    const auto home = [&](int i) { return QVector2D(r.x() + r.width() * (i % 4) / 3, r.y() + r.height() * (i / 4) / 3); };
    if (m_knots.empty()) for (int i = 0; i < 16; ++i) m_knots.push_back({home(i), {}});
    const float ox = r.width() / 3, oy = r.height() / 3;
    for (float left = std::min(ms, 60.f); left > 0; left -= 15) {
        const float s = std::min(left, 15.f) / 15;
        std::vector<QVector2D> force(16);
        const auto spring = [&](int a, int b, QVector2D o) { const QVector2D d = (m_knots[b].at - m_knots[a].at - o) * 0.5f * 8 * (number("Stiffness", 5) / 5); force[a] += d; force[b] -= d; };
        for (int i = 0; i < 16; ++i) { if (i % 4 < 3) spring(i, i + 1, {ox, 0}); if (i < 12) spring(i, i + 4, {0, oy}); }
        for (int i = 0; i < 16; ++i) {
            if (i == 1) { m_knots[i].at = home(i); m_knots[i].v = {}; continue; } // held here
            m_knots[i].v += (force[i] / 15 - m_knots[i].v * (1 - std::pow(number("Drag", 88) / 100, 1.5f))) * s; m_knots[i].at += m_knots[i].v * s;
        }
    }
    const auto bent = [&](float u, float v) {
        const auto b = [](float t, int i) { const float s = 1 - t; const float c[] = {s * s * s, 3 * t * s * s, 3 * t * t * s, t * t * t}; return c[i]; };
        QVector2D q; for (int i = 0; i < 16; ++i) q += m_knots[i].at * b(u, i % 4) * b(v, i / 4); return q;
    };
    const Tex now = p.end(); Glass g = glass(p, w, true, p.blur("show/back", now, blurStrength(number("_blur", 8)))); p.again("show");
    Mesh m; for (int j = 0; j < 12; ++j) for (int i = 0; i < 16; ++i) { const auto v = [&](int a, int b) { const QVector2D q = bent(a / 16.f, b / 12.f); return V{q.x(), q.y(), 0, a / 16.f, b / 12.f}; }; quad(m, v(i, j), v(i + 1, j), v(i + 1, j + 1), v(i, j + 1)); }
    Look look; look.tex = picture(p, w.art); look.glass = &g; p.draw(m_view, m, look);
    if (t < 2600) pointer(p, f.topLeft() + QPointF(120, 10));
}
void Show::simple(Painter &p, float ms)
{
    m_time += ms;
    const Window a{QStringLiteral("files"), {120, 80, 470, 310}}, b{QStringLiteral("terminal"), {400, 240, 400, 230}};
    const auto loop = [&](float n) { return std::fmod(m_time, n); };
    const auto pose = [](QPointF c, float s, float dx = 0, float dy = 0, float alpha = 1) { Pose q; q.m.translate(c.x() + dx, c.y() + dy); q.m.scale(s); q.m.translate(-c.x(), -c.y()); q.opacity = alpha; return q; };
    const auto shade = [&](const QRectF &r, float alpha, float l = 0) { Mesh m; const float x = r.x(), y = r.y(), x2 = r.right(), y2 = r.bottom(); quad(m, {x, y, 0, 0, 0, l, l, l, alpha}, {x2, y, 0, 0, 0, l, l, l, alpha}, {x2, y2, 0, 0, 0, l, l, l, alpha}, {x, y2, 0, 0, 0, l, l, l, alpha}); p.draw(m_view, m, {}); };
    const QString &e = m_what;
    if (e == u"dodge") {
        const float t = loop(3000), s = t < 1500 ? std::clamp((t - 700) / 480, 0.f, 1.f) : std::clamp((t - 2200) / 480, 0.f, 1.f);
        const bool first = t < 1500; const Window &front = first ? a : b, &back = first ? b : a;
        const float way = std::sin(s * Pi) * (first ? 1 : -1) * 215;
        const bool swapped = s >= 0.5f;
        if (swapped) { put(p, back, pose({}, 1, way)); put(p, front); } else { put(p, front); put(p, back, pose({}, 1, way)); }
    } else if (e == u"water" || e == u"rain") {
        put(p, a); put(p, b); bar(p);
        const Tex scene = p.end();
        const float t = loop(5000);
        if (e == u"water") {
            const QPointF at(0.5 + 0.34 * std::cos(t / 5000 * 2 * Pi), 0.5 + 0.3 * std::sin(t / 5000 * 4 * Pi));
            if (!m_last.isNull() && t < 3600) m_water.line(m_last, at);
            m_last = at;
        } else m_rain.step(W, H, ms, number("Rain", 50) / 50, &m_water);
        m_water.step(p, W, H, ms);
        p.begin("show2", 2 * W, 2 * H); m_water.draw(p, scene, 2 * W, 2 * H, number("Strength", 50) / 50); const Tex wet = p.end();
        p.again("show"); glDisable(GL_BLEND); GLint v[4]; glGetIntegerv(GL_VIEWPORT, v); p.copy(wet, v[2], v[3]);
        if (e == u"rain") m_rain.draw(p, W, H); else pointer(p, QPointF(m_last.x() * W, m_last.y() * H));
        return;
    } else if (e == u"snow") {
        const bool over = option("SnowInFront", false).toBool();
        m_snow.step(W, H, ms, number("Flakes", 1500) / 3, number("FlakeSize", 10) * 1.3f, number("SnowSpeed", 100) / 100);
        if (!over) m_snow.draw(p, W, H);
        put(p, a); put(p, b); bar(p); if (over) m_snow.draw(p, W, H); return;
    } else if (e == u"fire") {
        put(p, a); bar(p);
        const float t = loop(4200); const QPointF at(W * (0.5 + 0.36 * std::sin(t / 3000 * 2 * Pi)), H * (0.5 + 0.28 * std::sin(t / 3000 * 4 * Pi)));
        if (t < 3000) { if (t > ms) m_fire.line(m_last, at); } else m_fire.clear();
        m_last = at; m_fire.background = number("FireDim", 0);
        m_fire.step(H, ms, number("FireSize", 15), option("Mystical", false).toBool()); m_fire.draw(p, W, H); if (t < 3000) pointer(p, at); return;
    } else if (e == u"reflection") {
        put(p, a); const float dx = std::sin(m_time / 1300) * 90; Window c = b; c.frame.translate(dx, 0); put(p, c);
        for (const Window &w : {a, c}) {
            const float high = option("WholeWindow", false).toBool() ? w.frame.height() : m_look == u"win7" ? 28 : 24, l = number("Strength", 40) / 100; Mesh m;
            for (int k = -2; k < 9; ++k) { const float x0 = k * 130 + 20, wide = 44 + 14 * (k & 1), x1 = std::max<float>(x0, w.frame.x() + 3), x2 = std::min<float>(x0 + wide, w.frame.right() - 3); if (x2 <= x1) continue; const float y = w.frame.y() + 1, lean = high * 0.5f; quad(m, {x1 + lean, y, 0, 0, 0, l, l, l, 1}, {std::min<float>(x2 + lean, w.frame.right() - 3), y, 0, 0, 0, l, l, l, 1}, {x2, y + high, 0, 0, 0, l * 0.3f, l * 0.3f, l * 0.3f, 1}, {x1, y + high, 0, 0, 0, l * 0.3f, l * 0.3f, l * 0.3f, 1}); }
            Look look; look.add = true; p.draw(m_view, m, look);
        }
    } else if (e == u"motionblur") {
        put(p, a);
        const float s = number("Strength", 50) / 100; const auto at = [&](float t) { return std::sin(t / 700) * 230 - 80; };
        const int n = 10; for (int k = n; k >= 0; --k) { const float alpha = k ? 0.32f * s * (1 - float(k) / n) : 1; put(p, b, pose({}, 1, at(m_time - k * 13), 0, alpha), k); }
    } else if (e == u"freewins") {
        put(p, a); const float t = loop(6000) / 6000 * 2 * Pi; const QPointF c = b.frame.center(); Pose q; q.m.translate(c.x() - 60, c.y() - 40); q.m.rotate(std::sin(t) * 48, 0, 1, 0); q.m.rotate(std::sin(t * 2) * 22, 1, 0, 0); q.m.rotate(std::sin(t) * 10, 0, 0, 1); q.m.scale(1 + 0.15f * std::sin(t * 2)); q.m.translate(-c.x(), -c.y()); put(p, b, q);
    } else if (e == u"group") {
        const float t = loop(5000), join = part(t, 700, 1300) * (1 - part(t, 4300, 4800)); const int tab = t < 2600 ? 0 : 1;
        const Window parts[] = {{QStringLiteral("text"), {60, 130, 380, 330}}, {QStringLiteral("photo"), {500, 145, 420, 300}}};
        for (int k = 0; k < 2; ++k) { const int i = tab ? k : 1 - k; const QPointF c = parts[i].frame.center(); put(p, parts[i], pose(c, 1, (480 - c.x()) * join, (310 - c.y()) * join, i == tab ? 1 : 1 - join)); }
        if (join > 0) { shade(QRectF(376, 104 - 60 * join, 208, 62), 0.6f * join); for (int i = 0; i < 2; ++i) { const float s = 0.13f; Pose q = pose(parts[i].frame.center(), s, 428 + i * 104 - parts[i].frame.center().x(), 135 - 60 * join - parts[i].frame.center().y(), join); q.light = i == tab ? 1 : 0.55f; put(p, parts[i], q, true); } }
    } else if (e == u"slide" || e == u"fadedesktop") {
        static const char *names[] = {"desk/0", "desk/1"}; const float t = loop(3200), s = part(t, 700, 1200) - part(t, 2300, 2800);
        p.end(); for (int i = 0; i < 2; ++i) desktop(p, i, names[i]); p.again("show");
        if (e == u"slide") { full(p, m_view, p.target(names[0]).tex, -s * W); full(p, m_view, p.target(names[1]).tex, (1 - s) * W); } else { full(p, m_view, p.target(names[0]).tex); full(p, m_view, p.target(names[1]).tex, 0, s); }
        return;
    } else if (e == u"magiclamp" || e == u"squash") {
        put(p, a); const float t = loop(3000); const float s = t < 1500 ? std::clamp((t - 600) / 350, 0.f, 1.f) : 1 - std::clamp((t - 2100) / 350, 0.f, 1.f);
        if (e == u"magiclamp") { if (s <= 0) put(p, b); else if (s < 1) { Scene c; c.w = W; c.h = H; c.window = b.frame; c.picture = b.frame.adjusted(-Edge, -Edge, Edge, Edge); c.icon = icon(m_look, 3); c.event = Event::Minimize; Drawing d; Animation(e, c).step(s, ms, d); Look look; look.tex = picture(p, b.art); p.draw(m_view, d.window, look); } }
        else if (s < 1) { const QPointF c = b.frame.center(), i = icon(m_look, 3).center(); put(p, b, pose(c, mix(1, 0.1f, s), (i.x() - c.x()) * s, (i.y() - c.y()) * s, 1 - s)); }
    } else if (e == u"scale" || e == u"glide" || e == u"fade" || e == u"sheet" || e == u"fallapart") {
        put(p, a); const float t = loop(2800), s = part(t, 400, 700) * (1 - part(t, 1700, e == u"fallapart" ? 2400 : 2000)); const QPointF c = b.frame.center();
        if (e == u"fallapart" && t > 1700) { Mesh m; const float f = std::clamp((t - 1700) / 900, 0.f, 1.f); const QRectF r = b.frame; for (int j = 0; j < 6; ++j) for (int i = 0; i < 10; ++i) { const float w = r.width() / 10, h = r.height() / 6, dx = std::sin(i * 7.1f + j * 3) * 160 * f, dy = std::cos(i * 3.7f + j * 5) * 160 * f, x = r.x() + i * w, y = r.y() + j * h, turn = std::sin(i + j * 9.f) * 3 * f; const auto v = [&](float px, float py) { const float ax = px - x - w / 2, ay = py - y - h / 2; V q{x + w / 2 + dx + ax * std::cos(turn) - ay * std::sin(turn), y + h / 2 + dy + ax * std::sin(turn) + ay * std::cos(turn), 0, float((px - r.x() + Edge) / (r.width() + 2 * Edge)), float((py - r.y() + Edge) / (r.height() + 2 * Edge))}; q.a = 1 - f; return q; }; quad(m, v(x, y), v(x + w, y), v(x + w, y + h), v(x, y + h)); } Look look; look.tex = picture(p, b.art); p.draw(m_view, m, look); }
        else if (s > 0) { Pose q = pose(c, e == u"scale" ? mix(0.8f, 1, s) : 1, 0, 0, s); if (e == u"glide" || e == u"sheet") { q.m = QMatrix4x4(); q.m.translate(c.x(), c.y(), -(1 - s) * 250); q.m.rotate((1 - s) * (e == u"sheet" ? -60 : 40), 1, 0, 0); q.m.translate(-c.x(), -c.y()); } put(p, b, q); }
    } else if (e == u"diminactive") {
        const bool first = loop(2800) < 1400; const float s = smooth(std::fmod(m_time, 1400.f) / 300); Pose off, on_; off.light = mix(1, 0.75f, s); on_.light = mix(0.75f, 1, s);
        if (first) { put(p, b, off); put(p, a, on_); } else { put(p, a, off); put(p, b, on_); }
    } else if (e == u"translucency") {
        put(p, a); const float t = loop(3200), s = part(t, 500, 700) * (1 - part(t, 2400, 2600)); Window c = b; c.art = QStringLiteral("photo2"); c.frame = QRectF(430, 230, 300, 210); put(p, c, pose({}, 1, std::sin(t / 500) * 110 * s, 0, mix(1, 0.8f, s)), true);
    } else if (e == u"overview") {
        const float s = part(loop(3600), 600, 950) * (1 - part(loop(3600), 2700, 3050)); shade({0, 0, W, H}, 0.45f * s);
        const QPointF ca = a.frame.center(), cb = b.frame.center(); put(p, a, pose(ca, mix(1, 0.85f, s), (260 - ca.x()) * s, (300 - ca.y()) * s)); put(p, b, pose(cb, mix(1, 0.95f, s), (710 - cb.x()) * s, (300 - cb.y()) * s));
    } else if (e == u"mouseclick" || e == u"trackmouse" || e == u"shakecursor") {
        put(p, a); put(p, b); bar(p); const float t = loop(1800); const QPointF at(480 + (e == u"shakecursor" && t < 900 ? std::sin(t / 40) * 60 : 0), 250); Mesh m;
        const auto ring = [&](float r, float wide, QVector3D c, float alpha, float from = 0, float to = 2 * Pi) { for (int k = 0; k < 48; ++k) { const float x = mix(from, to, k / 48.f), y = mix(from, to, (k + 1) / 48.f); const auto v = [&](float g, float q) { return V{float(at.x()) + std::cos(g) * q, float(at.y()) + std::sin(g) * q, 0, 0, 0, c.x(), c.y(), c.z(), alpha}; }; quad(m, v(x, r + wide), v(y, r + wide), v(y, r), v(x, r)); } };
        if (e == u"mouseclick") for (int k = 0; k < 3; ++k) { const float s = std::clamp((t - 200 - k * 110) / 700, 0.f, 1.f); if (s > 0 && s < 1) ring(s * 60, 3, {0.95f, 0.2f, 0.2f}, 1 - s); }
        else if (e == u"trackmouse") for (int k = 0; k < 2; ++k) for (int j = 0; j < 3; ++j) { const float g = m_time / 300 * (k ? -1 : 1) + j * 2 * Pi / 3; ring(28 + k * 14, 6, {0.25f, 0.6f, 1}, 0.85f, g, g + 1.2f); }
        p.draw(m_view, m, {}); if (e == u"shakecursor") { const float s = 1 + 3 * part(t, 100, 700) * (1 - part(t, 1000, 1500)); QMatrix4x4 keep = m_view; m_view.translate(at.x(), at.y()); m_view.scale(s); m_view.translate(-at.x(), -at.y()); pointer(p, at); m_view = keep; } else pointer(p, at); return;
    } else if (e == u"zoom") {
        const float s = 1 + 0.9f * part(loop(4000), 500, 1200) * (1 - part(loop(4000), 2900, 3600)); const QMatrix4x4 keep = m_view; m_view.translate(W / 2 * (1 - s) - 40 * (s - 1), H / 2 * (1 - s)); m_view.scale(s, s, 1); wall(p); put(p, a); put(p, b); bar(p); m_view = keep; return;
    } else if (e == u"blur") {
        put(p, a); Window c = b; c.frame.translate(std::sin(m_time / 1500) * 130 - 60, 0); put(p, c, {}, number("_blur", 8) <= 0);
    } else { put(p, a); put(p, b); }
    bar(p);
}
void Show::frame(Painter &p, int w, int h, float ms)
{
    if (!p.ok() || w < 2 || h < 2) return;
    ms = std::min(ms, 100.f);
    p.enter();
    art(p);
    m_view = pixelView(W, H);
    if (m_what == u"cube") cube(p, ms, w, h);
    else if (m_what == u"expo") expo(p, ms, w, h);
    else {
        p.begin("show", w, h);
        wall(p);
        if (m_what == u"animations") { put(p, {QStringLiteral("files"), {60, 60, 470, 310}}); animation(p, ms); bar(p); }
        else if (m_what == u"wobbly") { put(p, {QStringLiteral("files"), {60, 60, 470, 310}}); wobbly(p, ms); bar(p); }
        else if (m_what == u"switcher") switcher(p, ms, w, h);
        else simple(p, ms);
    }
    const Tex all = p.end();
    p.leave();
    p.enter(); glDisable(GL_BLEND); p.copy(all, w, h); p.leave();
}
}
