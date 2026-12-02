#!/usr/bin/env bash
# Automated system menu and session control test in the nested KWin session.
# Drives pointer and keyboard with jadro-fake-input (KWin fake input; built with the decoration),
# reads the shell's state over IPC and window state with KWin scripts on the session's D-Bus.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/shell/tests/nested/session-test.sh [output-dir]
#
# Nothing here sleeps, restarts, shuts down, locks or logs out the computer: the first sessions use
# the mock adapter (the default outside a JadroOS login), and the "exit" session only ends the
# nested shell, which is what Log Out does in a real login.
# Sessions: mock (light/dark, keyboard, mouse, confirmation, cancellation, failures, repeated
# requests), exit (Log Out ends the session after apps quit), and 1.25× and 1.5× scale.
# Prints PASS/FAIL per check, saves screenshots to output-dir, exits 1 on any failure.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
out=${1:-$repo/out/session-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "session-test: build jadro-fake-input first (see the header)" >&2; exit 2; }
for dep in qdbus6 python3 ffmpeg; do
    command -v "$dep" >/dev/null || { echo "session-test: missing $dep" >&2; exit 2; }
done

work=$(mktemp -d)
launcher=
clients=()
stop_session() {
    for pid in "${clients[@]}"; do kill "$pid" 2>/dev/null || true; done
    clients=()
    if [[ -n $launcher ]]; then
        kill -TERM "$launcher" 2>/dev/null || true
        wait "$launcher" 2>/dev/null || true
        launcher=
    fi
}
cleanup() {
    stop_session
    rm -rf -- "$work"
}
trap cleanup EXIT

failures=0
check() { # name, 0 = pass, detail
    if [[ $2 == 0 ]]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s %s\n' "$1" "${3:-}"; failures=$((failures + 1)); fi
}

log=
session=
config_dirs=
bus=
# start_session name [VAR=value ...]: a fresh nested session with these environment variables.
start_session() {
    local name=$1
    shift
    log=$work/$name.log
    env "$@" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" JADRO_SESSION_QUIT_TIMEOUT_MS=3000 \
        timeout --kill-after=5s 300s "$repo/desktop/compositor/decoration/dev/run-nested.sh" > "$log" 2>&1 &
    launcher=$!
    for ((i = 0; i < 150; i++)); do
        grep -aq "Configuration Loaded" "$log" && break
        kill -0 "$launcher" 2>/dev/null || break
        sleep 0.2
    done
    grep -aq "Configuration Loaded" "$log" || { cat "$log" >&2; exit 1; }
    session=$(sed -n 's/^Nested session: //p' "$log")
    config_dirs=$(sed -n 's/^  XDG_CONFIG_DIRS=\([^ ]*\) .*/\1/p' "$log")
    bus=$(<"$session/bus")
    sleep 1
}

ipc() { WAYLAND_DISPLAY="$session/wayland" quickshell ipc --path "$repo/desktop/shell/shell.qml" call "$@"; }
# A field of a JSON state, e.g. `mfield app` (menubar) or `sfield phase` (session); a python
# expression after the field indexes into it: `sfield menu "[2]['enabled']"`.
jfield() {
    python3 -c "import json,sys; v=json.load(sys.stdin)['$1']$2; print(str(v).lower() if isinstance(v,bool) else (json.dumps(v, separators=(',', ':')) if isinstance(v,(list,dict)) else v))"
}
mfield() { ipc menubar state | jfield "$1" "${2:-}"; }
sfield() { ipc session state | jfield "$1" "${2:-}"; }
inj() { WAYLAND_DISPLAY="$session/wayland" "$inject" "$@"; }
open_window() {
    env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" \
        QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" \
        QT_FORCE_STDERR_LOGGING=1 DBUS_SESSION_BUS_ADDRESS="$bus" /usr/lib/qt6/bin/qml \
        "$repo/desktop/compositor/decoration/dev/TestWindow.qml" -- "$@" >>"$work/clients.log" 2>&1 &
    clients+=($!)
    sleep 2
}
script_n=0
kwin_js() {
    script_n=$((script_n + 1))
    local file=$work/s$script_n.js name=jadro$script_n before
    printf '%s\n' "$1" > "$file"
    before=$(grep -ac "JADRO " "$log" || true)
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$file" "$name" >/dev/null
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
    sleep 0.4
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null || true
    grep -a "JADRO " "$log" | tail -n +"$((before + 1))" | sed 's/.*JADRO //' || true
}
# "caption:active" for every app window (the shell's own surfaces have no caption).
windows() {
    kwin_js "print('JADRO ' + workspace.windowList().filter(w => w.normalWindow && w.caption !== '')
        .map(w => w.caption + ':' + w.active).join('|'));"
}
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
# Centre of a rectangle [x, y, w, h] printed by jfield.
centre() { python3 -c "import json,sys; r=json.loads(sys.argv[1]); print(r[0] + r[2] // 2, r[1] + r[3] // 2)" "$1"; }
click_at() { inj move "$1" "$2" sleep 120 move $(($1 + 2)) "$2" sleep 120 click sleep "${3:-500}"; }
click_entry() { read -r x y < <(centre "$(mfield entries "[$1]")"); click_at "$x" "$y"; }
click_item() { read -r x y < <(centre "$(mfield items "[$1]")"); click_at "$x" "$y" "${2:-700}"; }
click_button() { read -r x y < <(centre "$(sfield buttons "['$1']")"); click_at "$x" "$y" "${2:-300}"; }
wait_phase() { for ((i = 0; i < ${2:-40}; i++)); do [[ $(sfield phase) == "$1" ]] && return 0; sleep 0.2; done; return 1; }
wait_idle() { for ((i = 0; i < 20; i++)); do [[ $(sfield busy) == false ]] && return 0; sleep 0.2; done; return 1; }
# Menu indexes: 0 About, 1 System Settings, 2 Sleep, 3 Restart, 4 Shut Down, 5 Lock Screen, 6 Log Out.
ABOUT=0 SETTINGS=1 SLEEP=2 RESTART=3 SHUTDOWN=4 LOCK=5 LOGOUT=6

# ---------------------------------------------------------------------------------------------
# Session 1: mock adapter.
start_session mock
ipc appearance set light >/dev/null

# 1. Outside a JadroOS login the session actions are simulated, and the menu says so.
check "mock adapter outside a JadroOS login" $([[ $(sfield adapter) == mock && $(sfield simulated) == true ]]; echo $?) "$(sfield adapter)"
check "the menu says actions are simulated" $([[ $(sfield menu "[-1]['action']") == simulated ]]; echo $?)

# 2. The mark opens the system menu; System Settings says why it's unavailable.
click_entry 0
check "clicking the mark opens the system menu" $([[ $(mfield menuOpen) == true && $(mfield openMenu) == 0 ]]; echo $?) "open=$(mfield openMenu)"
check "pointer-opened menu has no highlight" $([[ $(mfield highlighted) == -1 ]]; echo $?) "hl=$(mfield highlighted)"
read -r x y < <(centre "$(mfield items "[$RESTART]")")
inj move "$x" "$y" sleep 100 move $((x + 4)) "$y" sleep 300
check "hover highlights Restart" $([[ $(mfield highlighted) == "$RESTART" ]]; echo $?) "hl=$(mfield highlighted)"
check "System Settings is disabled and says why" $([[ $(sfield menu "[$SETTINGS]['enabled']") == false && $(sfield menu "[$SETTINGS]['detail']") == "Not available yet" ]]; echo $?)
shot 01-system-menu-light
inj key escape sleep 600
check "Escape closes the system menu" $([[ $(mfield menuOpen) == false ]]; echo $?)

# 3. Keyboard: from the mark to the app menu and back; disabled items are skipped.
open_window "Notes"
open_window "Mail"
ipc menubar focus >/dev/null
sleep 0.4
check "keyboard focus starts on the mark" $([[ $(mfield keyboardActive) == true ]]; echo $?)
inj key down sleep 400
check "Down opens the system menu on About" $([[ $(mfield openMenu) == 0 && $(mfield highlighted) == "$ABOUT" ]]; echo $?) "open=$(mfield openMenu) hl=$(mfield highlighted)"
inj key down sleep 300
check "Down skips the unavailable System Settings" $([[ $(mfield highlighted) == "$SLEEP" ]]; echo $?) "hl=$(mfield highlighted)"
inj key right sleep 700
check "Right moves to the app menu" $([[ $(mfield openMenu) == 1 && $(mfield menuOpen) == true && $(mfield highlighted) == 0 ]]; echo $?) "open=$(mfield openMenu) hl=$(mfield highlighted)"
inj key left sleep 700
check "Left moves back to the system menu" $([[ $(mfield openMenu) == 0 && $(mfield menuOpen) == true ]]; echo $?) "open=$(mfield openMenu)"
inj key up sleep 300
check "Up wraps past the simulated note to Log Out" $([[ $(mfield highlighted) == "$LOGOUT" ]]; echo $?) "hl=$(mfield highlighted)"
inj key escape sleep 400
check "Escape closes the menu, the bar keeps the keyboard" $([[ $(mfield menuOpen) == false && $(mfield keyboardActive) == true ]]; echo $?)
inj key escape sleep 700
w=$(windows)
check "second Escape leaves; the app gets focus back" $([[ $(mfield keyboardActive) == false && $w == *"Mail:true"* ]]; echo $?) "$w"

# 4. About JadroOS.
click_entry 0
click_item $ABOUT 1500
w=$(windows)
check "About JadroOS opens a focused window" $([[ $w == *"About JadroOS:true"* ]]; echo $?) "$w"
shot 02-about-jadroos
inj key enter sleep 700
check "Enter closes About JadroOS" $([[ $(mfield aboutVisible) == false ]]; echo $?)

# 5. Restart from the keyboard; a held key can't confirm it; Escape cancels.
ipc menubar focus >/dev/null
sleep 0.3
inj key down sleep 300 key down sleep 150 key down sleep 300
check "keyboard reaches Restart" $([[ $(mfield highlighted) == "$RESTART" ]]; echo $?) "hl=$(mfield highlighted)"
inj keydown enter sleep 1800 keyup enter sleep 300
check "holding Enter from the menu doesn't confirm" $([[ $(sfield phase) == confirming && $(sfield requests) == "[]" ]]; echo $?) "$(sfield phase) $(sfield requests)"
inj key escape sleep 800
wait_idle || true
ipc menubar focus >/dev/null
sleep 0.3
inj key down sleep 300 key down sleep 150 key down sleep 300
# Pressed and held while the dialog isn't armed yet, so only its repeats arrive once it is.
inj key enter sleep 150 keydown enter sleep 1800 keyup enter sleep 300
check "holding Enter on the new dialog doesn't confirm" $([[ $(sfield phase) == confirming && $(sfield requests) == "[]" ]]; echo $?) "$(sfield phase) $(sfield requests)"
inj key escape sleep 800
wait_idle || true
ipc menubar focus >/dev/null
sleep 0.3
inj key down sleep 300 key down sleep 150 key down sleep 300
inj key enter sleep 80 key enter sleep 400
check "Restart asks for confirmation" $([[ $(sfield phase) == confirming && $(sfield dialogVisible) == true ]]; echo $?) "$(sfield phase)"
check "a second Enter right away doesn't confirm" $([[ $(sfield phase) == confirming && $(sfield requests) == "[]" ]]; echo $?) "$(sfield phase) $(sfield requests)"
sleep 0.5
shot 03-restart-confirm-light
inj key escape sleep 700
check "Escape cancels: nothing requested" $([[ $(sfield phase) == idle && $(sfield requests) == "[]" && $(sfield dialogVisible) == false ]]; echo $?) "$(sfield phase) $(sfield requests)"
w=$(windows)
check "cancelling leaves the apps open" $([[ $w == *"Notes:"* && $w == *"Mail:"* ]]; echo $?) "$w"
wait_idle || true

# 6. Restart with the mouse; apps quit first, then the (simulated) request.
click_entry 0
click_item $RESTART
check "the Restart dialog is shown" $([[ $(sfield phase) == confirming ]]; echo $?) "$(sfield phase)"
click_button cancelButton 600
check "Cancel button cancels" $([[ $(sfield phase) == idle && $(sfield requests) == "[]" ]]; echo $?) "$(sfield phase)"
wait_idle || true
click_entry 0
click_item $RESTART
sleep 0.4
click_button confirmButton 100
wait_phase simulated || true
w=$(windows)
check "confirming asks the apps to quit" $([[ -z $w ]]; echo $?) "$w"
check "then requests Restart once" $([[ $(sfield requests) == '["restart"]' && $(sfield phase) == simulated ]]; echo $?) "$(sfield requests) $(sfield phase)"
sleep 0.3
shot 04-restart-simulated
inj key enter sleep 600
check "Enter dismisses the notice" $([[ $(sfield phase) == idle && $(sfield dialogVisible) == false ]]; echo $?)
wait_idle || true

# 7. Repeated requests are refused while one is in progress, and double clicks count once.
check "first request asks for confirmation" $([[ $(ipc session request shutdown) == confirming ]]; echo $?)
check "a second request is refused" $([[ $(ipc session request shutdown) == busy && $(ipc session request sleep) == busy ]]; echo $?)
check "session items are disabled meanwhile" $([[ $(sfield menu "[$SLEEP]['enabled']") == false && $(sfield menu "[$LOGOUT]['enabled']") == false ]]; echo $?)
for ((i = 0; i < 20; i++)); do [[ $(sfield dialogArmed) == true ]] && break; sleep 0.2; done
read -r x y < <(centre "$(sfield buttons "['confirmButton']")")
inj move "$x" "$y" sleep 100 click sleep 40 click sleep 40 click sleep 300
wait_phase simulated || true
check "a triple click shuts down once" $([[ $(sfield requests) == '["restart","shutdown"]' ]]; echo $?) "$(sfield requests)"
ipc session confirm >/dev/null
wait_idle || true

# 8. Sleep and Lock Screen: no confirmation, apps stay open.
open_window "Notes"
click_entry 0
click_item $SLEEP 900
check "Sleep runs without confirmation" $([[ $(sfield phase) == simulated && $(sfield action) == sleep ]]; echo $?) "$(sfield phase)"
inj key escape sleep 500
wait_idle || true
ipc menubar focus >/dev/null
sleep 0.3
inj key down sleep 200 key up sleep 150 key up sleep 300 key enter sleep 900
check "Lock Screen from the keyboard" $([[ $(sfield action) == lock && $(sfield phase) == simulated ]]; echo $?) "$(sfield action) $(sfield phase)"
w=$(windows)
check "Sleep and Lock leave apps open" $([[ $w == *"Notes:"* ]]; echo $?) "$w"
inj key escape sleep 500
wait_idle || true

# 9. An app that won't quit cancels Log Out (dark appearance).
ipc appearance set dark >/dev/null
open_window "Draft" noclose
sleep 1
click_entry 0
click_item $LOGOUT
sleep 0.4
shot 05-logout-confirm-dark
inj key enter sleep 300
check "Log Out asks the apps to quit" $([[ $(sfield phase) == closingApps ]]; echo $?) "$(sfield phase)"
wait_phase failed 40 || true
check "an app that won't quit cancels Log Out" $([[ $(sfield phase) == failed && $(sfield requests) == '["restart","shutdown","sleep","lock"]' ]]; echo $?) "$(sfield phase) $(sfield requests)"
check "and is named" $([[ $(sfield message) == *"didn't quit"* ]]; echo $?) "$(sfield message)"
w=$(windows)
check "the app that refused is still open" $([[ $w == *"Draft:"* && $w != *"Notes:"* ]]; echo $?) "$w"
check "the app saw the close request" $(grep -aq "JADRO-REFUSED-CLOSE Draft" "$work/clients.log"; echo $?)
shot 06-logout-cancelled-dark
inj key escape sleep 600
check "Escape dismisses the notice" $([[ $(sfield phase) == idle ]]; echo $?)
kill "${clients[-1]}" 2>/dev/null || true
wait_idle || true

# 10. Failures from the system are reported.
ipc session simulateFailure "shutdown,sleep" >/dev/null
ipc session request shutdown >/dev/null
sleep 0.6
ipc session confirm >/dev/null
wait_phase failed || true
check "a refused Shut Down is reported" $([[ $(sfield phase) == failed && $(sfield dialogTitle) == "Couldn't shut down" ]]; echo $?) "$(sfield phase) $(sfield dialogTitle)"
shot 07-shutdown-failed-dark
ipc session confirm >/dev/null
wait_idle || true
ipc session request sleep >/dev/null
wait_phase failed || true
check "a refused Sleep is reported" $([[ $(sfield dialogTitle) == "Couldn't go to sleep" ]]; echo $?) "$(sfield dialogTitle)"
ipc session confirm >/dev/null
ipc session simulateFailure "" >/dev/null
wait_idle || true

# 11. Dark menu from the keyboard, with reduce motion.
ipc appearance reduceMotion true >/dev/null
sleep 0.5
ipc menubar focus >/dev/null
sleep 0.3
inj key down sleep 200 key down sleep 150 key down sleep 150 key down sleep 400
shot 08-system-menu-dark-keyboard
check "reduce motion: the menu still works" $([[ $(mfield highlighted) == "$SHUTDOWN" ]]; echo $?) "hl=$(mfield highlighted)"
inj key enter sleep 600
shot 09-shutdown-confirm-dark-reduced-motion
check "reduce motion: the dialog is shown" $([[ $(sfield phase) == confirming ]]; echo $?)
inj key escape sleep 400
ipc appearance reduceMotion false >/dev/null
ipc appearance set auto >/dev/null
stop_session

# ---------------------------------------------------------------------------------------------
# Session 2: the "exit" adapter (what a JadroOS login uses until logind is enabled).
# Chosen by default, as in a login: only XDG_SESSION_DESKTOP says it is one.
start_session exit XDG_SESSION_DESKTOP=JadroOS
check "exit adapter" $([[ $(sfield adapter) == exit && $(sfield simulated) == false ]]; echo $?) "$(sfield adapter)"
ok=0
for i in $SLEEP $RESTART $SHUTDOWN $LOCK; do
    [[ $(sfield menu "[$i]['enabled']") == false && $(sfield menu "[$i]['detail']") == "Not set up yet" ]] || ok=1
done
check "Sleep, Restart, Shut Down and Lock say they aren't set up" $ok
check "Log Out is available" $([[ $(sfield menu "[$LOGOUT]['enabled']") == true ]]; echo $?)
click_entry 0
sleep 0.3
shot 10-exit-mode-menu
inj key escape sleep 400
# An app that won't quit keeps the session.
open_window "Draft" noclose
ipc session request logout >/dev/null
sleep 0.6
ipc session confirm >/dev/null
wait_phase failed 40 || true
check "exit: a refusing app cancels Log Out" $([[ $(sfield phase) == failed ]]; echo $?) "$(sfield phase)"
check "exit: the session is still running" $(kill -0 "$launcher" 2>/dev/null; echo $?)
ipc session confirm >/dev/null
kill "${clients[-1]}" 2>/dev/null || true
wait_idle || true
# Log Out ends the session once the apps have quit.
open_window "Notes"
open_window "Mail"
ipc menubar focus >/dev/null
sleep 0.3
inj key down sleep 200 key up sleep 400 key enter sleep 900
check "exit: keyboard Log Out asks for confirmation" $([[ $(sfield phase) == confirming && $(sfield action) == logout ]]; echo $?) "$(sfield phase)"
inj key enter
ended=1
for ((i = 0; i < 50; i++)); do
    if ! kill -0 "$launcher" 2>/dev/null; then ended=0; break; fi
    sleep 0.2
done
check "exit: Log Out ends the session" $ended
check "exit: the shell quit cleanly" $(grep -aqi "segmentation\|core dumped\|abort" "$log"; [[ $? != 0 ]]; echo $?)
[[ $ended == 0 ]] && { wait "$launcher" 2>/dev/null || true; launcher=; }
stop_session

# ---------------------------------------------------------------------------------------------
# Sessions 3 and 4: fractional scale.
for scale in 1.25 1.5; do
    start_session "scale-$scale" JADRO_NESTED_SCALE="$scale"
    tag=${scale/./}
    click_entry 0
    sleep 0.3
    shot "11-system-menu-scale-$tag"
    size=$(ffprobe -v error -select_streams v:0 -show_entries stream=width -of csv=p=0 "$out/11-system-menu-scale-$tag.png")
    check "$scale×: the screen is scaled" $([[ $size == $(python3 -c "print(round(1024 * $scale))") ]]; echo $?) "width $size"
    last=$(mfield items "[-1]")
    check "$scale×: the menu fits on screen" $(python3 -c "import json,sys; r=json.loads(sys.argv[1]); sys.exit(not (r[0] >= 0 and r[1] + r[3] < 768))" "$last"; echo $?) "$last"
    click_item $SHUTDOWN
    sleep 0.4
    shot "12-shutdown-confirm-scale-$tag"
    check "$scale×: the dialog is shown" $([[ $(sfield phase) == confirming ]]; echo $?) "$(sfield phase)"
    click_button cancelButton 600
    check "$scale×: Cancel works by pointer" $([[ $(sfield phase) == idle && $(sfield requests) == "[]" ]]; echo $?) "$(sfield phase)"
    stop_session
done

printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
(( failures == 0 ))
