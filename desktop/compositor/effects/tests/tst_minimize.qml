// Unit tests for the minimize-to-Dock effect (org.jadroos.minimize/contents/code/main.js).
// The script runs as KWin would run it, with stand-ins for KWin's effect API that record the
// animations it asks for.
//
//   QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
//       /usr/lib/qt6/bin/qmltestrunner -input desktop/compositor/effects/tests
//
// QML_XHR_ALLOW_FILE_READ lets the test read main.js (and tokens.json) from disk.
import QtQuick
import QtTest

TestCase {
    id: test
    name: "MinimizeEffect"

    function readFile(relative: string): string {
        const xhr = new XMLHttpRequest()
        xhr.open("GET", Qt.resolvedUrl(relative), false)
        xhr.send()
        return xhr.responseText
    }
    readonly property string source: readFile("../org.jadroos.minimize/contents/code/main.js")
    readonly property var tokens: JSON.parse(readFile("../../../design-system/tokens.json"))

    // --- Fake KWin --------------------------------------------------------------------------
    function signalStub(): var {
        const s = { handlers: [] }
        s.connect = f => s.handlers.push(f)
        s.emit = (...args) => s.handlers.forEach(f => f(...args))
        return s
    }
    // Fresh KWin stand-ins and a fresh copy of the effect for each test.
    function load(options: var): var {
        if (source.length === 0)
            throw new Error("couldn't read main.js: run with QML_XHR_ALLOW_FILE_READ=1 (see the header)")
        const opts = options || {}
        const kwin = {
            animations: [],        // every animate() call: { settings, ids }
            redirected: [],        // [ids, direction]
            cancelled: [],
            grabbed: [],
            nextId: 1,
            config: { ReduceMotion: opts.reduceMotion === true },
            timeFactor: opts.timeFactor ?? 1,
            redirectWorks: opts.redirectWorks ?? true
        }
        kwin.Effect = { Size: 1, Translation: 2, Opacity: 3, Scale: 4, WindowAddedGrabRole: 20, WindowClosedGrabRole: 21, Forward: 10, Backward: 11 }
        kwin.QEasingCurve = { Linear: 0, InQuad: 1, OutCubic: 2, InOutCubic: 3 }
        kwin.effect = {
            readConfig: (key, fallback) => key in kwin.config ? kwin.config[key] : fallback,
            grab: (w, role) => { kwin.grabbed.push(role); return opts.grabWorks ?? true },
            configChanged: signalStub(),
            animationEnded: signalStub()
        }
        kwin.effects = {
            hasActiveFullScreenEffect: false,
            stackingOrder: opts.windows || [],
            windowAdded: signalStub(),
            windowClosed: signalStub(),
            windowDeleted: signalStub()
        }
        kwin.animate = settings => {
            const ids = settings.animations.map(() => kwin.nextId++)
            kwin.animations.push({ settings: settings, ids: ids })
            return ids.length === 1 ? ids[0] : ids
        }
        kwin.redirect = (ids, direction) => {
            kwin.redirected.push([ids, direction])
            return kwin.redirectWorks
        }
        kwin.cancel = ids => {
            kwin.cancelled.push(ids)
            return true
        }
        kwin.animationTime = ms => ms * kwin.timeFactor
        // Run main.js as a function body: its top level sees the fakes as KWin's globals.
        const params = ["effect", "effects", "animate", "redirect", "cancel", "animationTime", "Effect", "QEasingCurve"]
        const run = new Function(...params, source + "\nreturn jadroMinimize;") // qmllint disable literal-constructor
        kwin.script = run(kwin.effect, kwin.effects, kwin.animate, kwin.redirect, kwin.cancel,
                          kwin.animationTime, kwin.Effect, kwin.QEasingCurve)
        return kwin
    }
    // A window at 100,100 400x300 on a 1024x768 screen; icon: its Dock icon, or none.
    function makeWindow(icon: var): var {
        return {
            geometry: { x: 100, y: 100, width: 400, height: 300 },
            iconGeometry: icon || { x: 0, y: 0, width: 0, height: 0 },
            screen: { geometry: { x: 0, y: 0, width: 1024, height: 768 } },
            minimized: false,
            visible: true, hasDecoration: true, managed: true, normalWindow: true, windowClass: "notes org.example.notes",
            minimizedChanged: signalStub()
        }
    }
    function setMinimized(w: var, value: bool) {
        w.minimized = value
        w.minimizedChanged.emit()
    }
    function find(anims: var, type: int): var {
        return anims.find(a => a.type === type)
    }
    readonly property var icon: ({ x: 480, y: 700, width: 56, height: 56 })

    // --- Tests ------------------------------------------------------------------------------
    function test_durationsMatchTokens() {
        const kwin = load()
        compare(kwin.script.moveDuration, tokens.motion.duration.window)
        compare(kwin.script.fadeDuration, tokens.motion.duration.fast)
        compare(kwin.script.toggleDuration, tokens.motion.duration.normal)
        compare(kwin.script.fallbackIconSize, tokens.size.dockIcon)
    }

    // Each transition is one animate() call (one timeline for everything it changes).
    function call(kwin: var, n: int): var {
        return kwin.animations[n].settings
    }

    function test_minimizeShrinksIntoTheIcon() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        setMinimized(w, true)
        compare(kwin.animations.length, 1)
        const m = call(kwin, 0)
        compare(m.window, w)
        compare(m.duration, tokens.motion.duration.window)
        compare(m.keepAlive, false)
        // Soft start and landing, no delay.
        compare(m.curve, kwin.QEasingCurve.InOutCubic)
        verify(!("delay" in m))
        const size = find(m.animations, kwin.Effect.Size)
        compare(size.from, { value1: 400, value2: 300 })
        // Aspect ratio kept, fits inside the 56x56 icon.
        compare(size.to, { value1: 56, value2: 42 })
        // Center to center: window center 300,250 -> icon center 508,728.
        const t = find(m.animations, kwin.Effect.Translation)
        compare(t.from, { value1: 0, value2: 0 })
        compare(t.to, { value1: 208, value2: 478 })
        // Fades on the same timeline (a fade that ended first would show the window again).
        const fade = find(m.animations, kwin.Effect.Opacity)
        compare([fade.from, fade.to], [1, 0])
        verify(!("duration" in fade) && !("delay" in fade))
        compare(m.animations.length, 3)
    }

    function test_restoreGrowsOutOfTheIcon() {
        const w = makeWindow(icon)
        w.minimized = true
        const kwin = load({ windows: [w] })
        setMinimized(w, false)
        compare(kwin.animations.length, 1)
        const m = call(kwin, 0)
        compare(m.curve, kwin.QEasingCurve.OutCubic)
        compare(find(m.animations, kwin.Effect.Size).from, { value1: 56, value2: 42 })
        compare(find(m.animations, kwin.Effect.Size).to, { value1: 400, value2: 300 })
        compare(find(m.animations, kwin.Effect.Translation).from, { value1: 208, value2: 478 })
        compare(find(m.animations, kwin.Effect.Translation).to, { value1: 0, value2: 0 })
        const fade = find(m.animations, kwin.Effect.Opacity)
        compare([fade.from, fade.to], [0, 1])
    }

    function test_windowsOfOneAppShareTheIcon() {
        // Two windows of one app point at the same Dock icon (published per window).
        const a = makeWindow(icon)
        const b = makeWindow(icon)
        b.geometry = { x: 600, y: 50, width: 300, height: 400 }
        const kwin = load({ windows: [a, b] })
        setMinimized(a, true)
        setMinimized(b, true)
        compare(kwin.animations.length, 2)
        const end = n => {
            const g = call(kwin, n).window.geometry
            const t = find(call(kwin, n).animations, kwin.Effect.Translation).to
            return [g.x + g.width / 2 + t.value1, g.y + g.height / 2 + t.value2]
        }
        compare(end(0), [508, 728])
        compare(end(1), [508, 728])
        // Portrait window: limited by height.
        compare(find(call(kwin, 1).animations, kwin.Effect.Size).to, { value1: 42, value2: 56 })
    }

    function test_newWindowsAreWatched() {
        const kwin = load()
        const w = makeWindow(icon)
        kwin.effects.windowAdded.emit(w)
        compare(kwin.animations.length, 1, "opens")
        setMinimized(w, true)
        compare(kwin.animations.length, 2)
    }

    function test_noDockIconShrinksToTheBottomCenterAndFades() {
        const w = makeWindow(null)
        const kwin = load({ windows: [w] })
        setMinimized(w, true)
        compare(kwin.animations.length, 1)
        const m = call(kwin, 0)
        // Bottom center spot of the screen, Dock-icon sized: center 512,740.
        compare(find(m.animations, kwin.Effect.Translation).to, { value1: 212, value2: 490 })
        compare(find(m.animations, kwin.Effect.Size).to, { value1: 56, value2: 42 })
        // Fades on the same timeline as the move.
        compare(find(m.animations, kwin.Effect.Opacity).to, 0)
        // And fades back in on restore.
        kwin.effect.animationEnded.emit(w, 0)
        setMinimized(w, false)
        compare(find(call(kwin, 1).animations, kwin.Effect.Opacity).to, 1)
    }

    function test_noTargetAtAllLeavesTheWindowAlone() {
        const w = makeWindow(null)
        w.screen = null
        const kwin = load({ windows: [w] })
        setMinimized(w, true)
        compare(kwin.animations.length, 0)
    }

    function test_reduceMotionCrossFades() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w], reduceMotion: true })
        setMinimized(w, true)
        compare(kwin.animations.length, 1)
        const s = call(kwin, 0)
        compare(s.duration, tokens.motion.duration.fast)
        compare(s.animations, [{ type: kwin.Effect.Opacity, from: 1, to: 0 }])
        // Restoring mid-fade fades back in from where it is.
        setMinimized(w, false)
        compare(kwin.redirected, [[kwin.animations[0].ids, kwin.Effect.Backward]])
    }

    function test_reduceMotionFollowsConfigChanges() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        kwin.config.ReduceMotion = true
        kwin.effect.configChanged.emit()
        setMinimized(w, true)
        compare(call(kwin, 0).animations.length, 1)
        kwin.config.ReduceMotion = false
        kwin.effect.configChanged.emit()
        kwin.effect.animationEnded.emit(w, 0)
        setMinimized(w, false)
        compare(call(kwin, 1).animations.length, 3) // size, translation, fade
    }

    function test_animationsOffMeansNoAnimation() {
        // KDE's global animation speed at "instant" (AnimationDurationFactor 0).
        const w = makeWindow(icon)
        const kwin = load({ windows: [w], timeFactor: 0 })
        setMinimized(w, true)
        compare(kwin.animations.length, 0)
    }

    function test_reduceMotionCrossFadesAtInstantSpeed() {
        // The shell's Reduce motion also sets KDE's speed to instant: the fade stays.
        const w = makeWindow(icon)
        const kwin = load({ windows: [w], timeFactor: 0, reduceMotion: true })
        setMinimized(w, true)
        compare(call(kwin, 0).duration, tokens.motion.duration.fast)
    }

    function test_slowerGlobalAnimationSpeedIsHonored() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w], timeFactor: 4 })
        setMinimized(w, true)
        compare(call(kwin, 0).duration, 4 * tokens.motion.duration.window)
    }

    function test_restoreDuringMinimizeReverses() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        setMinimized(w, true)
        const ids = kwin.animations[0].ids
        setMinimized(w, false)
        // No new animation: the running one plays backwards from where it is.
        compare(kwin.animations.length, 1)
        compare(kwin.redirected, [[ids, kwin.Effect.Backward]])
        // And minimizing again plays it forwards again.
        setMinimized(w, true)
        compare(kwin.animations.length, 1)
        compare(kwin.redirected[1], [ids, kwin.Effect.Forward])
    }

    function test_minimizeDuringRestoreReverses() {
        const w = makeWindow(icon)
        w.minimized = true
        const kwin = load({ windows: [w] })
        setMinimized(w, false)
        const ids = kwin.animations[0].ids
        setMinimized(w, true)
        compare(kwin.animations.length, 1)
        compare(kwin.redirected, [[ids, kwin.Effect.Backward]])
    }

    function test_interruptionThatCantReverseRestarts() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w], redirectWorks: false })
        setMinimized(w, true)
        const ids = kwin.animations[0].ids
        setMinimized(w, false)
        compare(kwin.cancelled, [ids])
        compare(kwin.animations.length, 2)
        compare(find(call(kwin, 1).animations, kwin.Effect.Size).to, { value1: 400, value2: 300 })
    }

    function test_finishedTransitionIsForgotten() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        setMinimized(w, true)
        const ids = kwin.animations[0].ids
        // Animations reported one by one: the transition is over after the last.
        kwin.effect.animationEnded.emit(w, ids[1])
        kwin.effect.animationEnded.emit(w, ids[2])
        verify(kwin.script.running.has(w))
        kwin.effect.animationEnded.emit(w, ids[0])
        verify(!kwin.script.running.has(w))
        // A later restore starts a new animation instead of redirecting a finished one.
        setMinimized(w, false)
        compare(kwin.redirected.length, 0)
        compare(kwin.animations.length, 2)
    }

    function test_kwinEndingAllOfAWindowsAnimationsAtOnce() {
        // KWin 6.8 signals the end once per window, with id 0.
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        setMinimized(w, true)
        kwin.effect.animationEnded.emit(w, 0)
        verify(!kwin.script.running.has(w))
        setMinimized(w, false)
        compare(kwin.redirected.length, 0)
        compare(kwin.animations.length, 2)
    }

    function test_closedWindowIsForgotten() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        setMinimized(w, true)
        kwin.effects.windowDeleted.emit(w)
        verify(!kwin.script.running.has(w))
    }

    function test_fullScreenEffectsAreLeftAlone() {
        // Overview and similar effects show minimized windows themselves.
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        kwin.effects.hasActiveFullScreenEffect = true
        setMinimized(w, true)
        compare(kwin.animations.length, 0)
    }

    function test_closeScalesAndFades() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w] })
        kwin.effects.windowClosed.emit(w)
        compare(kwin.grabbed, [kwin.Effect.WindowClosedGrabRole], "KWin's own close effect steps aside")
        const m = call(kwin, 0)
        compare(m.duration, tokens.motion.duration.normal)
        compare(find(m.animations, kwin.Effect.Opacity).to, 0)
        compare(find(m.animations, kwin.Effect.Scale).to, kwin.script.closedScale)
        verify(m.keepAlive !== false, "the closed window stays around for it")
    }

    function test_openScalesAndFadesAndCloseInterruptsIt() {
        const w = makeWindow(icon)
        const kwin = load()
        kwin.effects.windowAdded.emit(w)
        compare(kwin.grabbed, [kwin.Effect.WindowAddedGrabRole])
        compare(find(call(kwin, 0).animations, kwin.Effect.Scale).from, kwin.script.closedScale)
        kwin.effects.windowClosed.emit(w)
        compare(kwin.cancelled, [kwin.animations[0].ids])
    }

    function test_reduceMotionClosesWithAFade() {
        const w = makeWindow(icon)
        const kwin = load({ windows: [w], reduceMotion: true, timeFactor: 0 })
        kwin.effects.windowClosed.emit(w)
        compare(call(kwin, 0).duration, tokens.motion.duration.fast)
        compare(call(kwin, 0).animations, [{ type: kwin.Effect.Opacity, to: 0 }])
    }

    function test_whatIsLeftAlone() {
        const cases = [{ hasDecoration: false, popupWindow: true }, { hasDecoration: false, managed: false },
            { hasDecoration: false, windowClass: "quickshell org.quickshell" }, { visible: false }, { skipsCloseAnimation: true }]
        for (const c of cases) {
            const kwin = load()
            kwin.effects.windowClosed.emit(Object.assign(makeWindow(icon), c))
            compare(kwin.animations.length, 0, JSON.stringify(c))
        }
        const grabbed = load({ grabWorks: false })
        grabbed.effects.windowClosed.emit(makeWindow(icon))
        compare(grabbed.animations.length, 0, "another effect has it")
        const instant = load({ timeFactor: 0 })
        instant.effects.windowClosed.emit(makeWindow(icon))
        compare(instant.animations.length, 0, "KDE's speed at instant")
    }
}
