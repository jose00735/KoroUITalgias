// Swaps our launcher button for the Apple menu and our dock's separate widgets for the magnifying one. Safe to run twice.
// Only touches panels made by this theme. Prints "panel-id order" lines; the caller saves the order while Plasma is stopped.
panels().forEach(function (p) {
    var first = null, last = null, old = p.widgets().map(function (w) { return w.id; }), gone = [];
    if (p.location == "top") p.widgets("org.kde.plasma.kickoff").forEach(function (k) {
        k.currentConfigGroup = ["General"];
        if (k.readConfig("icon") != "start-here-cupertino") return;
        var m = p.addWidget("org.cupertinosurf.applemenu");
        if (m) { first = m.id; gone.push(k.id); k.remove(); }
    });
    // Spotlight goes to the right end, with Meta+Space as its key
    if (p.location == "top" && (first !== null || p.widgets("org.cupertinosurf.applemenu").length) && !p.widgets("org.cupertinosurf.spotlight").length) {
        var s = p.addWidget("org.cupertinosurf.spotlight");
        if (s) { last = s.id; s.globalShortcut = "Meta+Space"; }
    }
    if (p.location == "bottom" && p.widgets("org.kde.plasma.icontasks").length == 1 && p.widgets("org.kde.plasma.trash").length
        && !p.widgets("org.kde.plasma.systemtray").length && !p.widgets("org.cupertinosurf.dock").length) {
        var d = p.addWidget("org.cupertinosurf.dock");
        if (d) {
            var t = p.widgets("org.kde.plasma.icontasks")[0];
            t.currentConfigGroup = ["General"]; d.currentConfigGroup = ["General"];
            d.writeConfig("launchers", t.readConfig("launchers"));
            first = d.id; gone.push(t.id); t.remove();
            p.widgets("org.kde.plasma.trash").forEach(function (w) { gone.push(w.id); w.remove(); });
            p.widgets("org.kde.plasma.kickerdash").forEach(function (w) {
                w.currentConfigGroup = ["General"];
                if (w.readConfig("customButtonImage") == "launchpad") { gone.push(w.id); w.remove(); }
            });
        }
    }
    p.currentConfigGroup = ["General"];
    var order = String(p.readConfig("AppletOrder") || "").split(/[;,]/).filter(function (i) { return old.indexOf(Number(i)) >= 0; }).map(Number);
    old.forEach(function (i) { if (order.indexOf(i) < 0) order.push(i); });
    order = order.filter(function (i) { return gone.indexOf(i) < 0; });
    if (first !== null) order.unshift(first);
    if (last !== null) order.push(last);
    if (first !== null || last !== null) print(p.id + " " + order.join(";") + "\n");
});
