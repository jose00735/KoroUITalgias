// Disks and gauges on the desktop, once: what you remove or move stays that way.
var all = desktops();
if (all.length) {
    var d = all[0], g = screenGeometry(d.screen);
    if (!d.widgets("org.cupertinosurf.volumes").length) d.addWidget("org.cupertinosurf.volumes", g.width - 128, 34, 112, 560);
    if (!d.widgets("org.koroui.gauges").length) d.addWidget("org.koroui.gauges", g.width - 128 - 280, 40, 264, 150);
    print("done");
}
