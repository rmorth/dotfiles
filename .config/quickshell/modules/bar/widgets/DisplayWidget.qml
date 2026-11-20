import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services.display
import qs.modules.display

Item {
    id: root
    implicitWidth: barRow.implicitWidth + 8
    implicitHeight: Theme.barHeight
    property bool popupOpen: false

    onPopupOpenChanged: {
        DisplayState.panelOpen = popupOpen;
        if (popupOpen) DisplayState.refresh();
    }

    Connections {
        target: root.QsWindow.window
        function onCloseAllPopups() {
            root.popupOpen = false;
        }
    }

    GlobalShortcut {
        name: "display-toggle"
        description: "Toggle display settings popup"
        onPressed: root.popupOpen = !root.popupOpen
    }

    HyprlandFocusGrab {
        windows: [popup]
        active: root.popupOpen && popup.visible
        onCleared: root.popupOpen = false
    }

    Row {
        id: barRow
        anchors.centerIn: parent
        spacing: 4

        Text {
            text: "󰍹"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize + 2
            color: root.popupOpen ? Theme.accent
                : DisplayState.hdrActive ? Theme.accent
                : Theme.text
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: DisplayState.rateDisplay
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 3
            color: Theme.textMuted
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            const shouldOpen = !root.popupOpen;
            root.QsWindow.window?.closeAllPopups();
            root.popupOpen = shouldOpen;
        }
    }

    PopupWindow {
        id: popup
        anchor.window: root.QsWindow.window
        anchor.adjustment: PopupAdjustment.SlideX | PopupAdjustment.SlideY
        anchor.onAnchoring: {
            const window = root.QsWindow.window;
            if (window && window.contentItem) {
                const point = root.mapToItem(window.contentItem, 0, 0);
                const px = point.x + root.width / 2 - popup.width / 2;
                const py = point.y + root.height;
                popup.anchor.rect = Qt.rect(
                    Math.max(0, Math.min(px, window.width - popup.width)),
                    py, 1, 1
                );
            }
        }
        visible: root.popupOpen
        implicitWidth: displayCenter.implicitWidth
        implicitHeight: displayCenter.implicitHeight
        color: "transparent"

        onVisibleChanged: {
            if (!visible)
                root.popupOpen = false;
            else
                displayCenter.forceActiveFocus();
        }

        DisplayCenter {
            id: displayCenter
            anchors.fill: parent
            onDismissed: root.popupOpen = false
        }
    }
}
