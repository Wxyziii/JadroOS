// JadroOS minimize to Dock (T2.4), Scale style: a minimized window shrinks into its Dock icon
// and a restored one grows back out of it, like the reference's "Scale" minimize effect.
//
// The session's default is KWin's Magic Lamp (Genie style, same Dock icon targets). The shell
// switches to this effect when Reduce motion is on, where it cross-fades (see the README).
//
// Motion follows Apple's guidance: brief, starting the moment it's asked for (an ease-out that
// approximates a critically damped spring, no slow wind-up), interruptible, and optional.
//
// The Dock publishes every window's icon rectangle through KDE's task model, which KWin
// exposes as window.iconGeometry; the window shrinks to fit inside it and, since the Dock is
// drawn above windows, ends up behind it. Without one (no Dock running, or an app the Dock
// doesn't show) the window shrinks toward the bottom center of its screen and fades out.
// Reduce motion (kwinrc [Effect-org.jadroos.minimize] ReduceMotion, written by the shell)
// turns both into a cross-fade. A minimize or restore that interrupts the other reverses the
// running animation from where it is instead of jumping.
"use strict";

const jadroMinimize = {
    // From desktop/design-system/tokens.json (tests check they match): motion.duration.window
    // for the move, motion.duration.fast for the cross-fade, size.dockIcon for the fallback.
    moveDuration: 400,
    fadeDuration: 150,
    fallbackIconSize: 56,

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
            return { rect: icon, docked: true };
        const screen = window.screen ? window.screen.geometry : null;
        if (!screen || screen.width <= 0 || screen.height <= 0)
            return null;
        const size = this.fallbackIconSize;
        return {
            rect: { x: screen.x + (screen.width - size) / 2, y: screen.y + screen.height - size, width: size, height: size },
            docked: false
        };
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

    // The animation for a minimize (from the window to the target) or a restore (back), as one
    // animate() call. Everything a transition changes is in that one call: separate calls run
    // on separate timelines, and when a fade ended before the move (seen in the nested
    // session) the window popped back fully visible for the rest of the way.
    animations(window, minimizing) {
        // Reduce motion also sets KDE's animation speed to instant (the shell does), so at that
        // speed the cross-fade keeps its own duration rather than scaling to nothing.
        const duration = this.reduceMotion
            ? (animationTime(this.fadeDuration) || this.fadeDuration)
            : animationTime(this.moveDuration);
        if (duration <= 0)
            return null;
        const fade = { type: Effect.Opacity, from: minimizing ? 1.0 : 0.0, to: minimizing ? 0.0 : 1.0 };
        if (this.reduceMotion)
            return { duration: duration, curve: QEasingCurve.Linear, list: [fade] };
        const target = this.target(window);
        if (!target)
            return null;
        const w = window.geometry;
        const s = this.shrunk(w, target.rect);
        const full = { size: { value1: w.width, value2: w.height }, offset: { value1: 0, value2: 0 } };
        const small = { size: { value1: s.width, value2: s.height }, offset: { value1: s.dx, value2: s.dy } };
        const from = minimizing ? full : small;
        const to = minimizing ? small : full;
        const list = [{ type: Effect.Size, from: from.size, to: to.size }, { type: Effect.Translation, from: from.offset, to: to.offset }];
        // Into a Dock icon the window stays opaque: the Dock is drawn above windows, so it ends
        // up behind its icon. With no icon to land on it fades as it goes.
        if (!target.docked)
            list.push(fade);
        // Both ways: moving at once and settling softly (tokens motion.easing.decelerate).
        return { duration: duration, curve: QEasingCurve.OutCubic, list: list };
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

    watch(window) {
        window.minimizedChanged.connect(() => jadroMinimize.transition(window, window.minimized));
    },

    init() {
        this.loadConfig();
        effect.configChanged.connect(() => jadroMinimize.loadConfig());
        effect.animationEnded.connect((window, id) => jadroMinimize.ended(window, id));
        effects.windowDeleted.connect((window) => jadroMinimize.running.delete(window));
        effects.windowAdded.connect((window) => jadroMinimize.watch(window));
        for (const window of effects.stackingOrder)
            this.watch(window);
    }
};

jadroMinimize.init();
