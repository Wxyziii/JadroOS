#!/usr/bin/env bash
# Anonymous landing-page and decoration checks, in a private nested session.
set -euo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../.." && pwd)
session=$1
chrome=$(realpath -- "$2")
out=$(realpath -m -- "$3")
[[ $session == "$XDG_RUNTIME_DIR"/jadro.* && -S $session/wayland && -s $session/bus ]]
mkdir -p -- "$out"
export WAYLAND_DISPLAY="$session/wayland" DBUS_SESSION_BUS_ADDRESS="$(cat -- "$session/bus")"
export QT_QPA_PLATFORM=wayland
unset WAYLAND_SOCKET
pid=
cleanup() {
    if [[ -n $pid ]]; then
        kill -TERM -- "-$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
}
trap cleanup EXIT

cat > "$out/probe.js" <<'JS'
const window = workspace.activeWindow;
if (window)
    print("WEBAPP-SPIKE", JSON.stringify({
        title: window.caption,
        appId: String(window.resourceClass),
        noBorder: window.noBorder,
        size: [window.frameGeometry.width, window.frameGeometry.height],
        resizable: window.resizeable,
    }));
JS

while read -r app url; do
    for engine in chromium qt; do
        profile="$out/$app-$engine"
        mkdir -p -- "$profile"
        if [[ $engine == chromium ]]; then
            setsid "$chrome" --ozone-platform=wayland --no-first-run --no-default-browser-check \
                --user-data-dir="$profile" --app="$url" > "$profile/run.log" 2>&1 &
        else
            XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" \
                setsid /usr/lib/qt6/bin/qml "$here/WebWindow.qml" -- "$url" > "$profile/run.log" 2>&1 &
        fi
        pid=$!
        sleep 5
        printf '%s %s\n' "$app" "$engine"
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$out/probe.js" spike-public >/dev/null
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
        sleep 0.3
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript spike-public >/dev/null
        if [[ $app == youtube || $app == spotify || $app == discord ]]; then
            "$repo/tools/screenshot-nested.sh" "$session" "$out/$app-$engine.png"
        fi
        rg 'SPIKE LOAD|External top-level|seccomp|sandbox' "$profile/run.log" | tail -5 || true
        cleanup
        pid=
    done
done <<'APPS'
discord https://discord.com/login
spotify https://open.spotify.com/
whatsapp https://web.whatsapp.com/
teams https://teams.microsoft.com/
youtube https://www.youtube.com/
notion https://www.notion.so/login
gmail https://mail.google.com/
APPS
