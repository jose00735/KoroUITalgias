// KWin does not paint what is behind the solid part of a window, but the blur of the glass frame around it reads a little
// of that too. It found leftovers of older pictures there, so title bars blinked as soon as something moved behind them.
// A window that is not completely solid (here 99.99 %) does not hide anything, so the blur always finds the right picture.
"use strict";
const held = new Map();
function wanted(window) { return window.hasDecoration && !window.fullScreen && !window.deleted && !window.minimized && window.onCurrentDesktop && (window.normalWindow || window.dialog); }
function release(window) { if (held.has(window)) { cancel(held.get(window)); held.delete(window); } }
function check(window) {
    const has = held.has(window);
    if (wanted(window) === has) return;
    if (has) { release(window); return; }
    held.set(window, set({ window: window, duration: 1, animations: [{ type: Effect.Opacity, from: 0.9999, to: 0.9999 }] }));
}
function watch(window) {
    window.windowDecorationChanged.connect(() => check(window));
    window.windowFullScreenChanged.connect(() => check(window));
    window.minimizedChanged.connect(() => check(window));
    window.windowDesktopsChanged.connect(() => check(window));
    check(window);
}
effects.windowAdded.connect(watch);
// An effect that holds a window keeps its picture on the screen, even when it is closed, minimized or on another desktop
effects.windowClosed.connect(release);
effects.desktopChanged.connect(() => effects.stackingOrder.forEach(check));
effects.windowDeleted.connect(window => held.delete(window));
effects.stackingOrder.forEach(watch);
