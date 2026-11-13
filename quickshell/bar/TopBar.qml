import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: barWindow

    // Capa Wayland y reserva de espacio en pantalla
    WlrLayershell.namespace: "qs-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    
    // Anclaje arriba, ocupando el ancho completo
    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 45
    color: "transparent"

    // Contenedor principal flotante con efecto cristal
    Rectangle {
        id: barBackground
        anchors.fill: parent
        anchors.margins: 3
        anchors.leftMargin: 6
        anchors.rightMargin: 6

        radius: 14
        color: Qt.rgba(0.06, 0.08, 0.12, 0.72)
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.15)
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12

            // SECCIÓN IZQUIERDA: Workspaces de Hyprland
            RowLayout {
                spacing: 6
            
                Repeater {
                    model: Hyprland.workspaces

                    Rectangle {
                        id: wsIndicator
                        width: modelData.active ? 24 : 10
                        height: 10
                        radius: 5
                        color: modelData.active ? Qt.rgba(0.5, 0.7, 1.0, 0.9) : Qt.rgba(1.0, 1.0, 1.0, 0.25)

                        // Animación fluida de tamaño al cambiar de workspace
                        Behavior on width {
                            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Hyprland.dispatch("workspace " + modelData.id)
                        }
                    }
                }
            }

            // ESPACIADOR CENTRAL
            Item {
                Layout.fillWidth: true
            }
            SystemClock {
                id: clock
                precision: SystemClock.Seconds
            }
            // SECCIÓN CENTRAL: Reloj en tiempo real
            Text {
                id: clockText
                text: Qt.formatDateTime(clock.date, "ddd dd MMM - hh:mm:ss")
                color: "#ffffff"
                font.pixelSize: 13
                font.bold: true
                font.family: "JetBrains Mono"

            }

            // ESPACIADOR DERECHO
            Item {
                Layout.fillWidth: true
            }

            // SECCIÓN DERECHA: Indicadores de estado
            RowLayout {
                spacing: 12

                // Botón rápido para abrir el buscador
                Rectangle {
                    width: 26
                    height: 26
                    radius: 8
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.10)

                    Text {
                        anchors.centerIn: parent
                        text: "🔍"
                        font.pixelSize: 12
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: appLauncher.toggle()
                    }
                }

                // Etiqueta de usuario/host
                Text {
                    text: Quickshell.env("USER") || "hyprdev"
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.6)
                    font.pixelSize: 12
                    font.family: "JetBrains Mono"
                }
                
            }
        }
    }
}