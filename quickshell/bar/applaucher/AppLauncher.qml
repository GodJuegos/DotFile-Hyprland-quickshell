import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: launcherWindow

    // Capa Overlay de Wayland y foco exclusivo al abrirse
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: false
    anchors{
        top:true
        bottom: true
        left:true
        right:true
    }
    color: "transparent"

    // Cerrar al pulsar Escape
    Shortcut {
        sequence: "Escape"
        onActivated: launcherWindow.visible = false
    }

    // Cerrar al hacer clic fuera de la caja
    MouseArea {
        anchors.fill: parent
        onClicked: launcherWindow.visible = false
    }

    // Tarjeta central estilo cristal de smartphone
    Rectangle {
        id: glassBox
        width: 580
        height: 480
        anchors.centerIn: parent

        radius: 16
        color: Qt.rgba(0.07,0.07,0.09,0.60)
        border.width: 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.10, 0.11, 0.15, 0.78) }
            GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.06, 0.09, 0.68) }
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Campo de texto para buscar
            Rectangle {
                Layout.fillWidth: true
                height: 46
                radius: 14
                color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.color: searchInput.activeFocus ? Qt.rgba(0.5, 0.7, 1.0, 0.5) : Qt.rgba(1.0, 1.0, 1.0, 0.1)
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
                        color: "#ffffff"
                        font.pixelSize: 14
                        font.family: "JetBrains Mono"
                        clip: true

                        Text {
                            text: "Buscar aplicación..."
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.3)
                            visible: !searchInput.text
                            font: searchInput.font
                        }

                        Keys.onDownPressed: appList.incrementCurrentIndex()
                        Keys.onUpPressed: appList.decrementCurrentIndex()
                        Keys.onReturnPressed: {
                            if (appList.currentItem) {
                                appList.currentItem.launch()
                            }
                        }
                    }
                }
            }

            // Lista de aplicaciones
            ListView {
                id: appList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4

                model: DesktopEntries.applications.values.filter(app =>!app.noDisplay &&(app.name.toLowerCase().includes(searchInput.text.toLowerCase()) ||(app.comment && app.comment.toLowerCase().includes(searchInput.text.toLowerCase())))
)

                delegate: Rectangle {
                    id: itemDelegate
                    width: appList.width
                    height: 50
                    radius: 10
                    color: ListView.isCurrentItem ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : "transparent"

                    function launch() {
                        modelData.execute();
                        launcherWindow.visible = false;
                        searchInput.text = "";
                    }

                    MouseArea {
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
                            source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            fillMode: Image.PreserveAspectFit
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: modelData.name
                                color: "#ffffff"
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Text {
                                text: modelData.comment ?? ""
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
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

    function toggle() {
        visible = !visible;
        if (visible) {
            searchInput.text = "";
            searchInput.forceActiveFocus();
        }
    }
}