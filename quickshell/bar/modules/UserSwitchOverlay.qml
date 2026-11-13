// ~/.config/quickshell/bar/modules/UserSwitchOverlay.qml
// =============================================================================
// MÓDULO: Transición Elegante de Cambio de Usuario (UserSwitchOverlay.qml)
// =============================================================================
// CÓMO FUNCIONA:
// 1. Al activarse desde `PowerMenu` ("Cambiar de usuario"), `triggerSwitch()`
//    muestra una cortina Liquid Glass con animación de entrada (`fadeInAnim`, 380ms).
// 2. Tras 420ms (`switchTimer`), emite `lockSessionRequested()` para bloquear la
//    sesión actual con `LockScreen` (evitando que quede desbloqueada al volver).
// 3. Acto seguido ejecuta `scripts/switch_user.sh`, que pide a GDM abrir el
//    selector de usuarios (`CreateTransientDisplay`) o activa una sesión existente.
// 4. Finalmente `cleanupTimer` desvanece y oculta el overlay para que no estorbe
//    cuando regreses a esta sesión.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    id: root

    property bool active: false
    property real fadeOpacity: 0.0
    property string currentUser: Quickshell.env("USER") || "Usuario"
    signal lockSessionRequested()

    function triggerSwitch(targetUser) {
        if (root.active) return;
        root.active = true;
        root.fadeOpacity = 0.0;
        fadeInAnim.restart();
        switchTimer.targetUser = targetUser || "";
        switchTimer.restart();
    }

    NumberAnimation {
        id: fadeInAnim
        target: root
        property: "fadeOpacity"
        from: 0.0
        to: 1.0
        duration: 380
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: fadeOutAnim
        target: root
        property: "fadeOpacity"
        from: 1.0
        to: 0.0
        duration: 320
        easing.type: Easing.OutCubic
        onFinished: {
            root.active = false;
        }
    }

    Timer {
        id: switchTimer
        property string targetUser: ""
        interval: 420
        repeat: false
        onTriggered: {
            root.lockSessionRequested();
            switchProc.command = [
                "bash",
                Quickshell.env("HOME") + "/.config/quickshell/scripts/switch_user.sh",
                targetUser
            ];
            switchProc.running = true;
            cleanupTimer.restart();
        }
    }

    Timer {
        id: cleanupTimer
        interval: 1200
        repeat: false
        onTriggered: {
            fadeOutAnim.restart();
        }
    }

    Process {
        id: switchProc
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: overlayWin
            required property var modelData
            screen: modelData
            visible: root.active
            color: "transparent"

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-userswitch"
            WlrLayershell.keyboardFocus: root.active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Rectangle {
                anchors.fill: parent
                opacity: root.fadeOpacity
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#eb090c14" }
                    GradientStop { position: 0.5; color: "#f20d111d" }
                    GradientStop { position: 1.0; color: "#eb090c14" }
                }

                // Tarjeta central Liquid Glass
                Rectangle {
                    anchors.centerIn: parent
                    width: 340
                    height: 170
                    radius: 26
                    color: Qt.rgba(0.08, 0.10, 0.17, 0.86)
                    border.width: 1.3
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
                    scale: 0.92 + 0.08 * root.fadeOpacity

                    // Reflejo superior
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 28
                        anchors.rightMargin: 28
                        height: 1.5
                        opacity: 0.55
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: "#ffffff" }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 12

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 54
                            height: 54
                            radius: 27
                            color: Qt.rgba(ThemeService.accentCyan.r, ThemeService.accentCyan.g, ThemeService.accentCyan.b, 0.18)
                            border.width: 1.4
                            border.color: Qt.rgba(ThemeService.accentCyan.r, ThemeService.accentCyan.g, ThemeService.accentCyan.b, 0.55)

                            Text {
                                anchors.centerIn: parent
                                text: "⇄"
                                color: ThemeService.accentCyan
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 24
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Cambiando de usuario..."
                            color: ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Protegiendo sesión de " + root.currentUser
                            color: ThemeService.textSecondary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }
}
