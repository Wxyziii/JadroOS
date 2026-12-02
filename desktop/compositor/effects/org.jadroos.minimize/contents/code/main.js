// JadroOS window motion: minimizing, restoring, opening and closing windows.
//
// Minimize: the window glides to its Dock icon, shrinking and fading on the way. Restore is the
// reverse. The Dock publishes every window's icon rectangle through KDE's task model, which KWin
// exposes as window.iconGeometry; without one the window goes to the bottom center of its screen.
// Interrupting one with the other plays the running animation backwards from where it is.
// Close: the window shrinks slightly in place and fades out. Open is the reverse. The effect
// grabs those windows, so KWin's own open/close effect (Scale) leaves them alone.
// Reduce motion (kwinrc [Effect-org.jadroos.minimize] ReduceMotion, written by the shell) turns
// all of them into a short fade in place.
"use strict";

const jadroMinimize = {
    // From desktop/design-system/tokens.json (tests check they match): motion.duration.window
    // for the move, motion.duration.fast for the cross-fade, size.dockIcon for the fallback.
    moveDuration: 400,
    fadeDuration: 150,
    toggleDuration: 200, // motion.duration.normal: open and close
    fallbackIconSize: 56,
    closedScale: 0.92,

    reduceMotion: false,
    // Running animation per window: { ids, kind: "minimize" | "restore" }.
    running: new Map(),

    loadConfig() {
        this.reduceMotion = String(effect.readConfig("ReduceMotion", false)) === "true";
    },

    // Where the window goes: its Dock icon, else a Dock-icon-sized spot at the bottom center
    // of its screen. null when there is nowhere to go.
    target(window) {
        const icon = window.iconGeometry;
        if (icon && icon.width > 0 && icon.height > 0)
            return icon;
        const screen = window.screen ? window.screen.geometry : null;
        if (!screen || screen.width <= 0 || screen.height <= 0)
            return null;
        const size = this.fallbackIconSize;
        return { x: screen.x + (screen.width - size) / 2, y: screen.y + screen.height - size, width: size, height: size };
    },

    // Size and translation that put the window over `rect`. Size scales around the window's
    // center, so the translation moves center to center. The window keeps its aspect ratio
    // and fits inside the icon.
    shrunk(windowRect, rect) {
        const scale = Math.min(rect.width / windowRect.width, rect.height / windowRect.height);
        return {
            width: windowRect.width * scale,
            height: windowRect.height * scale,
            dx: rect.x + rect.width / 2 - (windowRect.x + windowRect.width / 2),
            dy: rect.y + rect.height / 2 - (windowRect.y + windowRect.height / 2)
        };
    },

    // With Reduce motion everything is a short fade. The shell then also sets KDE's animation
    // speed to instant, so at that speed the fade keeps its own duration.
    time(normal) {
        return this.reduceMotion ? (animationTime(this.fadeDuration) || this.fadeDuration) : animationTime(normal);
    },

    // The animation for a minimize (from the window to the target) or a restore (back), as one
    // animate() call. Everything a transition changes is in that one call: separate calls run
    // on separate timelines, and when a fade ended before the move (seen in the nested
    // session) the window popped back fully visible for the rest of the way.
    animations(window, minimizing) {
        const duration = this.time(this.moveDuration);
        if (duration <= 0)
            return null;
        const fade = { type: Effect.Opacity, from: minimizing ? 1.0 : 0.0, to: minimizing ? 0.0 : 1.0 };
        if (this.reduceMotion)
            return { duration: duration, curve: QEasingCurve.Linear, list: [fade] };
        const target = this.target(window);
        if (!target)
            return null;
        const w = window.geometry;
        const s = this.shrunk(w, target);
        const full = { size: { value1: w.width, value2: w.height }, offset: { value1: 0, value2: 0 } };
        const small = { size: { value1: s.width, value2: s.height }, offset: { value1: s.dx, value2: s.dy } };
        const from = minimizing ? full : small;
        const to = minimizing ? small : full;
        // Minimizing starts and lands softly, and the window is still solid while it picks up
        // speed; restoring appears quickly and settles.
        fade.curve = minimizing ? QEasingCurve.InQuad : QEasingCurve.OutCubic;
        return {
            duration: duration,
            curve: minimizing ? QEasingCurve.InOutCubic : QEasingCurve.OutCubic,
            list: [{ type: Effect.Size, from: from.size, to: to.size }, { type: Effect.Translation, from: from.offset, to: to.offset }, fade]
        };
    },

    transition(window, minimizing) {
        if (effects.hasActiveFullScreenEffect)
            return;
        const kind = minimizing ? "minimize" : "restore";
        const previous = this.running.get(window);
        if (previous) {
            // Interrupted: play the running animation the other way from where it is.
            const forward = previous.kind === kind;
            if (redirect(previous.ids, forward ? Effect.Forward : Effect.Backward))
                return;
            cancel(previous.ids);
            this.running.delete(window);
        }
        const a = this.animations(window, minimizing);
        if (!a)
            return;
        const ids = animate({ window: window, duration: a.duration, curve: a.curve, keepAlive: false, animations: a.list });
        // One id per animation (animate() returns a bare id for a single one).
        this.running.set(window, { ids: [].concat(ids), kind: kind });
    },

    // The transition is over when its last animation ends. KWin 6.8 reports that once per
    // window with id 0; an id that's one of ours ends just that animation.
    ended(window, id) {
        const r = this.running.get(window);
        if (!r)
            return;
        r.ids = id ? r.ids.filter(i => i !== id) : [];
        if (r.ids.length === 0)
            this.running.delete(window);
    },

    // App windows and dialogs; not menus, tooltips or the shell's own surfaces (Dock, bars).
    opensAndCloses(window) {
        if (window.hasDecoration)
            return true;
        if (window.popupWindow || window.lockScreen || window.outline || !window.managed)
            return false;
        if (String(window.windowClass).includes("org.quickshell"))
            return false;
        return window.normalWindow || window.dialog;
    },
    toggle(window, opening) {
        if (effects.hasActiveFullScreenEffect || !window.visible || !this.opensAndCloses(window))
            return;
        if (!opening && window.skipsCloseAnimation)
            return;
        const role = opening ? Effect.WindowAddedGrabRole : Effect.WindowClosedGrabRole;
        const duration = this.time(this.toggleDuration);
        if (duration <= 0 || !effect.grab(window, role))
            return;
        if (!opening && window.jadroOpening) {
            cancel(window.jadroOpening);
            delete window.jadroOpening;
        }
        const list = [opening ? { type: Effect.Opacity, from: 0.0 } : { type: Effect.Opacity, to: 0.0 }];
        if (!this.reduceMotion)
            list.push(opening ? { type: Effect.Scale, from: this.closedScale } : { type: Effect.Scale, to: this.closedScale });
        const ids = animate({ window: window, duration: duration,
            curve: this.reduceMotion ? QEasingCurve.Linear : QEasingCurve.OutCubic, animations: list });
        if (opening)
            window.jadroOpening = ids;
    },

    watch(window) {
        window.minimizedChanged.connect(() => jadroMinimize.transition(window, window.minimized));
    },

    init() {
        this.loadConfig();
        effect.configChanged.connect(() => jadroMinimize.loadConfig());
        effect.animationEnded.connect((window, id) => jadroMinimize.ended(window, id));
        effects.windowDeleted.connect((window) => jadroMinimize.running.delete(window));
        effects.windowAdded.connect((window) => {
            jadroMinimize.watch(window);
            jadroMinimize.toggle(window, true);
        });
        effects.windowClosed.connect((window) => jadroMinimize.toggle(window, false));
        for (const window of effects.stackingOrder)
            this.watch(window);
    }
};

jadroMinimize.init();
