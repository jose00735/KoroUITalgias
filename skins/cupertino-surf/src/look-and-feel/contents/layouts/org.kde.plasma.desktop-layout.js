// Menu bar on top, glass dock at the bottom.
var bar = new Panel;
bar.location = "top"; bar.height = 24; bar.floating = false;
bar.addWidget("org.cupertinosurf.applemenu");
bar.addWidget("org.kde.plasma.appmenu");
bar.addWidget("org.kde.plasma.panelspacer");
bar.addWidget("org.kde.plasma.systemtray");
var clock = bar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("dateFormat", "custom"); clock.writeConfig("customDateFormat", "ddd"); clock.writeConfig("dateDisplayFormat", 1);
clock.writeConfig("autoFontAndSize", false); clock.writeConfig("fontFamily", "Inter"); clock.writeConfig("fontWeight", 400); clock.writeConfig("fontSize", 10);
var spotlight = bar.addWidget("org.cupertinosurf.spotlight"); spotlight.globalShortcut = "Meta+Space";

var dock = new Panel;
dock.location = "bottom"; dock.height = 64; dock.floating = false;
dock.lengthMode = "fit"; dock.alignment = "center"; dock.hiding = "dodgewindows";
var icons = dock.addWidget("org.cupertinosurf.dock");
icons.currentConfigGroup = ["General"];
icons.writeConfig("launchers", ["preferred://filemanager", "preferred://browser", "applications:org.kde.kate.desktop", "applications:org.kde.gwenview.desktop", "applications:Alacritty.desktop", "applications:org.kde.discover.desktop", "applications:systemsettings.desktop"]);

var all = desktops();
for (var i = 0; i < all.length; i++) all[i].wallpaperPlugin = "org.kde.image";
