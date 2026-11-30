#!/usr/bin/env bash
set -euo pipefail
shopt -s globstar nullglob

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
qml_files=("$repo_dir"/desktop/shell/**/*.qml)
if (( ${#qml_files[@]} == 0 )); then
    printf 'No shell QML yet. Linting the nested Quickshell smoke fixture.\n'
    qml_files=("$repo_dir/tools/tests/nested-smoke.qml")
fi

# Quickshell's generated type metadata marks runtime-creatable PanelWindow
# types as uncreatable. Keep that diagnostic visible at info severity.
exec /usr/lib/qt6/bin/qmllint --max-warnings 0 --uncreatable-type info \
    -I "$repo_dir/desktop/design-system/qml" -I "$repo_dir/desktop/shell" "${qml_files[@]}"
