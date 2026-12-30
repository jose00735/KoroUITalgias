// Cupertino Surf: makes VLC's window look like QuickTime Player of 2013. See quicktime.hpp.
#include "quicktime.hpp"
#include "main_interface.hpp"
#include "input_manager.hpp"
#include "actions_manager.hpp"
#include "dialogs_provider.hpp"
#include "components/interface_widgets.hpp"

#include <vlc_playlist.h>

#include <KWindowEffects>
#include <KWindowShadow>

#include <QApplication>
#include <QBoxLayout>
#include <QIcon>
#include <QMenuBar>
#include <QMouseEvent>
#include <QPainter>
#include <QPainterPath>
#include <QScreen>
#include <QStackedWidget>
#include <QStandardPaths>
#include <QSvgRenderer>
#include <QWindow>
#include <cmath>

// Last, because these define short names that Qt also uses
#include <xcb/xcb.h>
#include <X11/Xlib.h>
#include <X11/Xcursor/Xcursor.h>
#undef None
#undef Bool
#undef Status
#undef KeyPress
#undef KeyRelease
#undef FocusIn
#undef FocusOut

static const int EDGE = 0, STRIP = 22, RADIUS = 5;

static QString clock( int64_t seconds )
{
    const QChar zero( '0' );
    const QString tail = QString( "%1:%2" ).arg( seconds / 60 % 60, 2, 10, zero ).arg( seconds % 60, 2, 10, zero );
    return seconds >= 3600 ? QString::number( seconds / 3600 ) + ":" + tail : tail;
}

/* ---- Buttons with white pictures ---- */
class QuickTimeButton : public QAbstractButton
{
public:
    enum Picture { Play, Pause, Rewind, Forward, Quiet, Loud, List, Open, Full, Leave };
    QuickTimeButton( Picture p, const QString &name, int size, QWidget *parent ) : QAbstractButton( parent ), picture( p )
    {
        setFixedSize( size, size );
        setToolTip( name ); setAccessibleName( name );
        setFocusPolicy( Qt::NoFocus );
    }
    void show( Picture p, const QString &name ) { picture = p; setToolTip( name ); setAccessibleName( name ); update(); }
protected:
    void paintEvent( QPaintEvent * ) Q_DECL_OVERRIDE
    {
        QPainter q( this );
        q.setRenderHint( QPainter::Antialiasing );
        const qreal k = width() / 24.;
        q.scale( k, k );
        q.setPen( Qt::NoPen );
        q.setBrush( QColor( 255, 255, 255, !isEnabled() ? 80 : isDown() ? 150 : underMouse() ? 255 : 225 ) );
        const auto wedge = [&]( qreal x, qreal d ) { q.drawPolygon( QPolygonF() << QPointF( x, 5.5 ) << QPointF( x + d, 12 ) << QPointF( x, 18.5 ) ); };
        const auto speaker = [&]( qreal x ) { q.drawPolygon( QPolygonF() << QPointF( x, 9.5 ) << QPointF( x + 3, 9.5 ) << QPointF( x + 7, 6 ) << QPointF( x + 7, 18 ) << QPointF( x + 3, 14.5 ) << QPointF( x, 14.5 ) ); };
        const auto waves = [&]( int n ) {
            QPen pen( q.brush().color(), 1.5 ); pen.setCapStyle( Qt::RoundCap ); q.setPen( pen ); q.setBrush( Qt::NoBrush );
            for( int i = 1; i <= n; i++ ) q.drawArc( QRectF( 11.5 - i * 3.2, 12 - i * 3.2, i * 6.4, i * 6.4 ), -45 * 16, 90 * 16 );
        };
        switch( picture )
        {
        case Play: q.drawPolygon( QPolygonF() << QPointF( 5, 2.5 ) << QPointF( 21, 12 ) << QPointF( 5, 21.5 ) ); break;
        case Pause: q.drawRoundedRect( QRectF( 5, 3, 5, 18 ), .8, .8 ); q.drawRoundedRect( QRectF( 14, 3, 5, 18 ), .8, .8 ); break;
        case Rewind: wedge( 12, -10 ); wedge( 22, -10 ); break;
        case Forward: wedge( 2, 10 ); wedge( 12, 10 ); break;
        case Quiet: speaker( 8 ); break;
        case Loud: speaker( 3 ); waves( 3 ); break;
        case List: for( int i = 0; i < 3; i++ ) { q.drawEllipse( QRectF( 4, 5.5 + i * 5, 2.6, 2.6 ) ); q.drawRoundedRect( QRectF( 9, 5.8 + i * 5, 11, 2 ), 1, 1 ); } break;
        case Open: q.drawPolygon( QPolygonF() << QPointF( 12, 5 ) << QPointF( 19, 13 ) << QPointF( 5, 13 ) ); q.drawRect( QRectF( 5, 15.5, 14, 3 ) ); break;
        case Full:
        case Leave:
        {
            // Two arrows, pointing out or in
            QPen pen( q.brush().color(), 2 ); q.setPen( pen );
            const bool out = picture == Full;
            const auto arrow = [&]( QPointF tip, QPointF tail, qreal sx, qreal sy ) {
                q.drawLine( tip + QPointF( sx * 1.5, sy * 1.5 ), tail );
                q.save(); q.setPen( Qt::NoPen );
                q.drawPolygon( QPolygonF() << tip << tip + QPointF( sx * 6.5, 0 ) << tip + QPointF( 0, sy * 6.5 ) );
                q.restore();
            };
            if( out ) { arrow( QPointF( 20, 4 ), QPointF( 13.5, 10.5 ), -1, 1 ); arrow( QPointF( 4, 20 ), QPointF( 10.5, 13.5 ), 1, -1 ); }
            else { arrow( QPointF( 13, 11 ), QPointF( 20, 4 ), 1, -1 ); arrow( QPointF( 11, 13 ), QPointF( 4, 20 ), -1, 1 ); }
            break;
        }
        }
    }
    void enterEvent( QEnterEvent *e ) Q_DECL_OVERRIDE { QAbstractButton::enterEvent( e ); update(); }
    void leaveEvent( QEvent *e ) Q_DECL_OVERRIDE { QAbstractButton::leaveEvent( e ); update(); }
private:
    Picture picture;
};

/* ---- The thin line with a knob, for the position and the volume ---- */
class QuickTimeGroove : public QWidget
{
public:
    QuickTimeGroove( bool diamond, QWidget *parent ) : QWidget( parent ), value( 0 ), held( false ), playhead( diamond )
    {
        setFixedHeight( 14 );
        setFocusPolicy( Qt::NoFocus );
    }
    void set( qreal v ) { if( !held ) { value = qBound( 0., v, 1. ); update(); } }
    bool isHeld() const { return held; }
    std::function<void( qreal )> moved;
protected:
    void paintEvent( QPaintEvent * ) Q_DECL_OVERRIDE
    {
        QPainter q( this );
        q.setRenderHint( QPainter::Antialiasing );
        const qreal y = height() / 2., x = 5 + value * ( width() - 10 );
        q.setPen( QPen( QColor( 255, 255, 255, 70 ), 1 ) );
        q.setBrush( QColor( 0, 0, 0, 130 ) );
        q.drawRoundedRect( QRectF( .5, y - 3, width() - 1, 6 ), 3, 3 );
        q.setPen( Qt::NoPen );
        q.setBrush( QColor( 255, 255, 255, playhead ? 120 : 150 ) );
        q.drawRoundedRect( QRectF( 1.5, y - 2, qMax<qreal>( 0, x - 1.5 ), 4 ), 2, 2 );
        if( !isEnabled() ) return;
        QLinearGradient steel( 0, y - 6, 0, y + 6 );
        steel.setColorAt( 0, Qt::white ); steel.setColorAt( 1, QColor( 176, 176, 176 ) );
        q.setPen( QPen( QColor( 0, 0, 0, 160 ), .8 ) );
        q.setBrush( steel );
        if( playhead ) q.drawPolygon( QPolygonF() << QPointF( x, y - 6 ) << QPointF( x + 4.5, y ) << QPointF( x, y + 6 ) << QPointF( x - 4.5, y ) );
        else q.drawEllipse( QPointF( x, y ), 5, 5 );
    }
    void take( QMouseEvent *e )
    {
        value = qBound( 0., ( e->position().x() - 5 ) / qMax( 1, width() - 10 ), 1. );
        update();
        if( moved ) moved( value );
    }
    void mousePressEvent( QMouseEvent *e ) Q_DECL_OVERRIDE { if( e->button() == Qt::LeftButton ) { held = true; take( e ); } }
    void mouseMoveEvent( QMouseEvent *e ) Q_DECL_OVERRIDE { if( held ) take( e ); }
    void mouseReleaseEvent( QMouseEvent * ) Q_DECL_OVERRIDE { held = false; }
private:
    qreal value;
    bool held, playhead;
};

/* ---- The floating panel ---- */
QuickTimePanel::QuickTimePanel( intf_thread_t *_p_intf, QWidget *w )
    : QWidget( w, Qt::Tool | Qt::FramelessWindowHint | Qt::WindowDoesNotAcceptFocus | Qt::NoDropShadowWindowHint ),
      p_intf( _p_intf ), offset( .5, 1 ), moving( false )
{
    setAttribute( Qt::WA_TranslucentBackground );
    setAttribute( Qt::WA_ShowWithoutActivating );
    setAttribute( Qt::WA_X11NetWmWindowTypeUtility );
    setWindowTitle( w->windowTitle() );
    setFixedSize( 440, 70 );

    volume = new QuickTimeGroove( false, this );
    volume->setGeometry( 34, 14, 66, 14 );
    volume->setToolTip( qtr( "Volume" ) );
    volume->moved = [this]( qreal v ) { playlist_VolumeSet( THEPL, v ); };
    auto quiet = new QuickTimeButton( QuickTimeButton::Quiet, qtr( "Mute" ), 18, this );
    quiet->move( 14, 12 );
    auto loud = new QuickTimeButton( QuickTimeButton::Loud, qtr( "Full Volume" ), 18, this );
    loud->move( 103, 12 );
    connect( quiet, &QAbstractButton::clicked, THEAM, &ActionsManager::toggleMuteAudio );
    connect( loud, &QAbstractButton::clicked, this, [this] { playlist_VolumeSet( THEPL, 1.f ); } );
    const auto level = [this]( float v ) { volume->set( v < 0 ? 1 : v ); }; // below zero: not known yet
    connect( THEMIM, &MainInputManager::volumeChanged, this, level );
    level( playlist_VolumeGet( THEPL ) );

    auto back = new QuickTimeButton( QuickTimeButton::Rewind, qtr( "Step backward" ), 24, this );
    back->move( 164, 9 );
    auto play = new QuickTimeButton( QuickTimeButton::Play, qtr( "Play" ), 30, this );
    play->move( 205, 6 );
    auto forward = new QuickTimeButton( QuickTimeButton::Forward, qtr( "Step forward" ), 24, this );
    forward->move( 252, 9 );
    connect( back, &QAbstractButton::clicked, THEAM, &ActionsManager::skipBackward );
    connect( play, &QAbstractButton::clicked, THEAM, &ActionsManager::play );
    connect( forward, &QAbstractButton::clicked, THEAM, &ActionsManager::skipForward );
    connect( THEMIM->getIM(), &InputManager::playingStatusChanged, this, [play]( int status ) {
        const bool on = status == PLAYING_S;
        play->show( on ? QuickTimeButton::Pause : QuickTimeButton::Play, on ? qtr( "Pause" ) : qtr( "Play" ) );
    } );

    auto open = new QuickTimeButton( QuickTimeButton::Open, qtr( "Open File" ), 20, this );
    open->move( 346, 11 );
    auto list = new QuickTimeButton( QuickTimeButton::List, qtr( "Playlist" ), 20, this );
    list->move( 376, 11 );
    auto full = new QuickTimeButton( QuickTimeButton::Full, qtr( "Fullscreen" ), 20, this );
    full->move( 406, 11 );
    connect( open, &QAbstractButton::clicked, THEDP, [] { THEDP->simpleOpenDialog(); } );
    connect( list, &QAbstractButton::clicked, w, [this] { THEAM->doAction( PLAYLIST_ACTION ); } );
    connect( full, &QAbstractButton::clicked, w, [this] { THEAM->doAction( FULLSCREEN_ACTION ); } );
    connect( THEMIM, &MainInputManager::inputChanged, this, [=]( bool any ) {
        for( QWidget *b : { (QWidget *)back, (QWidget *)forward, (QWidget *)seek } ) b->setEnabled( any );
        if( !any ) { elapsed.clear(); remaining.clear(); seek->set( 0 ); update(); }
    } );

    seek = new QuickTimeGroove( true, this );
    seek->setGeometry( 62, 46, 316, 14 );
    seek->setEnabled( false ); back->setEnabled( false ); forward->setEnabled( false );
    seek->moved = [this]( qreal v ) { THEMIM->getIM()->sliderUpdate( v ); };
    connect( THEMIM->getIM(), &InputManager::positionUpdated, this, [this]( float at, int64_t time, int length ) {
        if( at < 0 ) { elapsed.clear(); remaining.clear(); seek->set( 0 ); }
        else
        {
            seek->set( at );
            elapsed = clock( time / 1000000 );
            remaining = length > 0 ? "-" + clock( qMax<int64_t>( 0, length - time / 1000000 ) ) : QString();
        }
        update( 0, 42, width(), 24 );
    } );
}

bool QuickTimePanel::dragging() const { return moving || seek->isHeld() || volume->isHeld(); }

void QuickTimePanel::place()
{
    const QWidget *w = parentWidget();
    const QRect room( w->mapToGlobal( QPoint( 0, 0 ) ), w->size() );
    const int gap = 24;
    const auto within = []( int low, int at, int high ) { return high < low ? ( low + high ) / 2 : qBound( low, at, high ); };
    move( within( room.left() + 8, room.left() + room.width() * offset.x() - width() / 2, room.right() - 8 - width() ),
          within( room.top() + STRIP + 6, room.top() + room.height() * offset.y() - height() / 2, room.bottom() - gap - height() ) );
}

void QuickTimePanel::glass()
{
    QPainterPath path;
    path.addRoundedRect( rect(), 9, 9 );
    if( windowHandle() ) KWindowEffects::enableBlurBehind( windowHandle(), true, QRegion( path.toFillPolygon().toPolygon() ) );
}
void QuickTimePanel::resizeEvent( QResizeEvent * ) { glass(); }
void QuickTimePanel::showEvent( QShowEvent * ) { glass(); }

void QuickTimePanel::paintEvent( QPaintEvent * )
{
    QPainter q( this );
    q.setRenderHint( QPainter::Antialiasing );
    QLinearGradient dark( 0, 0, 0, height() );
    dark.setColorAt( 0, QColor( 62, 62, 62, 205 ) );
    dark.setColorAt( .5, QColor( 30, 30, 30, 205 ) );
    dark.setColorAt( 1, QColor( 16, 16, 16, 205 ) );
    q.setBrush( dark );
    q.setPen( QPen( QColor( 255, 255, 255, 60 ), 1 ) );
    q.drawRoundedRect( QRectF( rect() ).adjusted( .5, .5, -.5, -.5 ), 9, 9 );
    QFont small = font();
    small.setPixelSize( 11 );
    q.setFont( small );
    q.setPen( QColor( 255, 255, 255, 225 ) );
    q.drawText( QRect( 6, 44, 50, 18 ), Qt::AlignRight | Qt::AlignVCenter, elapsed.isEmpty() ? "--:--" : elapsed );
    q.drawText( QRect( 384, 44, 52, 18 ), Qt::AlignLeft | Qt::AlignVCenter, remaining.isEmpty() ? "--:--" : remaining );
}

void QuickTimePanel::mousePressEvent( QMouseEvent *e )
{
    if( e->button() == Qt::LeftButton ) { moving = true; grab = e->globalPosition().toPoint() - pos(); }
}
void QuickTimePanel::mouseMoveEvent( QMouseEvent *e )
{
    if( !moving ) return;
    const QWidget *w = parentWidget();
    const QPointF middle = e->globalPosition() - grab + QPointF( width() / 2., height() / 2. ) - w->mapToGlobal( QPointF( 0, 0 ) );
    offset = QPointF( qBound( 0., middle.x() / w->width(), 1. ), qBound( 0., middle.y() / w->height(), 1. ) );
    // Snaps to the middle
    if( std::abs( middle.x() - w->width() / 2. ) < 10 ) offset.setX( .5 );
    place();
}
void QuickTimePanel::mouseReleaseEvent( QMouseEvent * ) { moving = false; }

/* ---- The title strip ---- */
class QuickTimeLight : public QAbstractButton
{
public:
    QuickTimeLight( const char *part, const QString &name, QWidget *parent ) : QAbstractButton( parent ),
        picture( QStandardPaths::locate( QStandardPaths::GenericDataLocation, QString( QIcon::themeName() == QLatin1String( "KoroSeven" ) ? "aurorae/themes/KoroSeven/player/%1.svg" : "aurorae/themes/CupertinoSurf/%1.svg" ).arg( part ) ) )
    {
        setFixedSize( 16, 16 );
        setToolTip( name ); setAccessibleName( name );
        setFocusPolicy( Qt::NoFocus );
    }
protected:
    void paintEvent( QPaintEvent * ) Q_DECL_OVERRIDE
    {
        QPainter q( this );
        const bool near = parentWidget()->property( "lit" ).toBool();
        const char *state = isDown() ? "pressed-center" : near ? "hover-center" : QGuiApplication::applicationState() == Qt::ApplicationActive ? "active-center" : "inactive-center";
        if( picture.isValid() ) picture.render( &q, state, rect() );
        else { q.setRenderHint( QPainter::Antialiasing ); q.setPen( Qt::NoPen ); q.setBrush( Qt::gray ); q.drawEllipse( rect().adjusted( 2, 2, -2, -2 ) ); }
    }
    void light( bool on )
    {
        parentWidget()->setProperty( "lit", on );
        for( QWidget *b : parentWidget()->findChildren<QWidget *>() ) b->update();
    }
    void enterEvent( QEnterEvent *e ) Q_DECL_OVERRIDE { QAbstractButton::enterEvent( e ); light( true ); }
    void leaveEvent( QEvent *e ) Q_DECL_OVERRIDE { QAbstractButton::leaveEvent( e ); light( false ); }
private:
    QSvgRenderer picture;
};

QuickTimeStrip::QuickTimeStrip( QWidget *w ) : QWidget( w ), host( w )
{
    setFixedHeight( STRIP );
    const char *const parts[] = { "close", "minimize", "maximize" };
    const QString names[] = { qtr( "Close" ), qtr( "Minimize" ), qtr( "Zoom" ) };
    for( int i = 0; i < 3; i++ )
    {
        auto b = new QuickTimeLight( parts[i], names[i], this );
        b->move( 7 + i * 20 - EDGE, 3 );
        connect( b, &QAbstractButton::clicked, w, [w, i] {
            if( i == 0 ) w->close();
            else if( i == 1 ) w->showMinimized();
            else if( w->isMaximized() ) w->showNormal();
            else w->showMaximized();
        } );
    }
    connect( w, &QWidget::windowTitleChanged, this, QOverload<>::of( &QWidget::update ) );
}

static QSize picture; // what the video last asked for
static QPointer<QWidget> player;

// A video opens in a window of at most this part of the screen, however large it is. After that you can make it any size
static QSize modest( const QSize &wanted, const QWidget *w )
{
    const QScreen *s = w && w->screen() ? w->screen() : QGuiApplication::primaryScreen();
    const QSize most = s ? s->availableGeometry().size() * .6 : wanted;
    return wanted.width() > most.width() || wanted.height() > most.height() ? wanted.scaled( most, Qt::KeepAspectRatio ) : wanted;
}

QSize quicktimeSize( int w, int h )
{
    if( !QuickTime::wanted() ) return QSize( w, h );
    picture = QSize( w, h );
    return modest( picture, player ) + QSize( 2 * EDGE, 2 * EDGE );
}

static void paintStrip( QPainter &q, const QRect &r, bool on )
{
    QLinearGradient black( 0, r.top(), 0, r.top() + r.height() );
    black.setColorAt( 0, on ? QColor( 74, 74, 74 ) : QColor( 58, 58, 58 ) );
    black.setColorAt( .5, on ? QColor( 42, 42, 42 ) : QColor( 40, 40, 40 ) );
    black.setColorAt( 1, on ? QColor( 22, 22, 22 ) : QColor( 30, 30, 30 ) );
    q.fillRect( r, black );
    q.fillRect( r.left(), r.top(), r.width(), 1, QColor( 255, 255, 255, 50 ) );
}

void QuickTimeStrip::paintEvent( QPaintEvent * )
{
    QPainter q( this );
    const bool on = QGuiApplication::applicationState() == Qt::ApplicationActive;
    paintStrip( q, rect(), on );
    QString title = host->windowTitle();
    title.remove( " - " + qtr( "VLC media player" ) );
    if( title == qtr( "VLC media player" ) ) title = "VLC";
    QFont f = font();
    f.setPixelSize( 13 );
    q.setFont( f );
    const QFontMetrics m( f );
    const QRect room = rect().adjusted( 70, 0, -70, 0 );
    q.setPen( QColor( 230, 230, 230, on ? 255 : 130 ) );
    q.drawText( room, Qt::AlignCenter, m.elidedText( title, Qt::ElideMiddle, room.width() ) );
}
void QuickTimeStrip::mousePressEvent( QMouseEvent *e )
{
    // Only a drag moves the window: KWin takes the pointer then, and a double click would never arrive
    if( e->button() == Qt::LeftButton ) grab = e->globalPosition().toPoint();
}
void QuickTimeStrip::mouseMoveEvent( QMouseEvent *e )
{
    if( !( e->buttons() & Qt::LeftButton ) || ( e->globalPosition().toPoint() - grab ).manhattanLength() < 4 ) return;
    if( host->windowHandle() ) host->windowHandle()->startSystemMove();
}
void QuickTimeStrip::mouseDoubleClickEvent( QMouseEvent * ) { host->isMaximized() ? host->showNormal() : host->showMaximized(); }

/* ---- Holding it together ---- */
bool QuickTime::wanted()
{
    // Cupertino Surf and Windows 7 both use this player
    const QString theme = QIcon::themeName();
    return ( theme == QLatin1String( "CupertinoSurf" ) || theme == QLatin1String( "KoroSeven" ) ) && QGuiApplication::platformName() == QLatin1String( "xcb" );
}

// A soft shadow, drawn once and handed to KWin in eight pieces
static KWindowShadow *softShadow( QObject *parent, qreal dpr )
{
    const int r = 34, n = 2 * r + 2;
    QImage all( QSize( n, n ) * dpr, QImage::Format_ARGB32_Premultiplied );
    all.fill( Qt::transparent );
    for( int y = 0; y < all.height(); y++ )
        for( int x = 0; x < all.width(); x++ )
        {
            const qreal px = x / dpr, py = y / dpr, dx = qMax<qreal>( 0, qMax( r - px, px - r - 2 ) ), dy = qMax<qreal>( 0, qMax( r - py, py - r - 2 ) );
            const qreal t = qMax<qreal>( 0, 1 - std::sqrt( dx * dx + dy * dy ) / r );
            all.setPixel( x, y, qRgba( 0, 0, 0, int( 120 * t * t ) ) );
        }
    auto shadow = new KWindowShadow( parent );
    const auto tile = [&]( int x, int y, int w, int h ) {
        QImage piece = all.copy( QRect( x * dpr, y * dpr, w * dpr, h * dpr ) );
        auto t = KWindowShadowTile::Ptr::create();
        t->setImage( piece );
        return t;
    };
    shadow->setTopLeftTile( tile( 0, 0, r, r ) ); shadow->setTopTile( tile( r, 0, 2, r ) ); shadow->setTopRightTile( tile( r + 2, 0, r, r ) );
    shadow->setLeftTile( tile( 0, r, r, 2 ) ); shadow->setRightTile( tile( r + 2, r, r, 2 ) );
    shadow->setBottomLeftTile( tile( 0, r + 2, r, r ) ); shadow->setBottomTile( tile( r, r + 2, 2, r ) ); shadow->setBottomRightTile( tile( r + 2, r + 2, r, r ) );
    shadow->setPadding( QMargins( r, r - 12, r, r ) * dpr );
    return shadow;
}

QuickTime::QuickTime( intf_thread_t *_p_intf, MainInterface *w )
    : QObject( w ), p_intf( _p_intf ), window( w ), middle( w->centralWidget() ), edges( w ), video( false ), grown( false )
{
    player = w;
    w->setWindowFlag( Qt::FramelessWindowHint );
    // The strip lies on top of the picture. Like the picture it needs an X window of its own, but its neighbours do not
    QCoreApplication::setAttribute( Qt::AA_DontCreateNativeWidgetSiblings );
    strip = new QuickTimeStrip( w );
    strip->setAttribute( Qt::WA_NativeWindow );
    strip->setGeometry( 0, 0, w->width(), STRIP );
    edges.title = strip->winId();
    middle->layout()->setContentsMargins( EDGE, EDGE, EDGE, EDGE );
    middle->installEventFilter( this );
    w->installEventFilter( this );
    if( auto back = w->findChild<BackgroundWidget *>() )
    {
        QPalette black = back->palette();
        black.setColor( QPalette::Window, Qt::black );
        back->setPalette( black );
        back->setAutoFillBackground( true );
        back->setWithArt( false );
        connect( THEMIM->getIM(), QOverload<QString>::of( &InputManager::artChanged ), back, [back]( const QString &art ) {
            back->setWithArt( !art.isEmpty() && !art.startsWith( ":" ) );
            back->update();
        } );
    }
    panel = new QuickTimePanel( p_intf, w );

    connect( THEMIM->getIM(), &InputManager::voutChanged, this, [this]( bool on ) { video = on; grown = on; edges.video = on; edges.place(); still.invalidate(); settle.start(); } );
        // The picture is another program's window as far as Qt knows, so look where the pointer is
    // A moment after the window opened or a video started: the right size, and all of it on the screen. Never after that
    settle.setSingleShot( true ); settle.setInterval( 150 );
    connect( &settle, &QTimer::timeout, this, [this] {
        if( !grown ) return;
        grown = false;
        if( window->isMaximized() || window->isFullScreen() || window->isMinimized() || !window->screen() || edges.dragging() ) return;
        const QRect all = window->screen()->availableGeometry();
        QRect now = window->geometry();
        // The shape of the picture, so there are no black bars
        const QSize fit = modest( video && !picture.isEmpty() ? picture : now.size(), window ).expandedTo( window->minimumSize() );
        now.setSize( fit );
        now.moveTo( qMax( all.left(), qMin( now.left(), all.right() + 1 - now.width() ) ), qMax( all.top(), qMin( now.top(), all.bottom() + 1 - now.height() ) ) );
        if( now != window->geometry() ) window->setGeometry( now );
    } );
    watch.setInterval( 80 );
    connect( &watch, &QTimer::timeout, this, &QuickTime::follow );
    watch.start();
}

void QuickTime::follow()
{
    const bool there = window->isVisible() && !window->isMinimized();
    const bool full = window->isFullScreen();
    const QPoint now = QCursor::pos();
    const bool inside = QRect( window->mapToGlobal( QPoint( 0, 0 ) ), window->size() ).contains( now );
    if( now != pointer ) { pointer = now; if( inside ) still.restart(); }
    // A picture has the window for itself until the pointer moves over it. Xwayland does not tell when the pointer has left
    // the window, so what counts is the last movement. Without a picture everything stays
    const bool onControls = panel->underMouse() || strip->underMouse();
    const bool hovered = panel->dragging() || edges.dragging() || ( still.isValid() && still.elapsed() < ( onControls ? 4000 : 2000 ) );
    const bool lit = there && ( video ? hovered : window->isActiveWindow() );
    const bool wantedNow = lit && !QApplication::activeModalWidget() && !QApplication::activePopupWidget();
    if( wantedNow && !panel->isVisible() ) { panel->place(); panel->show(); }
    else if( !wantedNow && panel->isVisible() ) panel->hide();
    else if( wantedNow && !panel->dragging() ) panel->place();
    const bool titled = there && !full && ( lit || !video );
    if( strip->isVisible() != titled )
    {
        strip->setVisible( titled );
        shape();
        edges.place();
    }
}

void QuickTime::shape()
{
    if( window->isFullScreen() || window->isMaximized() ) { window->clearMask(); return; }
    QPainterPath path;
    path.addRoundedRect( QRectF( window->rect() ), RADIUS, RADIUS );
    // Round at the top. The rest reaches far beyond the window, so nothing is cut off while it grows
    window->setMask( QRegion( path.toFillPolygon().toPolygon() ).intersected( QRect( 0, 0, window->width(), RADIUS ) ) + QRect( 0, RADIUS, 16000, 16000 ) );
}

/* The video is a window of its own, so Qt never sees the pointer there. Invisible strips above it take hold of the window's edges. */
QuickTimeEdges::QuickTimeEdges( QWidget *w ) : video( false ), title( 0 ), host( w ), held( -1 )
{
    soon.setSingleShot( true ); soon.setInterval( 8 );
    QObject::connect( &soon, &QTimer::timeout, &soon, [this] { pull(); } );
    auto x11 = qGuiApp->nativeInterface<QNativeInterface::QX11Application>();
    display = x11 ? x11->display() : nullptr;
    if( !display ) return;
    static const char *const cursors[] = { "top_left_corner", "top_side", "top_right_corner", "right_side", "bottom_right_corner", "bottom_side", "bottom_left_corner", "left_side" };
    static const char *const others[] = { "nw-resize", "n-resize", "ne-resize", "e-resize", "se-resize", "s-resize", "sw-resize", "w-resize" };
    XSetWindowAttributes a;
    a.event_mask = ButtonPressMask | ButtonReleaseMask | ButtonMotionMask;
    for( int i = 0; i < 8; i++ )
    {
        strips[i] = XCreateWindow( display, w->winId(), 0, 0, 1, 1, 0, 0, InputOnly, nullptr, CWEventMask, &a );
        Cursor c = XcursorLibraryLoadCursor( display, others[i] );
        if( !c ) c = XcursorLibraryLoadCursor( display, cursors[i] );
        if( c ) { XDefineCursor( display, strips[i], c ); XFreeCursor( display, c ); }
    }
    qApp->installNativeEventFilter( this );
}

QuickTimeEdges::~QuickTimeEdges()
{
    if( display && qApp ) qApp->removeNativeEventFilter( this ); // the strips go with their window
}

void QuickTimeEdges::place()
{
    if( !display ) return;
    if( host->isFullScreen() || host->isMaximized() )
    {
        for( auto s : strips ) XUnmapWindow( display, s );
        // A maximized window has nothing to pull at, but its title still belongs above the video
        if( title && !host->isFullScreen() ) XRaiseWindow( display, title );
        XFlush( display );
        return;
    }
    const qreal k = host->devicePixelRatioF();
    const int w = qRound( host->width() * k ), h = qRound( host->height() * k ), side = qRound( 8 * k ), top = qRound( 4 * k ), corner = qRound( 18 * k );
    const QRect at[] = { { 0, 0, side - 2, top }, { side - 2, 0, w - 2 * side + 4, top }, { w - side + 2, 0, side - 2, top }, { w - side, qRound( STRIP * k ), side, h - corner - qRound( STRIP * k ) },
        { w - corner, h - corner, corner, corner }, { corner, h - side, w - 2 * corner, side }, { 0, h - corner, corner, corner }, { 0, qRound( STRIP * k ), side, h - corner - qRound( STRIP * k ) } };
    for( int i = 0; i < 8; i++ )
    {
        XMoveResizeWindow( display, strips[i], at[i].x(), at[i].y(), qMax( 1, at[i].width() ), qMax( 1, at[i].height() ) );
        if( i == 0 && title ) XRaiseWindow( display, title );
        XMapRaised( display, strips[i] ); // the video's window may have been put on top since
    }
    XFlush( display );
}

bool QuickTimeEdges::nativeEventFilter( const QByteArray &type, void *message, qintptr * )
{
    if( type != "xcb_generic_event_t" ) return false;
    // Presses, releases and movements all have the layout of a press
    auto event = static_cast<xcb_button_press_event_t *>( message );
    const int kind = event->response_type & 0x7f;
    if( kind != XCB_BUTTON_PRESS && kind != XCB_BUTTON_RELEASE && kind != XCB_MOTION_NOTIFY ) return false;
    int strip = 0;
    while( strip < 8 && event->event != strips[strip] ) strip++;
    if( strip == 8 ) return false;
    const QPoint at( event->root_x, event->root_y );
    if( kind == XCB_BUTTON_PRESS && event->detail == 1 )
    {
        held = strip; from = to = at; before = host->geometry();
        host->activateWindow();
    }
    else if( held >= 0 )
    {
        to = at;
        if( kind == XCB_MOTION_NOTIFY ) { if( !soon.isActive() ) soon.start(); }
        else if( event->detail == 1 ) { soon.stop(); pull(); held = -1; }
    }
    return true;
}

void QuickTimeEdges::pull()
{
    if( held < 0 ) return;
    const bool west = held == 0 || held == 6 || held == 7, east = held >= 2 && held <= 4, north = held <= 2, south = held >= 4 && held <= 6;
    const QPointF by = QPointF( to - from ) / host->devicePixelRatioF();
    const int least = qMax( 460, host->minimumWidth() );
    qreal w = before.width() + ( east ? by.x() : west ? -by.x() : 0 ), h = before.height() + ( south ? by.y() : north ? -by.y() : 0 );
    if( video && !picture.isEmpty() )
    {
        // The window keeps the proportions of the picture, like QuickTime's
        const qreal shape = qreal( picture.width() ) / picture.height(), across = ( h - 2 * EDGE ) * shape + 2 * EDGE;
        if( !east && !west ) w = across;
        else if( north || south ) w = qMax( w, across );
        w = qMax<qreal>( w, least );
        h = ( w - 2 * EDGE ) / shape + 2 * EDGE;
    }
    else { w = qMax<qreal>( w, least ); h = qMax<qreal>( h, 200 ); }
    const QSize size( qRound( w ), qRound( h ) );
    const QPoint corner( west ? before.x() + before.width() - size.width() : before.x(), north ? before.y() + before.height() - size.height() : before.y() );
    host->setGeometry( QRect( corner, size ) );
}

bool QuickTime::eventFilter( QObject *o, QEvent *e )
{
    if( o == window )
    {
        if( e->type() == QEvent::Resize || e->type() == QEvent::WindowStateChange )
        {
            strip->setGeometry( 0, 0, window->width(), STRIP );
            shape();
            edges.place();
            if( panel->isVisible() && !panel->dragging() ) panel->place();
            if( grown ) settle.start();
        }
        else if( e->type() == QEvent::ActivationChange ) middle->update(), strip->update();
        else if( e->type() == QEvent::Show && window->windowHandle() && !window->property( "shadow" ).toBool() )
        {
            window->setProperty( "shadow", true );
            // It may have been closed maximized. It opens as a window again
            QTimer::singleShot( 0, window, [w = window] { if( w->isMaximized() ) w->showNormal(); } );
            grown = true;
            settle.start();
            auto shadow = softShadow( this, window->devicePixelRatioF() );
            shadow->setWindow( window->windowHandle() );
            shadow->create();
            // Menus are on top of the screen; without that there is still the right-click menu
            if( !window->menuBar()->isNativeMenuBar() ) window->menuBar()->hide();
        }
        return false;
    }
    if( o == middle && e->type() == QEvent::Paint )
    {
        QPainter q( middle );
        q.fillRect( middle->rect(), Qt::black );
        return true;
    }
    return false;
}

void quicktimeGone( QObject *window )
{
    // Before the window is taken apart: this watches its events and draws on it
    delete window->findChild<QuickTime *>();
}
