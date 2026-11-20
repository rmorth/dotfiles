pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string monitorName: ""
    property string model: ""
    property int width: 0
    property int height: 0
    property real refreshRate: 0
    property real scale: 1.0
    property string cmPreset: "srgb"
    property bool vrr: false
    property bool vrrCapable: false
    property bool allowTearing: false
    property real sdrBrightness: 1.0
    property real sdrSaturation: 1.0
    property real sdrMaxLuminance: 80
    property bool hdrCapable: false
    property bool panelOpen: false

    readonly property bool hdrActive: cmPreset === "hdr"
    readonly property string resolution: width + "x" + height
    readonly property string rateDisplay: Math.round(refreshRate) + "Hz"

    property var availableModes: []
    property var resolutions: []
    property var ratesForResolution: ({})

    function refresh() {
        if (pollProc.running) return;
        pollProc.running = true;
    }

    function setMode(w, h, rate) {
        applyProc.command = ["hyprctl", "repl",
            "hl.monitor({ output = '" + monitorName + "', mode = '" + w + "x" + h + "@" + rate + "' }); return 'ok'"];
        applyProc.running = true;
    }

    function setScale(s) {
        applyProc.command = ["hyprctl", "repl",
            "hl.monitor({ output = '" + monitorName + "', scale = " + s + " }); return 'ok'"];
        applyProc.running = true;
    }

    function toggleHdr() {
        const target = hdrActive ? "srgb" : "hdr";
        applyProc.command = ["hyprctl", "repl",
            "hl.monitor({ output = '" + monitorName + "', cm = '" + target + "' }); return 'ok'"];
        applyProc.running = true;
    }

    function setVrr(mode) {
        applyProc.command = ["hyprctl", "repl",
            "hl.config({ misc = { vrr = " + mode + " } }); return 'ok'"];
        applyProc.running = true;
    }

    function setTearing(on) {
        applyProc.command = ["hyprctl", "repl",
            "hl.config({ general = { allow_tearing = " + (on ? "true" : "false") + " } }); return 'ok'"];
        applyProc.running = true;
    }

    function setSdrBrightness(v) {
        applyProc.command = ["hyprctl", "repl",
            "hl.monitor({ output = '" + monitorName + "', sdrbrightness = " + v.toFixed(2) + " }); return 'ok'"];
        applyProc.running = true;
    }

    function setSdrSaturation(v) {
        applyProc.command = ["hyprctl", "repl",
            "hl.monitor({ output = '" + monitorName + "', sdrsaturation = " + v.toFixed(2) + " }); return 'ok'"];
        applyProc.running = true;
    }

    Process {
        id: pollProc
        command: ["bash", "-c",
            "hyprctl monitors -j; echo '---TEARING---'; hyprctl getoption general:allow_tearing -j; echo '---VRR---'; hyprctl getoption misc:vrr -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parts = text.split("---TEARING---");
                    const monitors = JSON.parse(parts[0].trim());
                    if (monitors.length === 0) return;
                    const m = monitors[0];

                    root.monitorName = m.name;
                    root.model = m.model || m.description || m.name;
                    root.width = m.width;
                    root.height = m.height;
                    root.refreshRate = m.refreshRate;
                    root.scale = m.scale;
                    root.cmPreset = m.colorManagementPreset || "srgb";
                    root.vrr = m.vrr || false;
                    root.sdrBrightness = m.sdrBrightness ?? 1.0;
                    root.sdrSaturation = m.sdrSaturation ?? 1.0;
                    root.sdrMaxLuminance = m.sdrMaxLuminance ?? 80;

                    const hw = m.hardwareDetails || {};
                    root.hdrCapable = hw.hdr || false;
                    root.vrrCapable = hw.vrrCapable || false;

                    const modes = m.availableModes || [];
                    root.availableModes = modes;

                    const resSet = {};
                    const rateMap = {};
                    for (const mode of modes) {
                        const match = mode.match(/^(\d+x\d+)@([\d.]+)Hz$/);
                        if (!match) continue;
                        const res = match[1];
                        const rate = parseFloat(match[2]);
                        resSet[res] = true;
                        if (!rateMap[res]) rateMap[res] = [];
                        rateMap[res].push(rate);
                    }

                    const resList = Object.keys(resSet).sort((a, b) => {
                        const [aw, ah] = a.split("x").map(Number);
                        const [bw, bh] = b.split("x").map(Number);
                        return (bw * bh) - (aw * ah);
                    });
                    root.resolutions = resList;

                    for (const res of resList) {
                        rateMap[res].sort((a, b) => b - a);
                    }
                    root.ratesForResolution = rateMap;

                    const tearPart = parts[1]?.split("---VRR---");
                    if (tearPart && tearPart[0]) {
                        try {
                            const tearOpt = JSON.parse(tearPart[0].trim());
                            root.allowTearing = tearOpt.int !== undefined ? tearOpt.int === 1 : tearOpt.set === "true";
                        } catch(e) {}
                    }
                    if (tearPart && tearPart[1]) {
                        try {
                            const vrrOpt = JSON.parse(tearPart[1].trim());
                            root.vrr = vrrOpt.int !== undefined ? vrrOpt.int > 0 : false;
                        } catch(e) {}
                    }
                } catch(e) {}
            }
        }
        Component.onCompleted: root.refresh()
    }

    Process {
        id: applyProc
        onRunningChanged: {
            if (!running) refreshTimer.restart();
        }
    }

    Timer {
        id: refreshTimer
        interval: 300
        onTriggered: root.refresh()
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
