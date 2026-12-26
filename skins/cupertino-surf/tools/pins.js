// Prints the programs pinned to this skin's taskbar or Dock; with "wanted" it pins those instead.
panels().forEach(function (p) {
    var mine = p.widgets("org.cupertinosurf.dock").concat(p.widgets("org.koroui.seven.start").length ? p.widgets("org.kde.plasma.icontasks") : []);
    mine.forEach(function (w) {
        w.currentConfigGroup = ["General"];
        if (typeof wanted != "undefined") { w.writeConfig("launchers", wanted); w.reloadConfig(); } else print("pins " + String(w.readConfig("launchers")) + "\n");
    });
});
