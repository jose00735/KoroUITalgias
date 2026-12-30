// Cupertino Surf: makes VLC's window look like QuickTime Player of 2013.
// The picture fills the window. The black title strip and the floating glass panel with the controls lie on top of it
// and only show while the pointer is over the window.
#ifndef CUPERTINO_QUICKTIME_HPP
#define CUPERTINO_QUICKTIME_HPP
#ifdef HAVE_CONFIG_H
# include "config.h"
#endif
#include "qt.hpp"
#include <QAbstractButton>
#include <QAbstractNativeEventFilter>
#include <QElapsedTimer>
#include <QPointer>
#include <QTimer>
#include <QWidget>
#include <functional>

class MainInterface;
class QuickTimeGroove;

class QuickTimePanel : public QWidget
{
    Q_OBJECT
public:
    QuickTimePanel( intf_thread_t *, QWidget *window );
    void place();
    bool dragging() const;
protected:
    void paintEvent( QPaintEvent * ) Q_DECL_OVERRIDE;
    void resizeEvent( QResizeEvent * ) Q_DECL_OVERRIDE;
    void showEvent( QShowEvent * ) Q_DECL_OVERRIDE;
    void mousePressEvent( QMouseEvent * ) Q_DECL_OVERRIDE;
    void mouseMoveEvent( QMouseEvent * ) Q_DECL_OVERRIDE;
    void mouseReleaseEvent( QMouseEvent * ) Q_DECL_OVERRIDE;
private:
    void glass();
    intf_thread_t *p_intf;
    QuickTimeGroove *seek, *volume;
    QString elapsed, remaining;
    QPoint grab;
    QPointF offset;      // where the middle of the panel is in the window, from 0 to 1
    bool moving;
};

class QuickTimeStrip : public QWidget
{
    Q_OBJECT
public:
    QuickTimeStrip( QWidget *window );
protected:
    void paintEvent( QPaintEvent * ) Q_DECL_OVERRIDE;
    void mousePressEvent( QMouseEvent * ) Q_DECL_OVERRIDE;
    void mouseMoveEvent( QMouseEvent * ) Q_DECL_OVERRIDE;
    void mouseDoubleClickEvent( QMouseEvent * ) Q_DECL_OVERRIDE;
private:
    QWidget *host;
    QPoint grab;
};

/// Where the window can be taken by its edges, also over the video
class QuickTimeEdges : public QAbstractNativeEventFilter
{
public:
    QuickTimeEdges( QWidget *window );
    ~QuickTimeEdges();
    void place();
    bool nativeEventFilter( const QByteArray &, void *, qintptr * ) Q_DECL_OVERRIDE;
    bool dragging() const { return held >= 0; }
    bool video;
    unsigned long title; // the title strip's X window, kept above the video
private:
    void pull();
    QWidget *host;
    int held;            // the strip being dragged, or -1
    QPoint from, to;
    QRect before;
    QTimer soon;
    struct _XDisplay *display;
    unsigned long strips[8];
};

class QuickTime : public QObject
{
    Q_OBJECT
public:
    /// With this theme, on X11 or Xwayland (where a window may place its panel)
    static bool wanted();
    QuickTime( intf_thread_t *, MainInterface * );
protected:
    bool eventFilter( QObject *, QEvent * ) Q_DECL_OVERRIDE;
private:
    void follow();
    void shape();
    intf_thread_t *p_intf;
    MainInterface *window;
    QWidget *middle;
    QuickTimeEdges edges;
    QuickTimeStrip *strip;
    QuickTimePanel *panel;
    QTimer watch, settle;
    QElapsedTimer still;
    QPoint pointer;
    bool video, grown;   // grown: a video just started and sets the size
};
#endif
