// Is a film running, or a game? Then no screen saver.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "stage.h"

#include <QElapsedTimer>
#include <QHash>

namespace KWin
{
class Busy : public QObject
{
    Q_OBJECT
public:
    enum Answer {
        No,
        Maybe, // something moves all the time, like a film without sound on a web page
        Yes,   // a player says that it plays, or a game is there
    };
    explicit Busy(QObject *parent);
    // Counts for a moment how often the windows change, and asks the players; then "tell"
    void look(const std::function<void(Answer)> &tell);
    void cancel() { ++m_round; m_counting = false; }
    // Keeps Plasma from locking and from switching the screen off
    void hold(bool on);

private:
    Answer windows() const;
    void players(const std::function<void(bool)> &tell);
    QStringList kinds(const QString &program) const;
    QHash<EffectWindow *, int> m_changes;
    mutable QHash<QString, QStringList> m_kinds;
    QElapsedTimer m_time;
    bool m_counting = false, m_holding = false;
    uint m_cookie = 0;
    int m_round = 0;
};
}
