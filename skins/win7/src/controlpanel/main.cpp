// Control Panel: one window for all of KDE's settings pages, with an address bar, Back and Forward like in Windows 7.
//   koroui-control-panel [--qml FOLDER] [PAGE]     PAGE is a settings page such as kcm_mouse, blur or effects
#include "../../../../widgets/compiz/preview/item.h"
#include <KCModule>
#include <KCModuleLoader>
#include <KPluginMetaData>
#include <KWindowEffects>
#include <QApplication>
#include <QCloseEvent>
#include <QCommandLineParser>
#include <QDir>
#include <QFile>
#include <QHBoxLayout>
#include <QIcon>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMessageBox>
#include <QProcess>
#include <QPushButton>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWidget>
#include <QScrollArea>
#include <QTimer>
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

// The pages that are not KDE's: Blur.qml and Effects.qml, which also is the page of the screen saver
static bool isOwn(const QString &id) { return id == QLatin1String("blur") || id == QLatin1String("effects") || id == QLatin1String("saver"); }

class Panel : public QWidget
{
    Q_OBJECT
    Q_PROPERTY(QVariantList categories MEMBER m_categories CONSTANT)
    Q_PROPERTY(QVariantList all MEMBER m_all CONSTANT)
    Q_PROPERTY(int category READ category NOTIFY moved)        // -1 the first page
    Q_PROPERTY(QString page READ page NOTIFY moved)            // the settings page that is open, or nothing
    Q_PROPERTY(QString pageName READ pageName NOTIFY moved)
    Q_PROPERTY(bool canBack READ canBack NOTIFY moved)
    Q_PROPERTY(bool canForward READ canForward NOTIFY moved)
    Q_PROPERTY(QString search MEMBER m_search NOTIFY searched)
    Q_PROPERTY(bool icons MEMBER m_icons NOTIFY moved)         // View by: icons instead of categories
    Q_PROPERTY(QColor glass MEMBER m_glass CONSTANT)
    Q_PROPERTY(bool front READ isActiveWindow NOTIFY fronted)
public:
    Panel(const QString &folder, const QString &first)
        : m_folder(folder)
    {
        setWindowTitle(QStringLiteral("Control Panel"));
        setWindowIcon(QIcon::fromTheme(QStringLiteral("preferences-system")));
        setAttribute(Qt::WA_TranslucentBackground);
        resize(960, 660); setMinimumSize(680, 460);
        m_trail.append({-1, {}, false});
        read(folder);
        auto *rows = new QVBoxLayout(this); rows->setContentsMargins(0, 0, 0, 0); rows->setSpacing(0);
        m_header = view(folder + QStringLiteral("/Header.qml")); m_header->setFixedHeight(38); rows->addWidget(m_header);
        m_header->setAttribute(Qt::WA_AlwaysStackOnTop);
        auto *body = new QWidget; body->setAutoFillBackground(true);
        QPalette white = body->palette(); white.setColor(QPalette::Window, Qt::white); body->setPalette(white);
        rows->addWidget(body, 1);
        auto *columns = new QHBoxLayout(body); columns->setContentsMargins(0, 0, 0, 0); columns->setSpacing(0);
        m_side = view(folder + QStringLiteral("/Side.qml")); m_side->setFixedWidth(202); columns->addWidget(m_side);
        m_list = view(folder + QStringLiteral("/List.qml")); columns->addWidget(m_list, 1);
        m_holder = new QWidget; columns->addWidget(m_holder, 1);
        auto *inner = new QVBoxLayout(m_holder); inner->setContentsMargins(0, 0, 0, 0); inner->setSpacing(0);
        m_place = new QVBoxLayout; inner->addLayout(m_place, 1);
        m_buttons = new QWidget; inner->addWidget(m_buttons);
        m_buttons->setObjectName(QStringLiteral("buttons"));
        QPalette pale = m_buttons->palette(); pale.setColor(QPalette::Window, QColor(0xf0, 0xf0, 0xf0)); m_buttons->setPalette(pale); m_buttons->setAutoFillBackground(true);
        auto *row = new QHBoxLayout(m_buttons); row->setContentsMargins(12, 9, 12, 9);
        auto button = [&](const char *text, auto what) { auto *b = new QPushButton(QLatin1String(text)); b->setMinimumWidth(86); connect(b, &QPushButton::clicked, this, what); return b; };
        m_defaults = button("Restore defaults", [this] { if (m_module) m_module->defaults(); });
        auto *ok = button("OK", [this] { if (m_module && m_module->needsSave()) m_module->save(); up(); });
        auto *cancel = button("Cancel", [this] { m_discard = true; up(); m_discard = false; });
        m_apply = button("Apply", [this] { if (m_module) m_module->save(); });
        row->addWidget(m_defaults); row->addStretch(); row->addWidget(ok); row->addWidget(cancel); row->addWidget(m_apply);
        show(true);
        if (!first.isEmpty()) run(first);
    }
    int category() const { return m_trail[m_at].category; }
    QString page() const { return m_trail[m_at].page; }
    QString pageName() const { return page().isEmpty() ? QString() : m_names.value(page(), findPage(page()).name()); }
    bool canBack() const { return m_at > 0; }
    bool canForward() const { return m_at + 1 < m_trail.size(); }

    Q_INVOKABLE void back() { if (canBack() && leave()) { --m_at; show(); } }
    Q_INVOKABLE void forward() { if (canForward() && leave()) { ++m_at; show(); } }
    Q_INVOKABLE void home() { go({-1, {}, m_icons}); }
    Q_INVOKABLE void open(int category) { go({category, {}, false}); }
    Q_INVOKABLE void viewBy(bool icons) { go({-1, {}, icons}); }
    // A settings page, or a program if it starts with "!"
    Q_INVOKABLE void run(const QString &what)
    {
        if (what.startsWith(QLatin1Char('!'))) { QProcess::startDetached(QStringLiteral("/bin/sh"), {QStringLiteral("-c"), what.mid(1)}); return; }
        if (isOwn(what) || findPage(what).isValid()) go({m_home.value(what, category()), what, false});
    }
    Q_INVOKABLE void effects() { run(QStringLiteral("kcm_kwin_effects")); }
Q_SIGNALS:
    void moved();
    void searched();
    void fronted();

protected:
    void closeEvent(QCloseEvent *event) override { event->setAccepted(leave()); }
    void showEvent(QShowEvent *event) override { QWidget::showEvent(event); QTimer::singleShot(0, this, &Panel::blur); }
    void resizeEvent(QResizeEvent *event) override { QWidget::resizeEvent(event); blur(); }
    void changeEvent(QEvent *event) override { QWidget::changeEvent(event); if (event->type() == QEvent::ActivationChange) Q_EMIT fronted(); }
    void mousePressEvent(QMouseEvent *event) override
    {
        if (event->button() == Qt::BackButton) back();
        if (event->button() == Qt::ForwardButton) forward();
    }

private:
    struct Stop { int category; QString page; bool icons; };
    QQuickWidget *view(const QString &file)
    {
        auto *v = new QQuickWidget(&m_engine, this);
        v->setResizeMode(QQuickWidget::SizeRootObjectToView);
        v->setClearColor(Qt::transparent);
        m_engine.rootContext()->setContextProperty(QStringLiteral("panel"), this);
        v->setSource(QUrl::fromLocalFile(file));
        return v;
    }
    void blur()
    {
        if (windowHandle()) KWindowEffects::enableBlurBehind(windowHandle(), true, QRect(0, 0, width(), m_header->height()));
    }
    // pages.json: the categories; every page that is not in it goes to the category that fits it best
    void read(const QString &folder)
    {
        QFile file(folder + QStringLiteral("/pages.json")), tint(folder + QStringLiteral("/glass"));
        if (tint.open(QIODevice::ReadOnly)) m_glass = QColor(QString::fromLatin1(tint.readAll()).trimmed());
        if (!file.open(QIODevice::ReadOnly)) return;
        const QJsonObject all = QJsonDocument::fromJson(file.readAll()).object();
        const QJsonObject homes = all[QStringLiteral("elsewhere")].toObject();
        QList<QVariantList> items;
        QStringList hidden; for (const auto &h : all[QStringLiteral("hidden")].toArray()) hidden << h.toString();
        const QJsonArray categories = all[QStringLiteral("categories")].toArray();
        auto works = [](const QString &go) { return go.startsWith(QLatin1Char('!')) || isOwn(go) || findPage(go).isValid(); };
        for (const auto &value : categories) {
            QVariantList mine;
            for (const auto &entry : value[QStringLiteral("items")].toArray()) {
                QVariantMap item = entry.toObject().toVariantMap(); const QString go = item[QStringLiteral("go")].toString();
                if (!works(go)) continue;
                QVariantList tasks;
                for (const auto &task : entry[QStringLiteral("tasks")].toArray()) if (works(task[1].toString())) tasks << QVariant(task.toArray().toVariantList());
                item[QStringLiteral("tasks")] = tasks;
                if (!item.contains(QStringLiteral("icon"))) item[QStringLiteral("icon")] = findPage(go).iconName();
                m_names.insert(go, item[QStringLiteral("name")].toString()); m_home.insert(go, items.size());
                mine << item;
            }
            items << mine;
        }
        QList<KPluginMetaData> found = KPluginMetaData::findPlugins(QStringLiteral("plasma/kcms/systemsettings"));
        found += KPluginMetaData::findPlugins(QStringLiteral("plasma/kcms/systemsettings_qwidgets"));
        for (const KPluginMetaData &page : std::as_const(found)) {
            if (m_names.contains(page.pluginId()) || hidden.contains(page.pluginId()) || page.name().isEmpty()) continue;
            const QString kind = page.value(QStringLiteral("X-KDE-System-Settings-Parent-Category"));
            if (kind.isEmpty()) continue;
            int at = 0; for (auto it = homes.begin(); it != homes.end(); ++it) if (kind.startsWith(it.key())) at = it.value().toInt();
            m_home.insert(page.pluginId(), at); m_names.insert(page.pluginId(), page.name());
            items[at] << QVariantMap{{QStringLiteral("name"), page.name()}, {QStringLiteral("icon"), page.iconName()}, {QStringLiteral("go"), page.pluginId()},
                                     {QStringLiteral("words"), page.value(QStringLiteral("X-KDE-Keywords"))}, {QStringLiteral("about"), page.description()}, {QStringLiteral("tasks"), QVariantList()}};
        }
        for (int i = 0; i < categories.size(); ++i) {
            QVariantMap c = categories[i].toObject().toVariantMap(); c[QStringLiteral("items")] = items[i]; m_categories << c; m_all += items[i];
            QVariantList links; for (const auto &t : categories[i][QStringLiteral("links")].toArray()) if (works(t[1].toString())) links << QVariant(t.toArray().toVariantList());
            m_categories.last() = [&] { c[QStringLiteral("links")] = links; return c; }();
        }
        std::sort(m_all.begin(), m_all.end(), [](const QVariant &a, const QVariant &b) { return a.toMap()[QStringLiteral("name")].toString().localeAwareCompare(b.toMap()[QStringLiteral("name")].toString()) < 0; });
    }
    void go(const Stop &stop)
    {
        const Stop now = m_trail[m_at];
        if (now.category == stop.category && now.page == stop.page && now.icons == stop.icons) { setSearch({}); return; }
        if (!leave()) return;
        m_trail.resize(m_at + 1); m_trail.append(stop); ++m_at; show();
    }
    void up() { if (canBack()) back(); else home(); }
    void setSearch(const QString &text) { m_search = text; Q_EMIT searched(); }
    // False if the person wants to stay
    bool leave()
    {
        if (!m_module || m_discard || !m_module->needsSave()) return true;
        QMessageBox ask(QMessageBox::Question, pageName(), QStringLiteral("Do you want to save the changes you made here?"), QMessageBox::Save | QMessageBox::Discard | QMessageBox::Cancel, this);
        const int answer = ask.exec();
        if (answer == QMessageBox::Save) m_module->save();
        return answer != QMessageBox::Cancel;
    }
    void show(bool first = false)
    {
        m_icons = m_trail[m_at].icons;
        if (!first) setSearch({});
        delete m_frame; m_frame = nullptr; m_module = nullptr;
        if (isOwn(page())) {
            m_frame = view(m_folder + (page() == QLatin1String("blur") ? QStringLiteral("/Blur.qml") : QStringLiteral("/Effects.qml"))); m_place->addWidget(m_frame); m_buttons->hide(); // works at once, so nothing to apply
        } else if (!page().isEmpty()) {
            m_frame = new QWidget; auto *box = new QVBoxLayout(m_frame); box->setContentsMargins(0, 0, 0, 0);
            m_module = KCModuleLoader::loadModule(findPage(page()), m_frame);
            QWidget *w = m_module->widget();
            if (w->findChild<QQuickWidget *>() || qobject_cast<QQuickWidget *>(w)) box->addWidget(w);
            else { auto *scroll = new QScrollArea; scroll->setWidgetResizable(true); scroll->setFrameShape(QFrame::NoFrame); scroll->setWidget(w); box->setContentsMargins(10, 8, 4, 0); box->addWidget(scroll); }
            m_place->addWidget(m_frame);
            KCModule *module = m_module;
            auto look = [this, module] {
                if (module != m_module) return;
                const auto has = module->buttons();
                m_defaults->setVisible(has & KCModule::Default); m_buttons->setVisible(has & (KCModule::Apply | KCModule::Default)); m_apply->setEnabled(module->needsSave());
            };
            connect(module, &KCModule::needsSaveChanged, this, look); connect(module, &KCModule::buttonsChanged, this, look);
            module->load(); look();
        }
        m_side->setVisible(category() >= 0 || !page().isEmpty());
        m_holder->setVisible(!page().isEmpty()); m_list->setVisible(page().isEmpty());
        Q_EMIT moved();
    }

    QString m_folder;
    QQmlEngine m_engine;
    QVariantList m_categories, m_all;
    QHash<QString, QString> m_names;
    QHash<QString, int> m_home;
    QList<Stop> m_trail;
    int m_at = 0;
    bool m_icons = false, m_discard = false;
    QString m_search;
    QColor m_glass = QColor(0x74, 0xb8, 0xfc);
    QQuickWidget *m_header, *m_side, *m_list;
    QWidget *m_holder, *m_buttons, *m_frame = nullptr;
    QVBoxLayout *m_place;
    QPushButton *m_defaults, *m_apply;
    KCModule *m_module = nullptr;
};

int main(int argc, char **argv)
{
    EffectPreview::prepare();
    QApplication app(argc, argv);
    EffectPreview::add();
    app.setApplicationName(QStringLiteral("koroui-control-panel"));
    app.setApplicationDisplayName(QStringLiteral("Control Panel"));
    app.setDesktopFileName(QStringLiteral("org.koroui.seven.controlpanel"));
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));
    QCommandLineParser args; const QCommandLineOption qml(QStringLiteral("qml"), QStringLiteral("Folder with the window's files"), QStringLiteral("folder"), QDir::currentPath());
    args.addOption(qml); args.addPositionalArgument(QStringLiteral("page"), QStringLiteral("Settings page")); args.addHelpOption(); args.process(app);
    // QMessageBox, buttons and the pages decide themselves how a window title looks; this one only says where you are
    app.setApplicationDisplayName({});
    Panel window(args.value(qml), args.positionalArguments().value(0));
    window.QWidget::show();
    return app.exec();
}
#include "main.moc"
