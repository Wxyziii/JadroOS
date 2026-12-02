#!/usr/bin/env bash
# Renders the static concept pictures next to this script. Needs no desktop session.
set -euo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
design="$here/../../../desktop/design-system/qml"
for shot in empty:light results:light results:dark split:light contrast:light none:light error:light handoff:light handoff:dark; do
    scene=${shot%:*} mode=${shot#*:}
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 30s /usr/lib/qt6/bin/qml -I "$design" \
        "$here/SpotlightConcept.qml" -- "$scene" "$mode" "$here/$scene-$mode.png"
    printf 'Rendered %s-%s.png\n' "$scene" "$mode"
done
