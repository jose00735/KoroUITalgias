// Dodge, as in Compiz: when a window comes to the front, the ones that covered it step aside, and go back behind it.
// KWin has changed the order already when it tells, so until halfway the others are lifted above the window once more.
"use strict";
let before = [];                  // the windows that could be seen, lowest first
const lifted = new Set();         // windows held above the one in front, until halfway
const moving = new Map();         // window: [its animations]

function counts(w) { return (w.normalWindow || w.dialog) && w.managed && !w.minimized && !w.deleted && !w.desktopWindow && !w.dock && w.onCurrentDesktop && w.visible; }
function snapshot() { return effects.stackingOrder.filter(counts); }
function overlap(a, b) { return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height; }
function put(w) { // back to its real place
    if (lifted.delete(w)) effects.setElevatedWindow(w, false);
}
function glass(w, on) { // KWin leaves out the blur of windows that are moved, unless it is told to
    if (!w.deleted) w.setData(Effect.WindowForceBlurRole, on ? true : null);
}
function stop(w) {
    if (!moving.has(w)) return;
    glass(w, false);
    moving.get(w).forEach(id => cancel(id));
    moving.delete(w);
    put(w);
}
function dodge(w, front) {
    stop(w);
    const a = w.geometry, b = front.geometry, gap = 12;
    // The shortest way out
    const ways = [[b.x - a.x - a.width - gap, 0], [b.x + b.width - a.x + gap, 0], [0, b.y - a.y - a.height - gap], [0, b.y + b.height - a.y + gap]];
    ways.sort((p, q) => Math.abs(p[0] + p[1]) - Math.abs(q[0] + q[1]));
    const time = animationTime(480);
    if (time < 20) return;
    effects.setElevatedWindow(w, true);
    lifted.add(w);
    glass(w, true);
    // This curve goes there and back again
    const step = animate({ window: w, duration: time, curve: QEasingCurve.SineCurve, animations: [{ type: Effect.Translation, from: { value1: 0, value2: 0 }, to: { value1: ways[0][0], value2: ways[0][1] } }] });
    const half = animate({ window: w, duration: time / 2, animations: [{ type: Effect.Opacity, from: 1, to: 1 }] });
    moving.set(w, step.concat(half));
}
effects.stackingOrderChanged.connect(() => {
    const now = snapshot(), old = before;
    before = now;
    if (effects.hasActiveFullScreenEffect || now.length < 2) return;
    const front = now[now.length - 1], was = old.indexOf(front);
    if (was < 0 || front.move || front.resize) return;      // new, or it was not to be seen
    for (const w of old.slice(was + 1)) {
        if (w === front || now.indexOf(w) < 0 || !overlap(w.geometry, front.geometry)) continue;
        if (w.transientFor() === front || front.transientFor() === w) continue;
        dodge(w, front);
    }
});
// KWin does not say which animation ended, but the first of the two is always the one that lasts half as long
effect.animationEnded.connect(w => {
    if (lifted.has(w)) put(w); else if (moving.delete(w)) glass(w, false);
});
effects.windowStartUserMovedResized && effects.windowStartUserMovedResized.connect(stop);
effects.desktopChanged.connect(() => { Array.from(moving.keys()).forEach(stop); before = snapshot(); });
effects.windowAdded.connect(() => { before = snapshot(); });
effects.windowClosed.connect(w => { stop(w); before = before.filter(o => o !== w); });
effects.windowDeleted.connect(w => { lifted.delete(w); moving.delete(w); before = before.filter(o => o !== w); });
before = snapshot();
