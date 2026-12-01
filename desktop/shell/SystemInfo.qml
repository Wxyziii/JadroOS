// Facts for About JadroOS: computer name, processor, memory, Linux version and display.
// Read once from /proc (nothing privileged); the display comes from the screen the menu used.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: info

    visible: false

    property ShellScreen screen: null

    property string hostName
    property string processor
    property int cores
    property real memoryKiB
    property string kernel

    readonly property var details: {
        const rows = []
        if (hostName.length > 0)
            rows.push({ label: qsTr("Name"), value: hostName })
        if (processor.length > 0)
            rows.push({ label: qsTr("Processor"), value: cores > 0 ? qsTr("%1 (%n cores)", "", cores).arg(processor) : processor })
        if (memoryKiB > 0)
            rows.push({ label: qsTr("Memory"), value: qsTr("%1 GB").arg(Math.round(memoryKiB / 1048576)) })
        if (screen)
            rows.push({ label: qsTr("Display"), value: qsTr("%1 × %2 at %3×").arg(screen.width).arg(screen.height)
                .arg(Math.round(screen.devicePixelRatio * 100) / 100) })
        if (kernel.length > 0)
            rows.push({ label: qsTr("Linux"), value: kernel })
        return rows
    }

    Process {
        running: true
        // Fixed script, no outside input: one "key value" line per fact.
        command: ["sh", "-c",
            "printf 'host %s\\n' \"$(cat /proc/sys/kernel/hostname)\"; "
            + "printf 'cpu %s\\n' \"$(sed -n 's/^model name[[:space:]]*:[[:space:]]*//p' /proc/cpuinfo | head -n 1)\"; "
            + "printf 'cores %s\\n' \"$(grep -c '^processor' /proc/cpuinfo)\"; "
            + "printf 'mem %s\\n' \"$(sed -n 's/^MemTotal:[[:space:]]*\\([0-9]*\\).*/\\1/p' /proc/meminfo)\"; "
            + "printf 'kernel %s\\n' \"$(cat /proc/sys/kernel/osrelease)\""]
        stdout: SplitParser {
            onRead: line => {
                const space = line.indexOf(" ")
                const key = line.slice(0, space)
                const value = line.slice(space + 1).trim()
                if (key === "host")
                    info.hostName = value
                else if (key === "cpu")
                    info.processor = value.replace(/\s+/g, " ")
                else if (key === "cores")
                    info.cores = parseInt(value) || 0
                else if (key === "mem")
                    info.memoryKiB = parseFloat(value) || 0
                else if (key === "kernel")
                    info.kernel = value
            }
        }
    }
}
