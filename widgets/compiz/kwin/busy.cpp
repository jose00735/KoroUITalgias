// SPDX-License-Identifier: GPL-2.0-or-later
#include "busy.h"

#include "window.h"

#include <KConfigGroup>
#include <KDesktopFile>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QRegularExpression>
#include <QStandardPaths>
#include <memory>

namespace KWin
{
static void call(QObject *context, const QString &service, const QString &path, const QString &interface, const QString &method, const QVariantList &args, const std::function<void(const QDBusMessage &)> &then)
{
    QDBusMessage m = QDBusMessage::createMethodCall(service, path, interface, method);
    m.setArguments(args);
    m.setAutoStartService(false);
    auto w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m, 1500), context);
    QObject::connect(w, &QDBusPendingCallWatcher::finished, context, [then](QDBusPendingCallWatcher *w) { w->deleteLater(); then(w->reply()); });
}
static bool ok(const QDBusMessage &m) { return m.type() == QDBusMessage::ReplyMessage && !m.arguments().isEmpty(); }

Busy::Busy(QObject *parent)
    : QObject(parent)
{
    const auto watch = [this](EffectWindow *w) { connect(w, &EffectWindow::windowDamaged, this, [this](EffectWindow *w) { if (m_counting) ++m_changes[w]; }); };
    connect(effects, &EffectsHandler::windowAdded, this, watch);
    connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) { m_changes.remove(w); });
    for (EffectWindow *w : effects->stackingOrder()) watch(w);
}
// The categories of the program's entry in the menu
QStringList Busy::kinds(const QString &program) const
{
    if (const auto i = m_kinds.constFind(program); i != m_kinds.constEnd()) return *i;
    QStringList found;
    for (const QString &name : {program, program.toLower()}) {
        const QString file = name.isEmpty() || name.contains(QLatin1Char('/')) ? QString() : QStandardPaths::locate(QStandardPaths::ApplicationsLocation, name + QLatin1String(".desktop"));
        if (file.isEmpty()) continue;
        found = KDesktopFile(file).desktopGroup().readXdgListEntry("Categories");
        break;
    }
    return *m_kinds.insert(program, found);
}
Busy::Answer Busy::windows() const
{
    // These call themselves games, but only start them
    static const QStringList shops{QStringLiteral("steam"), QStringLiteral("steamwebhelper"), QStringLiteral("net.lutris.lutris"), QStringLiteral("lutris"), QStringLiteral("heroic"), QStringLiteral("com.heroicgameslauncher.hgl")};
    static const QStringList never{QStringLiteral("TerminalEmulator"), QStringLiteral("System"), QStringLiteral("Settings"), QStringLiteral("Monitor")};
    const double seconds = std::max(0.5, m_time.elapsed() / 1000.0);
    const double screen = double(effects->virtualScreenSize().width()) * effects->virtualScreenSize().height();
    Answer all = No;
    for (EffectWindow *w : effects->stackingOrder()) {
        if (w->isDeleted() || !w->window() || !(w->isNormalWindow() || w->isDialog()) || !shownOn(w, effects->currentDesktop())) continue;
        const QString cls = w->windowClass().section(QLatin1Char(' '), -1), app = w->window()->desktopFileName().isEmpty() ? cls : w->window()->desktopFileName();
        const bool moves = m_changes.value(w) / seconds >= 15, large = w->width() * w->height() >= screen * 0.04;
        const QStringList is = kinds(app);
        const bool shop = shops.contains(app.toLower()) || shops.contains(cls.toLower());
        const bool game = !shop && (is.contains(QLatin1String("Game")) || cls.startsWith(QLatin1String("steam_app_")) || cls.startsWith(QLatin1String("gamescope")) || app.startsWith(QLatin1String("steam_app_")));
        // One that stands still in the background is not being played
        if (game && (moves || w == effects->activeWindow())) return Yes;
        if (!moves || !large || std::ranges::any_of(never, [&](const QString &k) { return is.contains(k); })) continue;
        if (is.contains(QLatin1String("Audio")) && !is.contains(QLatin1String("Video"))) continue; // dancing bars of a music player
        all = Maybe;
    }
    return all;
}
void Busy::players(const std::function<void(bool)> &tell)
{
    const QString bus = QStringLiteral("org.freedesktop.DBus"), props = QStringLiteral("org.freedesktop.DBus.Properties"), getAll = QStringLiteral("GetAll");
    call(this, bus, QStringLiteral("/org/freedesktop/DBus"), bus, QStringLiteral("ListNames"), {}, [=, this](const QDBusMessage &names) {
        struct Sum { int left = 1; bool any = false; };
        auto sum = std::make_shared<Sum>();
        const auto done = [sum, tell](bool yes) { sum->any |= yes; if (--sum->left == 0) tell(sum->any); };
        const QString mpris = QStringLiteral("org.mpris.MediaPlayer2"), mode = QStringLiteral("com.feralinteractive.GameMode");
        for (const QString &name : ok(names) ? names.arguments().first().toStringList() : QStringList()) {
            if (name == mode) {
                ++sum->left;
                call(this, mode, QStringLiteral("/com/feralinteractive/GameMode"), props, QStringLiteral("Get"), {mode, QStringLiteral("ClientCount")}, [done](const QDBusMessage &m) { done(ok(m) && m.arguments().first().value<QDBusVariant>().variant().toInt() > 0); });
            }
            // What the phone plays is on the phone
            if (!name.startsWith(mpris + QLatin1Char('.')) || name.contains(QLatin1String("kdeconnect"))) continue;
            ++sum->left;
            call(this, name, QStringLiteral("/org/mpris/MediaPlayer2"), props, getAll, {mpris + QLatin1String(".Player")}, [=, this](const QDBusMessage &m) {
                const QVariantMap now = ok(m) ? qdbus_cast<QVariantMap>(m.arguments().first()) : QVariantMap();
                if (now.value(QStringLiteral("PlaybackStatus")).toString() != QLatin1String("Playing")) return done(false);
                static const QRegularExpression music(QStringLiteral("\\.(mp3|flac|ogg|oga|opus|m4a|aac|wav|wma|ape|mka|mid|m3u)$"), QRegularExpression::CaseInsensitiveOption);
                static const QRegularExpression film(QStringLiteral("\\.(mp4|mkv|webm|avi|mov|m4v|mpg|mpeg|ts|wmv|flv|ogv|3gp|vob|iso)$"), QRegularExpression::CaseInsensitiveOption);
                const QString url = qdbus_cast<QVariantMap>(now.value(QStringLiteral("Metadata"))).value(QStringLiteral("xesam:url")).toString();
                if (url.contains(film)) return done(true);
                if (url.contains(music)) return done(false);
                call(this, name, QStringLiteral("/org/mpris/MediaPlayer2"), props, getAll, {mpris}, [=, this](const QDBusMessage &m) {
                    QString app = ok(m) ? qdbus_cast<QVariantMap>(m.arguments().first()).value(QStringLiteral("DesktopEntry")).toString() : QString();
                    if (app.isEmpty()) app = name.section(QLatin1Char('.'), 3, 3);
                    const QStringList is = kinds(app);
                    done(is.contains(QLatin1String("Video")) || is.contains(QLatin1String("WebBrowser")));
                });
            });
        }
        done(false);
    });
}
void Busy::look(const std::function<void(Answer)> &tell)
{
    const int round = ++m_round;
    m_changes.clear(); m_time.start(); m_counting = true;
    QTimer::singleShot(3000, this, [this, round, tell] {
        if (round != m_round) return;
        const Answer seen = windows();
        m_counting = false;
        if (seen == Yes) return tell(Yes);
        players([this, round, tell, seen](bool plays) { if (round == m_round) tell(plays ? Yes : seen); });
    });
}
void Busy::hold(bool on)
{
    if (on == m_holding) return;
    m_holding = on;
    const QString saver = QStringLiteral("org.freedesktop.ScreenSaver"), path = QStringLiteral("/ScreenSaver");
    if (on) call(this, saver, path, saver, QStringLiteral("Inhibit"), {QStringLiteral("KoroUITalgias"), QStringLiteral("A film or a game")}, [=, this](const QDBusMessage &m) {
        const uint cookie = ok(m) ? m.arguments().first().toUInt() : 0;
        if (m_holding) m_cookie = cookie; else if (cookie) call(this, saver, path, saver, QStringLiteral("UnInhibit"), {cookie}, [](const QDBusMessage &) {}); // over before the answer came
    });
    else if (const uint cookie = std::exchange(m_cookie, 0)) call(this, saver, path, saver, QStringLiteral("UnInhibit"), {cookie}, [](const QDBusMessage &) {});
}
}
#include "moc_busy.cpp"
