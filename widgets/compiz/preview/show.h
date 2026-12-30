// A small desktop that plays one effect over and over, with the very code the effects in KWin are made of.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "../core/cube.h"
#include "../core/elements.h"
#include "../core/switcher.h"
#include <QVariantMap>

namespace Koro
{
struct ShowWindow { QString art; QRectF frame; float opacity = 1; };
struct ShowPose { QMatrix4x4 m; float opacity = 1, light = 1; };
class Show
{
public:
    // what: the effect's name in effects.json; look: mac, mac-dark or win7
    void set(const QString &what, const QVariantMap &options, const QString &look);
    // Draws into the framebuffer that is bound, w x h pixels
    void frame(Painter &p, int w, int h, float ms);
    void restart() { m_time = 0; m_turn = 0; m_anim.reset(); m_step = 0; }

private:
    using Window = ShowWindow; using Pose = ShowPose;
    void art(Painter &p);
    Tex picture(Painter &p, const QString &name) const { return p.uploaded("art/" + name.toStdString()); }
    Glass glass(Painter &p, const Window &w, bool screen, Tex back) const;
    void put(Painter &p, const Window &w, const Pose &pose = {}, bool solid = false);
    void wall(Painter &p);
    void bar(Painter &p);
    void pointer(Painter &p, QPointF at);
    void desktop(Painter &p, int number, const char *into);
    QVariant option(const char *key, const QVariant &other) const { return m_options.value(QLatin1String(key), other); }
    float number(const char *key, float other) const { return option(key, other).toFloat(); }
    void animation(Painter &p, float ms);
    void cube(Painter &p, float ms, int w, int h);
    void switcher(Painter &p, float ms, int w, int h);
    void expo(Painter &p, float ms, int w, int h);
    void wobbly(Painter &p, float ms);
    void simple(Painter &p, float ms);

    QString m_what, m_look = QStringLiteral("mac"), m_drawn;
    QVariantMap m_options;
    QMatrix4x4 m_view;
    std::string m_stage = "show"; // the picture that is being drawn
    float m_time = 0, m_turn = 0;
    int m_step = 0;
    std::unique_ptr<Animation> m_anim;
    CubeMotion m_motion;
    Water m_water; Snow m_snow; Rain m_rain; Fire m_fire;
    QPointF m_last;
    struct Knot { QVector2D at, v; };
    std::vector<Knot> m_knots;
};
}
