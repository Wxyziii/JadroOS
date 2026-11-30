"use strict";

// Cells as [column, row, columns, rows]. Shared edges are rounded once so
// adjacent cells still fit when the work area has an odd number of pixels.
const layouts = [
    ["top-left", "top-left quarter", 1, [0, 0, 2, 2]],
    ["top-right", "top-right quarter", 2, [1, 0, 2, 2]],
    ["bottom-left", "bottom-left quarter", 3, [0, 1, 2, 2]],
    ["bottom-right", "bottom-right quarter", 4, [1, 1, 2, 2]],
    ["left-third", "left third", 5, [0, 0, 3, 1]],
    ["center-third", "center third", 6, [1, 0, 3, 1]],
    ["right-third", "right third", 7, [2, 0, 3, 1]],
];

const placements = new Map();
let savedGroup = null;

function cellRect(area, [column, row, columns, rows]) {
    const x = Math.round(area.x + area.width * column / columns);
    const y = Math.round(area.y + area.height * row / rows);
    return {
        x,
        y,
        width: Math.round(area.x + area.width * (column + 1) / columns) - x,
        height: Math.round(area.y + area.height * (row + 1) / rows) - y,
    };
}

function eligible(window) {
    return window && window.normalWindow && !window.transient && window.output
        && window.moveable && window.resizeable && !window.fullScreen
        && !window.move && !window.resize;
}

function place(window, rect) {
    if (rect.width <= 0 || rect.height <= 0)
        return false;
    if (window.tile)
        window.tile = null;
    if (window.maximizeMode)
        window.setMaximize(false, false);
    window.minimized = false;
    window.frameGeometry = rect;
    placements.set(String(window.internalId), rect);
    return true;
}

function snapActive(cell) {
    const window = workspace.activeWindow;
    if (eligible(window))
        place(window, cellRect(workspace.clientArea(KWin.MaximizeArea, window), cell));
}

function currentScope() {
    const output = workspace.activeWindow?.output ?? workspace.activeScreen;
    if (!output)
        return null;
    const desktop = workspace.currentDesktopForScreen(output);
    if (!desktop)
        return null;
    return { output, desktop, area: workspace.clientArea(KWin.MaximizeArea, output, desktop) };
}

function inScope(window, { output, desktop }) {
    return window.output === output && (window.onAllDesktops || window.desktops.includes(desktop));
}

function isSnapped(window) {
    if (window.maximizeMode)
        return false;
    if (window.tile)
        return true;
    const placed = placements.get(String(window.internalId));
    const actual = window.frameGeometry;
    return placed && ["x", "y", "width", "height"].every(key => Math.abs(placed[key] - actual[key]) < 1);
}

function saveGroup() {
    const scope = currentScope();
    if (!scope || scope.area.width <= 0 || scope.area.height <= 0)
        return;
    const windows = workspace.stackingOrder.filter(window =>
        eligible(window) && inScope(window, scope) && isSnapped(window));
    if (!windows.length)
        return;

    const area = scope.area;
    savedGroup = {
        output: scope.output.name,
        desktop: scope.desktop.id,
        focused: workspace.activeWindow ? String(workspace.activeWindow.internalId) : null,
        members: windows.map(window => {
            const rect = window.frameGeometry;
            return {
                id: String(window.internalId),
                left: (rect.x - area.x) / area.width,
                top: (rect.y - area.y) / area.height,
                right: (rect.x + rect.width - area.x) / area.width,
                bottom: (rect.y + rect.height - area.y) / area.height,
            };
        }),
    };
}

function restoreGroup() {
    const scope = currentScope();
    if (!savedGroup || !scope || scope.output.name !== savedGroup.output || scope.desktop.id !== savedGroup.desktop)
        return;
    const { x, y, width, height } = scope.area;
    const windows = new Map(workspace.windowList().map(window => [String(window.internalId), window]));
    let focus = null;
    for (const member of savedGroup.members) {
        const window = windows.get(member.id);
        if (!eligible(window) || !inScope(window, scope))
            continue;
        const left = Math.round(x + width * member.left);
        const top = Math.round(y + height * member.top);
        if (place(window, {
            x: left,
            y: top,
            width: Math.round(x + width * member.right) - left,
            height: Math.round(y + height * member.bottom) - top,
        })) {
            workspace.raiseWindow(window);
            if (!focus || member.id === savedGroup.focused)
                focus = window;
        }
    }
    if (focus)
        workspace.activeWindow = focus;
}

for (const [id, description, key, cell] of layouts)
    registerShortcut("jadro-snap-" + id, "JadroOS: Snap to " + description,
        "Meta+Alt+" + key, () => snapActive(cell));

registerShortcut("jadro-snap-save", "JadroOS: Save snap group", "Meta+Alt+S", saveGroup);
registerShortcut("jadro-snap-restore", "JadroOS: Restore snap group", "Meta+Alt+R", restoreGroup);
workspace.windowRemoved.connect(window => placements.delete(String(window.internalId)));
