// Taskbars of this skin: button size. Safe to run twice.
panels().forEach(function (p) {
    if (!p.widgets("org.koroui.seven.start").length) return;
    p.widgets("org.kde.plasma.icontasks").forEach(function (t) { t.currentConfigGroup = ["General"]; t.writeConfig("iconSpacing", 4); });
});
print("done");
