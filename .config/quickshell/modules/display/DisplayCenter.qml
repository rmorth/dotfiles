pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.display

FocusScope {
    id: root
    implicitWidth: 480
    implicitHeight: content.implicitHeight + 28
    focus: true

    readonly property int pfs: Theme.popupFontSize
    signal dismissed

    property int focusedSection: 0
    property real pendingBrightness: -1
    property real pendingSaturation: -1
    readonly property bool hasPendingBrightness: pendingBrightness >= 0
    readonly property bool hasPendingSaturation: pendingSaturation >= 0
    readonly property int sectionCount: {
        let n = 4; // resolution, rate, scale, vrr
        if (DisplayState.vrrCapable) n++;
        n++; // tearing
        if (DisplayState.hdrCapable) n++; // hdr toggle
        if (DisplayState.hdrActive) n += 2; // brightness, saturation
        return n;
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_J || event.key === Qt.Key_Down) {
            focusedSection = Math.min(focusedSection + 1, sectionCount - 1);
            event.accepted = true;
        } else if (event.key === Qt.Key_K || event.key === Qt.Key_Up) {
            focusedSection = Math.max(focusedSection - 1, 0);
            event.accepted = true;
        } else if (event.key === Qt.Key_H || event.key === Qt.Key_Left) {
            adjustFocused(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_L || event.key === Qt.Key_Right) {
            adjustFocused(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            activateFocused();
            event.accepted = true;
        }
    }
    Keys.onEscapePressed: { pendingBrightness = -1; pendingSaturation = -1; dismissed(); }

    onFocusedSectionChanged: {
        if (getSectionName(focusedSection) !== "sdrBrightness") pendingBrightness = -1;
        if (getSectionName(focusedSection) !== "sdrSaturation") pendingSaturation = -1;
    }

    function getSectionIndex(name) {
        const order = ["resolution", "rate", "scale", "vrr", "tearing", "hdr", "sdrBrightness", "sdrSaturation"];
        let idx = 0;
        for (const s of order) {
            if (s === "vrr" && !DisplayState.vrrCapable) continue;
            if (s === "hdr" && !DisplayState.hdrCapable) continue;
            if (s === "sdrBrightness" && !DisplayState.hdrActive) continue;
            if (s === "sdrSaturation" && !DisplayState.hdrActive) continue;
            if (s === name) return idx;
            idx++;
        }
        return -1;
    }

    function getSectionName(idx) {
        const order = ["resolution", "rate", "scale", "vrr", "tearing", "hdr", "sdrBrightness", "sdrSaturation"];
        let count = 0;
        for (const s of order) {
            if (s === "vrr" && !DisplayState.vrrCapable) continue;
            if (s === "hdr" && !DisplayState.hdrCapable) continue;
            if (s === "sdrBrightness" && !DisplayState.hdrActive) continue;
            if (s === "sdrSaturation" && !DisplayState.hdrActive) continue;
            if (count === idx) return s;
            count++;
        }
        return "";
    }

    function adjustFocused(dir) {
        const name = getSectionName(focusedSection);
        if (name === "resolution") {
            const resolutions = DisplayState.resolutions;
            const curIdx = resolutions.indexOf(DisplayState.resolution);
            const newIdx = Math.max(0, Math.min(curIdx + dir, resolutions.length - 1));
            if (newIdx !== curIdx && resolutions[newIdx]) {
                const res = resolutions[newIdx];
                const [w, h] = res.split("x");
                const rates = DisplayState.ratesForResolution[res] || [];
                DisplayState.setMode(w, h, rates[0] || 60);
            }
        } else if (name === "rate") {
            const rates = DisplayState.ratesForResolution[DisplayState.resolution] || [];
            const curRate = Math.round(DisplayState.refreshRate * 100) / 100;
            let curIdx = 0;
            let minDiff = Infinity;
            for (let i = 0; i < rates.length; i++) {
                const diff = Math.abs(rates[i] - curRate);
                if (diff < minDiff) { minDiff = diff; curIdx = i; }
            }
            const newIdx = Math.max(0, Math.min(curIdx - dir, rates.length - 1));
            if (newIdx !== curIdx && rates[newIdx]) {
                const [w, h] = DisplayState.resolution.split("x");
                DisplayState.setMode(w, h, rates[newIdx]);
            }
        } else if (name === "scale") {
            const scales = [1.0, 1.25, 1.5, 1.75, 2.0];
            let curIdx = 0;
            let minDiff = Infinity;
            for (let i = 0; i < scales.length; i++) {
                const diff = Math.abs(scales[i] - DisplayState.scale);
                if (diff < minDiff) { minDiff = diff; curIdx = i; }
            }
            const newIdx = Math.max(0, Math.min(curIdx + dir, scales.length - 1));
            if (newIdx !== curIdx) DisplayState.setScale(scales[newIdx]);
        } else if (name === "sdrBrightness") {
            const base = hasPendingBrightness ? pendingBrightness : DisplayState.sdrBrightness;
            pendingBrightness = Math.round(Math.max(0.5, Math.min(3.0, base + dir * 0.1)) * 10) / 10;
        } else if (name === "sdrSaturation") {
            const base = hasPendingSaturation ? pendingSaturation : DisplayState.sdrSaturation;
            pendingSaturation = Math.round(Math.max(0.0, Math.min(2.0, base + dir * 0.1)) * 10) / 10;
        }
    }

    function activateFocused() {
        const name = getSectionName(focusedSection);
        if (name === "hdr") DisplayState.toggleHdr();
        else if (name === "vrr") DisplayState.setVrr(DisplayState.vrr ? 0 : 1);
        else if (name === "tearing") DisplayState.setTearing(!DisplayState.allowTearing);
        else if (name === "sdrBrightness" && hasPendingBrightness) {
            DisplayState.setSdrBrightness(pendingBrightness);
            pendingBrightness = -1;
        } else if (name === "sdrSaturation" && hasPendingSaturation) {
            DisplayState.setSdrSaturation(pendingSaturation);
            pendingSaturation = -1;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.surface
        border.color: Theme.border
        border.width: 1
        radius: 4
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: "Display"
                font.family: Theme.fontFamily
                font.pixelSize: pfs + 2
                font.bold: true
                color: Theme.textBright
            }
            Text {
                text: DisplayState.model
                font.family: Theme.fontFamily
                font.pixelSize: pfs - 3
                color: Theme.textMuted
                elide: Text.ElideRight
                Layout.maximumWidth: 220
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Resolution
        SettingRow {
            label: "Resolution"
            value: DisplayState.resolution
            hint: "← →"
            isFocused: focusedSection === getSectionIndex("resolution")
            onClicked: focusedSection = getSectionIndex("resolution")
        }

        // Refresh rate
        SettingRow {
            label: "Refresh Rate"
            value: DisplayState.rateDisplay
            hint: "← →"
            isFocused: focusedSection === getSectionIndex("rate")
            onClicked: focusedSection = getSectionIndex("rate")
        }

        // Scale
        SettingRow {
            label: "Scale"
            value: DisplayState.scale.toFixed(2) + "x"
            hint: "← →"
            isFocused: focusedSection === getSectionIndex("scale")
            onClicked: focusedSection = getSectionIndex("scale")
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // VRR
        ToggleRow {
            visible: DisplayState.vrrCapable
            label: "Variable Refresh Rate"
            active: DisplayState.vrr
            isFocused: focusedSection === getSectionIndex("vrr")
            onClicked: { focusedSection = getSectionIndex("vrr"); DisplayState.setVrr(DisplayState.vrr ? 0 : 1); }
        }

        // Tearing
        ToggleRow {
            label: "Allow Tearing"
            active: DisplayState.allowTearing
            isFocused: focusedSection === getSectionIndex("tearing")
            onClicked: { focusedSection = getSectionIndex("tearing"); DisplayState.setTearing(!DisplayState.allowTearing); }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border; visible: DisplayState.hdrCapable }

        // HDR
        ToggleRow {
            visible: DisplayState.hdrCapable
            label: "HDR"
            active: DisplayState.hdrActive
            isFocused: focusedSection === getSectionIndex("hdr")
            onClicked: { focusedSection = getSectionIndex("hdr"); DisplayState.toggleHdr(); }
        }

        // SDR Brightness
        SliderRow {
            visible: DisplayState.hdrActive
            label: "SDR Brightness"
            value: hasPendingBrightness ? pendingBrightness : DisplayState.sdrBrightness
            from: 0.5
            to: 3.0
            pending: hasPendingBrightness
            isFocused: focusedSection === getSectionIndex("sdrBrightness")
            onClicked: focusedSection = getSectionIndex("sdrBrightness")
            onAdjusted: v => { pendingBrightness = Math.round(v * 10) / 10; }
        }

        // SDR Saturation
        SliderRow {
            visible: DisplayState.hdrActive
            label: "SDR Saturation"
            value: hasPendingSaturation ? pendingSaturation : DisplayState.sdrSaturation
            from: 0.0
            to: 2.0
            pending: hasPendingSaturation
            isFocused: focusedSection === getSectionIndex("sdrSaturation")
            onClicked: focusedSection = getSectionIndex("sdrSaturation")
            onAdjusted: v => { pendingSaturation = Math.round(v * 10) / 10; }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

        // Hints
        Text {
            text: "J/K: navigate  H/L: adjust  Enter: toggle/apply  Esc: close"
            font.family: Theme.fontFamily
            font.pixelSize: pfs - 4
            color: Theme.textMuted
        }
    }

    component SettingRow: Rectangle {
        property string label
        property string value
        property string hint
        property bool isFocused: false
        signal clicked

        Layout.fillWidth: true
        implicitHeight: 36
        radius: 3
        color: isFocused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15) : "transparent"
        border.width: isFocused ? 1 : 0
        border.color: Theme.accent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8

            Text {
                text: label
                font.family: Theme.fontFamily
                font.pixelSize: pfs
                color: Theme.textBright
            }
            Item { Layout.fillWidth: true }
            Text {
                visible: isFocused
                text: hint
                font.family: Theme.fontFamily
                font.pixelSize: pfs - 4
                color: Theme.textMuted
            }
            Text {
                text: value
                font.family: Theme.fontFamily
                font.pixelSize: pfs
                font.bold: true
                color: Theme.accent
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    component ToggleRow: Rectangle {
        property string label
        property bool active: false
        property bool isFocused: false
        signal clicked

        Layout.fillWidth: true
        implicitHeight: 36
        radius: 3
        color: isFocused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15) : "transparent"
        border.width: isFocused ? 1 : 0
        border.color: Theme.accent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 12

            Text {
                text: label
                font.family: Theme.fontFamily
                font.pixelSize: pfs
                color: Theme.textBright
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 44
                height: 22
                radius: 11
                color: active ? Theme.accent : Theme.border
                Behavior on color { ColorAnimation { duration: 150 } }
                Rectangle {
                    width: 18
                    height: 18
                    radius: 9
                    anchors.verticalCenter: parent.verticalCenter
                    x: active ? parent.width - width - 2 : 2
                    color: Theme.textBright
                    Behavior on x { NumberAnimation { duration: 150 } }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: parent.parent.parent.clicked()
                }
            }
        }
    }

    component SliderRow: Rectangle {
        property string label
        property real value: 1.0
        property real from: 0.0
        property real to: 2.0
        property bool isFocused: false
        property bool pending: false
        signal clicked
        signal adjusted(real v)

        Layout.fillWidth: true
        implicitHeight: 48
        radius: 3
        color: isFocused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15) : "transparent"
        border.width: isFocused ? 1 : 0
        border.color: Theme.accent

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: label
                    font.family: Theme.fontFamily
                    font.pixelSize: pfs - 1
                    color: Theme.textBright
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: pending && isFocused
                    text: "Enter to apply"
                    font.family: Theme.fontFamily
                    font.pixelSize: pfs - 4
                    color: Theme.textMuted
                }
                Text {
                    text: value.toFixed(1)
                    font.family: Theme.fontFamily
                    font.pixelSize: pfs - 1
                    font.bold: true
                    color: pending ? Theme.success : Theme.accent
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 6
                radius: 3
                color: Theme.border

                Rectangle {
                    width: Math.max(6, parent.width * ((value - from) / (to - from)))
                    height: parent.height
                    radius: 3
                    color: pending ? Theme.success : Theme.accent
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        parent.parent.parent.parent.clicked();
                        const ratio = mouse.x / width;
                        const v = from + ratio * (to - from);
                        const clamped = Math.max(from, Math.min(to, Math.round(v * 10) / 10));
                        adjusted(clamped);
                    }
                }
            }
        }
    }
}
