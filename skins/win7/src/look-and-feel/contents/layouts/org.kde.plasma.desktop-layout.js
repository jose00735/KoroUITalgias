// One taskbar at the bottom, and the gauges on the desktop.
var bar = new Panel;
bar.location = "bottom"; bar.height = 40; bar.floating = false; bar.lengthMode = "fill"; bar.hiding = "none";
var start = bar.addWidget("org.koroui.seven.start"); start.globalShortcut = "Alt+F1";
var search = bar.addWidget("org.koroui.seven.search"); search.globalShortcut = "Meta+Space";
var tasks = bar.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", ["preferred://browser", "preferred://filemanager", "applications:vlc.desktop"]);
tasks.writeConfig("iconSpacing", 4); tasks.writeConfig("maxStripes", 1); tasks.writeConfig("indicateAudioStreams", true);
bar.addWidget("org.kde.plasma.systemtray");
bar.addWidget("org.koroui.seven.clock");
bar.addWidget("org.koroui.seven.showdesktop");
var all = desktops();
for (var i = 0; i < all.length; i++) all[i].wallpaperPlugin = "org.kde.image";
if (all.length) { var g = screenGeometry(all[0].screen); all[0].addWidget("org.koroui.gauges", g.width - 270, 20, 250, 146); }
