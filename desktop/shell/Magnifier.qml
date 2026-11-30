// Dock magnification: icons near the pointer grow, falling off smoothly with distance
// (a cosine bump). Works from the resting slot positions, so growing icons never move
// the point they're measured from. Plain Qt Quick so it can be unit-tested.
import QtQuick

QtObject {
    property bool enabled: true
    property real baseSize: 56
    property real maxSize: 96
    // How far (px, at rest) the effect reaches either side of the pointer.
    property real reach: baseSize * 2.5
    // Pointer x in the same coordinates as the slot centers; < 0 means not hovering.
    property real pointerX: -1

    // Icon size for a slot whose resting center is at centerX.
    function sizeAt(centerX: real): real {
        if (!enabled || pointerX < 0)
            return baseSize
        const d = Math.abs(centerX - pointerX)
        if (d >= reach)
            return baseSize
        const bump = (1 + Math.cos(Math.PI * d / reach)) / 2 // 1 at the pointer, 0 at reach
        return baseSize + (maxSize - baseSize) * bump
    }
}
