// System Preferences: one window for the grid of icons and all of KDE's settings pages, like in Mac OS X.
//   koroui-preferences [--qml FOLDER] [PAGE]     PAGE is a settings page such as kcm_mouse
#include "../../../../widgets/compiz/preview/item.h"
#include <KCModule>
#include <KCModuleLoader>
#include <KDBusService>
#include <KPluginMetaData>
#include <KWindowSystem>
#include <QApplication>
#include <QCloseEvent>
#include <QCommandLineParser>
#include <QDir>
#include <QHBoxLayout>
#include <QIcon>
#include <QMessageBox>
#include <QProcess>
#include <QPushButton>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWidget>
#include <QScrollArea>
#include <QVBoxLayout>
#include <QWindow>

static KPluginMetaData findPage(const QString &id)
{
    for (const char *folder : {"plasma/kcms/systemsettings", "plasma/kcms/systemsettings_qwidgets", "plasma/kcms", "plasma/kcms/kinfocenter"}) {
        const KPluginMetaData found(QLatin1String(folder) + QLatin1Char('/') + id);
        if (found.isValid()) return found;
    }
    return {};
}

// The pages that are not KDE's
static QString ownPage(const QString &id) { return id == QLatin1String("blur") ? QStringLiteral("BlurPage.qml") : id == QLatin1String("effects") || id == QLatin1String("saver") ? QStringLiteral("Effects.qml") : QString(); }
// "Desktop & Screen Saver" is one page with two halves: KDE's wallpapers, and the screen savers of KoroUITalgias
static bool isDesktop(const QString &id) { return id == QLatin1String("kcm_wallpaper") || id == QLatin1String("saver"); }

class Preferences : public QWidget
{
    Q_OBJECT
    Q_PROPERTY(QString page READ page NOTIFY moved)            // the settings page that is open, or nothing
    Q_PROPERTY(bool all READ all NOTIFY moved)                 // the pages that have no icon of their own on the first page
    Q_PROPERTY(bool canBack READ canBack NOTIFY moved)
    Q_PROPERTY(bool canForward READ canForward NOTIFY moved)
    Q_PROPERTY(bool front READ isActiveWindow NOTIFY fronted)
    Q_PROPERTY(QString search MEMBER m_search NOTIFY searched)
    Q_PROPERTY(QVariantList others READ others NOTIFY namesChanged)
public:
    static constexpr int Wide = 668, High = 598; // the grid: five rows and the toolbar
    explicit Preferences(const QString &folder)
        : m_folder(folder)
    {
        setWindowIcon(QIcon::fromTheme(QStringLiteral("systemsettings")));
        m_trail.append(Stop{});
        auto *rows = new QVBoxLayout(this); rows->setContentsMargins(0, 0, 0, 0); rows->setSpacing(0);
        m_bar = view(QStringLiteral("Bar.qml")); m_bar->setFixedHeight(38); rows->addWidget(m_bar);
        m_grid = view(QStringLiteral("Grid.qml")); rows->addWidget(m_grid, 1);
        m_holder = new QWidget; rows->addWidget(m_holder, 1);
        auto *inner = new QVBoxLayout(m_holder); inner->setContentsMargins(0, 0, 0, 0); inner->setSpacing(0);
        m_place = new QVBoxLayout; inner->addLayout(m_place, 1);
        m_buttons = new QWidget; inner->addWidget(m_buttons);
        auto *row = new QHBoxLayout(m_buttons); row->setContentsMargins(20, 8, 20, 14);
        auto button = [&](const char *text, auto what) { auto *b = new QPushButton(QLatin1String(text)); b->setMinimumWidth(84); connect(b, &QPushButton::clicked, this, what); return b; };
        m_defaults = button("Restore Defaults", [this] { if (m_module) m_module->defaults(); });
        m_revert = button("Revert", [this] { if (m_module) m_module->load(); });
        m_apply = button("Apply", [this] { if (m_module) m_module->save(); });
        row->addWidget(m_defaults); row->addStretch(); row->addWidget(m_revert); row->addWidget(m_apply);
        show(true);
    }
    QString page() const { return m_trail[m_at].page; }
    bool all() const { return m_trail[m_at].all; }
    bool canBack() const { return m_at > 0; }
    bool canForward() const { return m_at + 1 < m_trail.size(); }
    QVariantList others() const { return m_others; }

    // The grid tells which pages it shows and what it calls them; the rest goes to "All Settings"
    Q_INVOKABLE void setNames(const QVariantMap &names)
    {
        m_names = names; m_others.clear();
        m_others << QVariantMap{{QStringLiteral("name"), QStringLiteral("Skins")}, {QStringLiteral("icon"), QStringLiteral("korouitalgias")}, {QStringLiteral("go"), QStringLiteral("!koroui")}, {QStringLiteral("words"), QStringLiteral("theme skin windows mac look")}};
        QList<KPluginMetaData> found = KPluginMetaData::findPlugins(QStringLiteral("plasma/kcms/systemsettings"));
        found += KPluginMetaData::findPlugins(QStringLiteral("plasma/kcms/systemsettings_qwidgets"));
        QSet<QString> seen{QStringLiteral("kcm_landingpage")};
        for (const KPluginMetaData &page : std::as_const(found)) {
            if (names.contains(page.pluginId()) || seen.contains(page.pluginId()) || page.name().isEmpty() || page.value(QStringLiteral("X-KDE-System-Settings-Parent-Category")).isEmpty()) continue;
            seen << page.pluginId();
            m_others << QVariantMap{{QStringLiteral("name"), page.name()}, {QStringLiteral("icon"), page.iconName()}, {QStringLiteral("go"), page.pluginId()}, {QStringLiteral("words"), page.value(QStringLiteral("X-KDE-Keywords")) + page.description()}};
        }
        std::sort(m_others.begin(), m_others.end(), [](const QVariant &a, const QVariant &b) { return a.toMap()[QStringLiteral("name")].toString().localeAwareCompare(b.toMap()[QStringLiteral("name")].toString()) < 0; });
        Q_EMIT namesChanged();
    }
    Q_INVOKABLE bool exists(const QString &id) const { return id.isEmpty() || !ownPage(id).isEmpty() || findPage(id).isValid(); }
    Q_INVOKABLE QString words(const QString &id) const { const KPluginMetaData p = findPage(id); return p.isValid() ? (p.name() + QLatin1Char(' ') + p.value(QStringLiteral("X-KDE-Keywords"))).toLower() + (isDesktop(id) ? QStringLiteral(" screen saver screensaver rain snow water fire cube") : QString()) : id == QLatin1String("effects") ? QStringLiteral("effects animations cube wobbly burn fire water snow rain expo compiz minimize switcher reflections motion blur") : id; }
    Q_INVOKABLE void effects() { open(QStringLiteral("kcm_kwin_effects")); }
    Q_INVOKABLE void back() { if (canBack() && leave()) { --m_at; show(); } }
    Q_INVOKABLE void forward() { if (canForward() && leave()) { ++m_at; show(); } }
    Q_INVOKABLE void home() { go(Stop{}); }
    Q_INVOKABLE void enter() { Q_EMIT entered(); }
    // A page of settings, "blur", "effects", nothing for all of them, or a program if it starts with "!"
    Q_INVOKABLE void open(const QString &what)
    {
        if (what.startsWith(QLatin1Char('!'))) QProcess::startDetached(QStringLiteral("/bin/sh"), {QStringLiteral("-c"), what.mid(1)});
        else if (what.isEmpty()) go(Stop{QString(), true});
        else if (exists(what)) go(Stop{what, false});
    }
    Q_INVOKABLE void mode(const QString &name) { QProcess::startDetached(m_folder + QStringLiteral("/../mode.sh"), {name}); }
Q_SIGNALS:
    void moved();
    void fronted();
    void searched();
    void entered();             // Return in the search field
    void namesChanged();

protected:
    void closeEvent(QCloseEvent *event) override { event->setAccepted(leave()); }
    void changeEvent(QEvent *event) override { QWidget::changeEvent(event); if (event->type() == QEvent::ActivationChange) Q_EMIT fronted(); }
    void mousePressEvent(QMouseEvent *event) override
    {
        if (event->button() == Qt::BackButton) back();
        if (event->button() == Qt::ForwardButton) forward();
    }

private:
    struct Stop { QString page; bool all = false; };
    QQuickWidget *view(const QString &file)
    {
        auto *v = new QQuickWidget(&m_engine, this);
        v->setResizeMode(QQuickWidget::SizeRootObjectToView);
        v->setClearColor(palette().color(QPalette::Window));
        m_engine.rootContext()->setContextProperty(QStringLiteral("prefs"), this);
        v->setSource(QUrl::fromLocalFile(m_folder + QLatin1Char('/') + file));
        return v;
    }
    void go(const Stop &stop)
    {
        if (page() == stop.page && all() == stop.all) { setSearch({}); return; }
        if (!leave()) return;
        m_trail.resize(m_at + 1); m_trail.append(stop); ++m_at; show();
    }
    void setSearch(const QString &text) { m_search = text; Q_EMIT searched(); }
    QString name() const { const QString id = isDesktop(page()) ? QStringLiteral("kcm_wallpaper") : page(); return m_names.value(id, findPage(id).name()).toString(); }
    // False if the person wants to stay
    bool leave()
    {
        if (!m_module || !m_module->needsSave()) return true;
        QMessageBox ask(QMessageBox::Question, name(), QStringLiteral("Do you want to apply the changes you made in “%1”?").arg(name()), QMessageBox::Apply | QMessageBox::Discard | QMessageBox::Cancel, this);
        const int answer = ask.exec();
        if (answer == QMessageBox::Apply) m_module->save();
        return answer != QMessageBox::Cancel;
    }
    // The window's title already says where you are. A page keeps its own header while there are buttons in it, or a way back
    void plain(QWidget *w)
    {
        auto *quick = qobject_cast<QQuickWidget *>(w);
        if (!quick) quick = w->findChild<QQuickWidget *>();
        if (!quick || !quick->rootObject()) return;
        QQmlComponent component(quick->engine());
        component.setData(R"(import QtQuick
            Item {
                property var root
                readonly property var stack: root ? root.pageStack : null
                readonly property var buttons: stack && stack.currentItem && stack.currentItem.actions ? Array.from(stack.currentItem.actions).filter(a => a && a.visible) : []
                Binding { target: stack ? stack.globalToolBar : null; property: "style"; value: 4; when: stack && stack.depth === 1 && buttons.length === 0 }
            })", QUrl());
        if (QObject *helper = component.createWithInitialProperties({{QStringLiteral("root"), QVariant::fromValue<QObject *>(quick->rootObject())}})) helper->setParent(quick);
    }
    void show(bool first = false)
    {
        if (!first) setSearch({});
        delete m_frame; m_frame = nullptr; m_module = nullptr;
        const bool open = !page().isEmpty();
        if (open) {
            m_frame = new QWidget; auto *box = new QVBoxLayout(m_frame); box->setContentsMargins(0, 0, 0, 0);
            if (isDesktop(page())) { box->setSpacing(0); auto *tabs = view(QStringLiteral("Tabs.qml")); tabs->setFixedHeight(40); box->addWidget(tabs); }
            if (!ownPage(page()).isEmpty()) {
                box->addWidget(view(ownPage(page()))); m_buttons->hide();
            } else {
                m_module = KCModuleLoader::loadModule(findPage(page()), m_frame);
                QWidget *w = m_module->widget();
                if (w->findChild<QQuickWidget *>() || qobject_cast<QQuickWidget *>(w)) box->addWidget(w);
                else { auto *scroll = new QScrollArea; scroll->setWidgetResizable(true); scroll->setFrameShape(QFrame::NoFrame); scroll->setWidget(w); box->setContentsMargins(20, 14, 20, 0); box->addWidget(scroll); }
                plain(w);
                KCModule *module = m_module;
                auto look = [this, module] {
                    if (module != m_module) return;
                    const auto has = module->buttons();
                    m_defaults->setVisible(has & KCModule::Default); m_revert->setVisible(has & KCModule::Apply); m_apply->setVisible(has & KCModule::Apply);
                    m_buttons->setVisible(has & (KCModule::Apply | KCModule::Default));
                    m_apply->setEnabled(module->needsSave()); m_revert->setEnabled(module->needsSave());
                };
                connect(module, &KCModule::needsSaveChanged, this, look); connect(module, &KCModule::buttonsChanged, this, look);
                module->load(); look();
            }
            m_place->addWidget(m_frame);
        }
        m_holder->setVisible(open); m_grid->setVisible(!open);
        setWindowTitle(open ? name() : all() ? QStringLiteral("All Settings") : QStringLiteral("System Preferences"));
        // The grid has one size; the pages may be made larger
        if (open) {
            setMinimumSize(620, page() == QLatin1String("blur") ? 220 : 420); setMaximumSize(QWIDGETSIZE_MAX, QWIDGETSIZE_MAX);
            if (page() == QLatin1String("blur")) resize(Wide, 230);
            else if (page() == QLatin1String("effects")) { setMinimumSize(680, 480); if (m_first || !m_large) resize(m_size.expandedTo({860, 660})); }
            else if (m_first || !m_large) resize(m_size);
        } else {
            if (m_large) m_size = size();
            setFixedSize(Wide, High);
        }
        m_large = open && page() != QLatin1String("blur"); m_first = false;
        Q_EMIT moved();
    }

    const QString m_folder;
    QQmlEngine m_engine;
    QVariantMap m_names;
    QVariantList m_others;
    QList<Stop> m_trail;
    int m_at = 0;
    bool m_large = false, m_first = true;
    QSize m_size{820, 640};
    QString m_search;
    QQuickWidget *m_bar, *m_grid;
    QWidget *m_holder, *m_buttons, *m_frame = nullptr;
    QVBoxLayout *m_place;
    QPushButton *m_defaults, *m_revert, *m_apply;
    KCModule *m_module = nullptr;
};

int main(int argc, char **argv)
{
    if (qEnvironmentVariableIsEmpty("KDE_KIRIGAMI_FORMS_STYLE")) qputenv("KDE_KIRIGAMI_FORMS_STYLE", "flat");
    EffectPreview::prepare();
    QApplication app(argc, argv);
    EffectPreview::add();
    app.setOrganizationDomain(QStringLiteral("koroui.org"));
    app.setApplicationName(QStringLiteral("preferences"));
    app.setApplicationDisplayName({});
    app.setDesktopFileName(QStringLiteral("systemsettings")); // the icon in the Dock
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));
    const auto read = [](QCommandLineParser &args) {
        args.addOption({QStringLiteral("qml"), QStringLiteral("Folder with the window's files"), QStringLiteral("folder"), QDir::currentPath()});
        args.addPositionalArgument(QStringLiteral("page"), QStringLiteral("Settings page"));
    };
    QCommandLineParser args; read(args); args.addHelpOption(); args.process(app);
    KDBusService service(KDBusService::Unique);
    Preferences window(args.value(QStringLiteral("qml")));
    if (const QString page = args.positionalArguments().value(0); !page.isEmpty()) window.open(page);
    // Opened again: the same window comes to the front, at the page that was asked for
    QObject::connect(&service, &KDBusService::activateRequested, &window, [&](const QStringList &again) {
        QCommandLineParser more; read(more); more.parse(again);
        if (const QString page = more.positionalArguments().value(0); !page.isEmpty()) window.open(page);
        window.setWindowState(window.windowState() & ~Qt::WindowMinimized);
        KWindowSystem::updateStartupId(window.windowHandle()); KWindowSystem::activateWindow(window.windowHandle());
    });
    window.QWidget::show();
    return app.exec();
}
#include "main.moc"
