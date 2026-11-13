// ~/.config/quickshell/bar/modules/AppLauncherModule.qml
// Propósito: Lanzador de aplicaciones modal y optimizado para Quickshell.
// Lee las entradas de escritorio mediante DesktopEntries y filtra por nombre o descripción.

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

PanelWindow {
    id: launcherWindow

    WlrLayershell.namespace: "qs-applauncher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: false
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function toggle() {
        visible = !visible;
        if (visible) {
            searchInput.text = "";
            searchInput.forceActiveFocus();
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: launcherWindow.visible = false
    }

    MouseArea {
        anchors.fill: parent
        onClicked: launcherWindow.visible = false

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.40)
        }
    }

    Rectangle {
        id: glassBox
        width: 580
        height: 480
        anchors.centerIn: parent
        radius: 20
        color: Qt.rgba(0.08, 0.10, 0.15, 0.90)
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
        border.width: 1
        clip: true

        MouseArea {
            anchors.fill: parent
            preventStealing: true
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Barra de búsqueda
            Rectangle {
                Layout.fillWidth: true
                height: 46
                radius: 14
                color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.color: searchInput.activeFocus ? ThemeService.accentCyan : Qt.rgba(1.0, 1.0, 1.0, 0.12)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Text {
                        text: "🔍"
                        font.pixelSize: 14
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: ThemeService.textPrimary
                        font.pixelSize: 14
                        font.family: ThemeService.monoFont
                        clip: true

                        Text {
                            text: "Buscar aplicación..."
                            color: ThemeService.textMuted
                            visible: !searchInput.text
                            font: searchInput.font
                        }

                        Keys.onDownPressed: appList.incrementCurrentIndex()
                        Keys.onUpPressed: appList.decrementCurrentIndex()
                        Keys.onReturnPressed: {
                            if (appList.currentItem) {
                                appList.currentItem.launch();
                            }
                        }
                    }
                }
            }

            // Lista filtrada de aplicaciones
            ListView {
                id: appList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4

                model: DesktopEntries.applications.values.filter(app =>
                    !app.noDisplay &&
                    (app.name.toLowerCase().includes(searchInput.text.toLowerCase()) ||
                     (app.comment && app.comment.toLowerCase().includes(searchInput.text.toLowerCase())))
                )

                delegate: Rectangle {
                    id: itemDelegate
                    width: appList.width
                    height: 50
                    radius: 10
                    color: ListView.isCurrentItem ? Qt.rgba(1.0, 1.0, 1.0, 0.15) : (delegateMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.08) : "transparent")

                    function launch() {
                        modelData.execute();
                        launcherWindow.visible = false;
                        searchInput.text = "";
                    }

                    MouseArea {
                        id: delegateMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: appList.currentIndex = index
                        onClicked: itemDelegate.launch()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 12

                        Image {
                            source: modelData.icon ? (modelData.icon.startsWith("/") ? ("file://" + modelData.icon) : Quickshell.iconPath(modelData.icon, true)) : ""
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            fillMode: Image.PreserveAspectFit
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: modelData.name
                                color: ThemeService.textPrimary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Text {
                                text: modelData.comment ?? ""
                                color: ThemeService.textSecondary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                visible: text.length > 0
                            }
                        }
                    }
                }
            }
        }
    }
}
