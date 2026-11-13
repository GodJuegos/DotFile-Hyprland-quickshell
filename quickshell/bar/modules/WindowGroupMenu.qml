// ~/.config/quickshell/bar/modules/WindowGroupMenu.qml
// =============================================================================
// MÓDULO: Menú Desplegable de Ventanas Agrupadas (WindowGroupMenu.qml)
// =============================================================================
// Propósito: Al hacer CLIC DERECHO sobre cualquier icono de aplicación en la
// barra (ej. Kitty, Vivaldi, Antigravity), abre este menú Liquid Glass con
// todas las ventanas abiertas de esa app:
//   - Haz clic en una ventana -> te lleva directo a su escritorio y la enfoca
//     (o la restaura si estaba minimizada).
//   - Botones en cada ventana (útiles incluso en apps sin barra como Kitty):
//       `_` : Minimizar (saca de pantalla y recorre las demás ventanas)
//       `□` : Maximizar / Restaurar (funciona en modo flotante y mosaico)
//       `⊡` : Alternar Flotante / Mosaico
//       `✕` : Cerrar esa ventana
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Si borras o quitas `WindowGroupMenu.qml`, al hacer clic derecho sobre una
//   app en la barra (`WindowListModule.qml`) ya NO abrirá el selector de
//   ventanas múltiples ni los botones individuales (`_`, `□`, `⊡`, `✕`).
// - `Bar.qml` fallará al iniciar Quickshell si aún instancia `WindowGroupMenu`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Registrar o quitar la línea
//    `WindowGroupMenu 1.0 WindowGroupMenu.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Instancia `WindowGroupMenu { id: windowGroupMenu }`
//    y pasa `groupMenu: windowGroupMenu` dentro de `WindowListModule`.
// 3. `~/.config/quickshell/bar/modules/WindowListModule.qml`: Llama a
//    `groupMenu.openForGroup(...)` al recibir clic derecho.
// 4. `~/.config/hypr/config/rules.lua`: Regla `hl.layer_rule` para el namespace
//    `qs-window-group-menu` (blur, ignore_alpha y animaciones).
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services"

PanelWindow {
    id: root

    visible: false
    color: "transparent"

    WlrLayershell.namespace: "qs-windowgroup"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: -1

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    readonly property color cardBgColor: "#eb11141d"
    property var groupData: null
    property real anchorX: 120
    property bool mouseHasEntered: false
    property real dropProgress: 0.0

    function openGroup(group, posX) {
        closeTimer.stop();
        mouseHasEntered = false;
        groupData = group;
        anchorX = posX || 120;
        visible = true;
        dropProgress = 0.0;
        openAnim.restart();
    }

    function close() {
        closeTimer.stop();
        mouseHasEntered = false;
        visible = false;
    }

    function runHypr(dispatchStr) {
        Quickshell.execDetached(["hyprctl", "dispatch", dispatchStr]);
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "dropProgress"
        from: 0.0
        to: 1.0
        duration: 280
        easing.type: Easing.OutBack
        easing.overshoot: 0.8
    }

    Timer {
        id: closeTimer
        interval: 320
        repeat: false
        onTriggered: {
            if (!panelHover.hovered) {
                root.close();
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    Item {
        id: dropContainer
        width: 348
        height: Math.min(380, 68 + (root.groupData && root.groupData.windows ? root.groupData.windows.length * 52 : 52))

        anchors.top: parent.top
        anchors.topMargin: ConfigService.barPosition === "top"
            ? (ConfigService.barThickness + ConfigService.barMargin + 2)
            : 14
        x: Math.max(12, Math.min(root.width - width - 12, root.anchorX - width * 0.25))

        transformOrigin: Item.TopLeft
        scale: 0.88 + 0.12 * root.dropProgress
        opacity: Math.min(1.0, root.dropProgress * 1.4)

        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: 20
            color: root.cardBgColor
            border.width: 1.3
            border.color: Qt.rgba(0.39, 0.82, 1.0, 0.30)
            clip: true

            focus: root.visible
            Keys.onEscapePressed: root.close()

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                height: 1.5
                opacity: 0.6
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: ThemeService.accentCyan }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: mouse => mouse.accepted = true
            }

            HoverHandler {
                id: panelHover
                onHoveredChanged: {
                    if (hovered) {
                        root.mouseHasEntered = true;
                        closeTimer.stop();
                    } else if (root.mouseHasEntered) {
                        closeTimer.restart();
                    }
                }
            }

            Column {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                // Cabecera con nombre de la app y cantidad de ventanas
                Item {
                    width: parent.width
                    height: 26

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Image {
                            width: 18
                            height: 18
                            fillMode: Image.PreserveAspectFit
                            source: root.groupData ? (root.groupData.iconSource || "") : ""
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: root.groupData ? root.groupData.displayName : "Ventanas"
                            color: ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: (root.groupData && root.groupData.windows ? root.groupData.windows.length : 0) + " abiertas"
                        color: ThemeService.accentCyan
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                }

                // Lista de ventanas abiertas de esta app
                Flickable {
                    width: parent.width
                    height: parent.height - 42
                    contentHeight: winCol.implicitHeight
                    clip: true

                    Column {
                        id: winCol
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: root.groupData ? root.groupData.windows : []

                            delegate: Rectangle {
                                id: winRow
                                required property var modelData
                                width: winCol.width
                                height: 44
                                radius: 12
                                color: modelData.activated
                                    ? Qt.rgba(0.18, 0.77, 0.84, 0.22)
                                    : "#991a1e2b"
                                border.width: 1
                                border.color: modelData.activated
                                    ? ThemeService.accentCyan
                                    : Qt.rgba(1.0, 1.0, 1.0, 0.10)

                                // Clic en la fila -> enfoca/restaura y salta a esa ventana
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        winRow.modelData.activate();
                                        root.close();
                                    }
                                }

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    // Indicador de ventana activa
                                    Rectangle {
                                        width: 7
                                        height: 7
                                        radius: 3.5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: winRow.modelData.activated ? ThemeService.accentCyan : "#585b70"
                                    }

                                    Text {
                                        width: parent.width - 134
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: winRow.modelData.title || winRow.modelData.appId
                                        color: ThemeService.textPrimary
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 12
                                        font.weight: winRow.modelData.activated ? Font.Bold : Font.Normal
                                        elide: Text.ElideRight
                                    }

                                    // 4 botones de control directo por ventana
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4

                                        // Minimizar / Ocultar
                                        Rectangle {
                                            width: 24; height: 24; radius: 7
                                            color: "#252a3a"
                                            Text { anchors.centerIn: parent; text: "_"; color: ThemeService.textSecondary; font.pixelSize: 12; font.bold: true }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    winRow.modelData.activate();
                                                    root.runHypr("hl.dsp.window.move({ workspace = 'special:minimized', follow = false })");
                                                    root.close();
                                                }
                                            }
                                        }

                                        // Maximizar (respeta barra superior, funciona en flotante y mosaico)
                                        Rectangle {
                                            width: 24; height: 24; radius: 7
                                            color: "#252a3a"
                                            Text { anchors.centerIn: parent; text: "□"; color: ThemeService.accentCyan; font.pixelSize: 12 }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    winRow.modelData.activate();
                                                    root.runHypr("hl.dsp.window.fullscreen({ mode = 1, action = 'toggle' })");
                                                    root.close();
                                                }
                                            }
                                        }

                                        // Alternar Flotante
                                        Rectangle {
                                            width: 24; height: 24; radius: 7
                                            color: "#252a3a"
                                            Text { anchors.centerIn: parent; text: "⊡"; color: "#ffd60a"; font.pixelSize: 12 }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    winRow.modelData.activate();
                                                    root.runHypr("hl.dsp.window.float({ action = 'toggle' })");
                                                    root.close();
                                                }
                                            }
                                        }

                                        // Cerrar
                                        Rectangle {
                                            width: 24; height: 24; radius: 7
                                            color: "#38212b"
                                            Text { anchors.centerIn: parent; text: "✕"; color: "#f38ba8"; font.pixelSize: 11; font.bold: true }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    winRow.modelData.close();
                                                    root.close();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
