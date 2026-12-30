// Compiz Fusion's Shift Switcher (Cover and Flip) and Ring Switcher, played with KWin's own Alt+Tab
// SPDX-License-Identifier: GPL-2.0-or-later
#include "../core/switcher.h"
#include "stage.h"

#include <QIcon>
#include <QPainter>
#include <QPainterPath>
#include <QTimer>
#include <cmath>

namespace KWin
{
class KorouiSwitcher : public FullEffect
{
    Q_OBJECT
public:
    KorouiSwitcher()
    {
        reconfigure(ReconfigureAll);
        m_stage.warm();
        connect(effects, &EffectsHandler::tabBoxAdded, this, [this](int) {
            if (m_showing || effects->currentTabBoxWindowList().size() < 1 || !start(true)) return;
            effects->refTabBox(); // KWin's own switcher stays away
            m_showing = m_tab = true;
            m_at = -1;
            update();
        });
        connect(effects, &EffectsHandler::tabBoxUpdated, this, [this] { if (m_tab) update(); });
        connect(effects, &EffectsHandler::tabBoxClosed, this, [this] { if (m_tab) { m_tab = false; effects->unrefTabBox(); hide(); } });
        connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { m_list.removeAll(w); });
    }
    static bool supported() { return effects->isOpenGLCompositing() && effects->animationsSupported(); }
    void reconfigure(ReconfigureFlags f) override
    {
        const KConfigGroup c = effectConfig("koroui_switcher");
        FullEffect::reconfigure(f);
        m_style.kind = Koro::Switch(std::clamp(c.readEntry("Style", 0), 0, 2));
        m_style.size = std::clamp(c.readEntry("Size", 50), 20, 80) / 100.f;
        m_style.reflection = c.readEntry("Reflection", true);
        m_dim = c.readEntry("Dim", 50) / 100.f;
        m_title = c.readEntry("Title", true);
    }

public Q_SLOTS:
    void tryOut(const QString &)
    {
        QList<EffectWindow *> list;
        for (EffectWindow *w : effects->stackingOrder()) if ((w->isNormalWindow() || w->isDialog()) && !w->isDeleted() && !w->isSkipSwitcher() && w->isOnCurrentDesktop()) list.prepend(w);
        if (list.isEmpty() || m_showing || !start(true)) return;
        m_showing = true; m_at = -1;
        set(list, 0);
        for (int k = 1; k <= list.size() && k < 6; ++k) QTimer::singleShot(300 + k * 600, this, [this, k] { if (m_showing && !m_tab && !m_list.isEmpty()) set(m_list, k % m_list.size()); });
        QTimer::singleShot(300 + 600 * std::min<int>(6, list.size() + 1), this, [this] { if (!m_tab) hide(); });
    }

protected:
    bool step(float ms) override
    {
        m_open = std::clamp(m_open + (m_showing ? ms : -ms) / 220, 0.f, 1.f);
        const float n = std::max<int>(1, m_list.size());
        float d = std::fmod(m_index - m_at + 1.5f * n, n) - n / 2; // the short way round
        if (std::abs(d) < 0.002f) m_at = m_index; else m_at += d * (1 - std::exp(-ms / 75));
        m_at = std::fmod(m_at + n, n);
        return m_showing || m_open > 0;
    }
    void stopped() override { m_showing = false; m_open = 0; m_list.clear(); m_last = nullptr; }
    void draw(const RenderTarget &target, const RenderViewport &viewport, LogicalOutput *screen) override
    {
        const qreal scale = viewport.scale();
        VirtualDesktop *now = effects->currentDesktop(screen);
        const bool here = screen == m_screen;
        const Tex base = desktop("base", now, screen, scale, [&](EffectWindow *w) { return shownOn(w, now) && !(here && m_list.contains(w)); }, false);
        if (!here) { m_stage.present(target, viewport, base, false); return; }
        const RectF area(screen->geometry());
        std::vector<Koro::SwitchWindow> list;
        for (EffectWindow *w : m_list) {
            Koro::SwitchWindow one;
            const RectF f = w->frameGeometry(), r = pictureOf(w);
            one.frame = QRectF((f.x() - area.x()) * scale, (f.y() - area.y()) * scale, f.width() * scale, f.height() * scale);
            one.picture = QRectF((r.x() - area.x()) * scale, (r.y() - area.y()) * scale, r.width() * scale, r.height() * scale);
            one.tex = m_stage.window(w, scale);
            one.minimized = !shownOn(w, now);
            one.glassy = m_stage.glass(w, scale, one.glass);
            list.push_back(one);
        }
        Koro::Painter &p = m_stage.paint();
        const int w = base.w, h = base.h;
        const float e = m_open * m_open * (3 - 2 * m_open);
        p.enter();
        if (m_title && m_last != m_list.value(m_index)) { m_last = m_list.value(m_index); if (m_last) p.upload("title", title(m_last, scale), false); }
        const Tex soft = p.blur("soft", base, m_stage.strength());
        for (auto &one : list) { one.glass.back = soft; one.glass.screen = true; }
        p.begin("stage", w, h);
        glDisable(GL_BLEND); p.copy(base, w, h); glEnable(GL_BLEND);
        const float a = m_dim * e;
        Koro::Mesh shade; Koro::quad(shade, {0, 0, 0, 0, 0, 0, 0, 0, a}, {float(w), 0, 0, 0, 0, 0, 0, 0, a}, {float(w), float(h), 0, 0, 0, 0, 0, 0, a}, {0, float(h), 0, 0, 0, 0, 0, 0, a});
        p.draw(Koro::pixelView(w, h), shade, {});
        if (e <= 0) std::reverse(list.begin(), list.end());
        Koro::drawSwitcher(p, w, h, list, m_at, e, m_style, m_title ? p.uploaded("title") : Tex{});
        const Tex all = p.end();
        p.leave();
        m_stage.present(target, viewport, all, false);
    }

private:
    void hide() { m_showing = false; effects->addRepaintFull(); }
    void update()
    {
        const auto list = effects->currentTabBoxWindowList();
        set(list, std::max<int>(0, list.indexOf(effects->currentTabBoxWindow())));
    }
    void set(const QList<EffectWindow *> &list, int index)
    {
        m_list = list; m_index = index;
        if (m_at < 0) { m_at = 0; m_screen = effects->activeScreen(); m_last = nullptr; }
        effects->addRepaintFull();
    }
    static QImage title(EffectWindow *w, qreal scale)
    {
        QFont font; font.setPixelSize(19); font.setBold(true);
        const QString text = QFontMetrics(font).elidedText(w->caption(), Qt::ElideMiddle, 620);
        const QSize size(QFontMetrics(font).horizontalAdvance(text) + 76, 48);
        QImage i(size * scale, QImage::Format_ARGB32_Premultiplied); i.setDevicePixelRatio(scale); i.fill(Qt::transparent);
        QPainter q(&i); q.setRenderHint(QPainter::Antialiasing);
        q.setPen(QPen(QColor(255, 255, 255, 60), 1)); q.setBrush(QColor(0, 0, 0, 165)); q.drawRoundedRect(QRectF(0.5, 0.5, size.width() - 1, size.height() - 1), 12, 12);
        w->icon().paint(&q, QRect(14, 9, 30, 30));
        q.setFont(font); q.setPen(Qt::white); q.drawText(QRect(54, 0, size.width() - 60, size.height()), Qt::AlignVCenter | Qt::AlignLeft, text);
        return i;
    }
    Koro::SwitchStyle m_style;
    QList<EffectWindow *> m_list;
    EffectWindow *m_last = nullptr;
    LogicalOutput *m_screen = nullptr;
    int m_index = 0;
    float m_at = 0, m_open = 0, m_dim = 0.5f;
    bool m_showing = false, m_tab = false, m_title = true;
};
KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(KorouiSwitcher, "switcher.json", return KorouiSwitcher::supported();, return false;)
}
#include "switcher_effect.moc"
