// Mission Control window layout (T2.5): every window of the space, side by side without
// overlapping, roughly where it was (top windows stay on top, left ones on the left), as large
// as fits but never larger than the window itself. Pure functions, unit-tested.
.pragma library

// Windows ([{ x, y, width, height }], their real geometry) laid out in `area`
// ({ x, y, width, height }) with `gap` between them. Returns one { x, y, width, height } per
// window, in the same order.
function arrange(windows, area, gap) {
    const n = windows.length;
    if (n === 0 || area.width <= 0 || area.height <= 0)
        return [];
    let best = null;
    for (let rows = 1; rows <= n; rows++) {
        const candidate = layoutRows(windows, area, gap, rows);
        if (candidate && (!best || candidate.scale > best.scale + 1e-9))
            best = candidate;
    }
    return best ? best.rects : [];
}

// Windows split into `rows` rows: by vertical center first, then left to right within a row.
// Rows get as equal a number of windows as possible (the top rows one more when it doesn't
// divide evenly).
function splitRows(windows, rows) {
    const order = windows.map((w, i) => i);
    order.sort((a, b) => center(windows[a]).y - center(windows[b]).y || center(windows[a]).x - center(windows[b]).x);
    const result = [];
    const base = Math.floor(order.length / rows);
    const extra = order.length % rows;
    let at = 0;
    for (let r = 0; r < rows; r++) {
        const count = base + (r < extra ? 1 : 0);
        const row = order.slice(at, at + count);
        row.sort((a, b) => center(windows[a]).x - center(windows[b]).x || a - b);
        result.push(row);
        at += count;
    }
    return result.filter(row => row.length > 0);
}

function layoutRows(windows, area, gap, rows) {
    const split = splitRows(windows, rows);
    // One scale for every window, so they keep their relative sizes.
    let scale = 1;
    for (const row of split) {
        const widths = row.reduce((sum, i) => sum + windows[i].width, 0);
        const room = area.width - gap * (row.length - 1);
        if (room <= 0)
            return null;
        scale = Math.min(scale, room / widths);
    }
    const heights = split.map(row => Math.max(...row.map(i => windows[i].height)));
    const roomY = area.height - gap * (split.length - 1);
    if (roomY <= 0)
        return null;
    scale = Math.min(scale, roomY / heights.reduce((a, b) => a + b, 0));
    if (scale <= 0)
        return null;

    const rects = new Array(windows.length);
    const blockHeight = heights.reduce((a, b) => a + b * scale, 0) + gap * (split.length - 1);
    let y = area.y + (area.height - blockHeight) / 2;
    split.forEach((row, r) => {
        const rowHeight = heights[r] * scale;
        const rowWidth = row.reduce((sum, i) => sum + windows[i].width * scale, 0) + gap * (row.length - 1);
        let x = area.x + (area.width - rowWidth) / 2;
        for (const i of row) {
            const w = windows[i].width * scale;
            const h = windows[i].height * scale;
            rects[i] = { x: x, y: y + (rowHeight - h) / 2, width: w, height: h };
            x += w + gap;
        }
        y += rowHeight + gap;
    });
    return { scale: scale, rects: rects };
}

function center(w) {
    return { x: w.x + w.width / 2, y: w.y + w.height / 2 };
}

// Index of the window to move to from `from` with an arrow key (dx, dy is the direction, e.g.
// 1, 0 for Right), among laid-out rects: the nearest one whose center lies that way, preferring
// ones in line with it. -1 when there is none.
function neighbor(rects, from, dx, dy) {
    if (from < 0 || from >= rects.length)
        return rects.length > 0 ? 0 : -1;
    const c = center(rects[from]);
    let best = -1;
    let bestScore = Infinity;
    rects.forEach((r, i) => {
        if (i === from)
            return;
        const o = center(r);
        const along = (o.x - c.x) * dx + (o.y - c.y) * dy;
        if (along <= 0.5)
            return;
        const across = Math.abs((o.x - c.x) * dy) + Math.abs((o.y - c.y) * dx);
        const score = along + 2 * across;
        if (score < bestScore) {
            bestScore = score;
            best = i;
        }
    });
    return best;
}
