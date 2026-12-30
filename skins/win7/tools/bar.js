// Taskbars of this skin: button size, and the magnifier on those from before 1.6. Safe to run twice.
panels().forEach(function (p) {
    if (!p.widgets("org.koroui.seven.start").length) return;
    var start = p.widgets("org.koroui.seven.start")[0]; start.currentConfigGroup = ["General"];
    // Only once, so it stays away if you remove it
    if (String(start.readConfig("searchAdded", "")) !== "true") {
        if (!p.widgets("org.koroui.seven.search").length) {
            var s = p.addWidget("org.koroui.seven.search");
            if (s) { s.globalShortcut = "Meta+Space"; try { s.index = start.index + 1; } catch (e) {} }
        }
        start.writeConfig("searchAdded", "true");
    }
    p.widgets("org.kde.plasma.icontasks").forEach(function (t) { t.currentConfigGroup = ["General"]; t.writeConfig("iconSpacing", 4); });
});
print("done");
