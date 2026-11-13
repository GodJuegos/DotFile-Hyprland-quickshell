// ~/.config/quickshell/bar/modules/NotificationMenu.qml
// =============================================================================
// MÓDULO: Panel de Notificaciones en el Reloj Central (NotificationMenu.qml)
// =============================================================================
// CÓMO FUNCIONA:
//   - Se abre al hacer clic en la hora (`TimeDateModule.qml` -> `Bar.qml`).
//   - Lee directamente `NotificationService.historyList` y marca como leídas
//     todas las notificaciones (`markAllRead()`).
//   - Se cierra automáticamente al sacar el puntero del cuadro (`closeTimer`),
//     al hacer clic fuera o al presionar Escape.
// =============================================================================
// QUÉ PUEDES CAMBIAR SOLO AQUÍ (sin tocar otros archivos):
//   * Tamaño del panel -> `width` / `height` de `dropContainer` (390 x 410).
//   * Color de fondo cristalino -> `cardBgColor` ("#eb11141d").
//   * Tiempo para auto-cerrarse al salir el ratón -> `closeTimer.interval` (340 ms).
//   * Máximo de líneas del cuerpo -> `maximumLineCount: 3` en el `Text` del cuerpo.
// SI NECESITAS UN NUEVO ATRIBUTO (ej. icono grande o urgencia):
//   * Añádelo en `services/NotificationService.qml` (en `entry`) y luego
//     léelo aquí con `modelData.tuNuevoCampo`.
// SI CAMBIAS EL NOMBRE DEL MÓDULO O ARCHIVO:
//   * Actualiza `bar/modules/qmldir` y `bar/Bar.qml`.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services"

PanelWindow {
    id: root

    visible: false
    color: "transparent"

    WlrLayershell.namespace: "qs-notifmenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: -1

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    readonly property color accentColor: ThemeService.accentCyan
    readonly property color cardBgColor: "#eb11141d"

    property bool mouseHasEntered: false
    property real dropProgress: 0.0

    function open() {
        closeTimer.stop();
        mouseHasEntered = false;
        NotificationService.markAllRead();
        visible = true;
        dropProgress = 0.0;
        openAnim.restart();
    }

    function close() {
        closeTimer.stop();
        mouseHasEntered = false;
        visible = false;
    }

    function toggle() {
        if (visible) close();
        else open();
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "dropProgress"
        from: 0.0
        to: 1.0
        duration: 320
        easing.type: Easing.OutBack
        easing.overshoot: 0.85
    }

    Timer {
        id: closeTimer
        interval: 340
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

    // =========================================================================
    // CONTENEDOR DESPLEGABLE CENTRADO DEBAJO DE LA HORA
    // =========================================================================
    Item {
        id: dropContainer
        width: 390
        height: 410

        anchors.top: parent.top
        anchors.topMargin: ConfigService.barPosition === "top"
            ? (ConfigService.barThickness + ConfigService.barMargin + 2)
            : 14
        anchors.horizontalCenter: parent.horizontalCenter

        transformOrigin: Item.Top
        scale: 0.86 + 0.14 * root.dropProgress
        opacity: Math.min(1.0, root.dropProgress * 1.35)

        // Cuello cóncavo de agua centrado unido al cristal de la hora
        Canvas {
            anchors.bottom: panelCard.top
            anchors.horizontalCenter: panelCard.horizontalCenter
            width: 112
            height: 10
            visible: ConfigService.barPosition === "top"
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = root.cardBgColor;
                ctx.beginPath();
                ctx.moveTo(0, height);
                ctx.quadraticCurveTo(20, height, 26, 0);
                ctx.lineTo(width - 26, 0);
                ctx.quadraticCurveTo(width - 20, height, width, height);
                ctx.closePath();
                ctx.fill();
            }
        }

        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: 24
            color: root.cardBgColor
            border.width: 1.4
            border.color: Qt.rgba(0.39, 0.82, 1.0, 0.28)
            clip: true

            focus: root.visible
            Keys.onEscapePressed: root.close()

            // Brillo superior de refracción tipo cristal
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                height: 1.5
                opacity: 0.65
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#ffffff" }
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

            // 1. CABECERA DEL HISTORIAL DE NOTIFICACIONES
            Item {
                id: headerRow
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 16
                height: 36

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        text: "💧"
                        font.pixelSize: 15
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Notificaciones"
                        color: ThemeService.textPrimary
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        height: 20
                        width: countTxt.implicitWidth + 12
                        radius: 10
                        color: "#232838"
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            id: countTxt
                            anchors.centerIn: parent
                            text: String(NotificationService.historyList.length)
                            color: root.accentColor
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                    }
                }

                // Botón Limpiar Todo
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 86
                    height: 28
                    radius: 10
                    color: NotificationService.historyList.length > 0 ? "#38212b" : "#1c202c"
                    border.width: 1
                    border.color: NotificationService.historyList.length > 0 ? "#66f38ba8" : "#22ffffff"
                    opacity: NotificationService.historyList.length > 0 ? 1.0 : 0.45

                    Text {
                        anchors.centerIn: parent
                        text: "Limpiar todo"
                        color: NotificationService.historyList.length > 0 ? "#f38ba8" : ThemeService.textMuted
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: NotificationService.historyList.length > 0
                        onClicked: NotificationService.clearAll()
                    }
                }
            }

            Rectangle {
                id: divider
                anchors.top: headerRow.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 8
                height: 1
                color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
            }

            // 2. ESTADO VACÍO
            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 16
                spacing: 8
                visible: NotificationService.historyList.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "💧"
                    font.pixelSize: 30
                    opacity: 0.5
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Sin notificaciones pendientes"
                    color: ThemeService.textSecondary
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Cuando llegue una, caerá aquí como una gota"
                    color: ThemeService.textMuted
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 11
                }
            }

            // 3. LISTA DESPLAZABLE DE NOTIFICACIONES
            Flickable {
                anchors.top: divider.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 14
                contentHeight: notifCol.implicitHeight
                clip: true
                visible: NotificationService.historyList.length > 0

                Column {
                    id: notifCol
                    width: parent.width
                    spacing: 9

                    Repeater {
                        model: NotificationService.historyList

                        delegate: Rectangle {
                            required property var modelData
                            width: notifCol.width
                            height: Math.max(66, textCol.implicitHeight + 22)
                            radius: 14
                            color: "#991a1e2b"
                            border.width: 1
                            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)

                            Row {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 10

                                // Icono de la app
                                Rectangle {
                                    width: 36
                                    height: 36
                                    radius: 10
                                    color: Qt.rgba(0.18, 0.77, 0.84, 0.16)
                                    anchors.top: parent.top

                                    Image {
                                        anchors.centerIn: parent
                                        width: 22
                                        height: 22
                                        fillMode: Image.PreserveAspectFit
                                        source: (modelData.appIcon && modelData.appIcon !== "")
                                            ? Quickshell.iconPath(modelData.appIcon, true)
                                            : ""
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !modelData.appIcon || modelData.appIcon === ""
                                        text: "💧"
                                        font.pixelSize: 16
                                    }
                                }

                                // Título, cuerpo y hora
                                Column {
                                    id: textCol
                                    width: parent.width - 74
                                    spacing: 2

                                    Row {
                                        width: parent.width
                                        spacing: 6

                                        Text {
                                            text: modelData.appName
                                            color: root.accentColor
                                            font.family: ThemeService.fontFamily
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            text: "• " + modelData.timeText
                                            color: ThemeService.textMuted
                                            font.family: ThemeService.fontFamily
                                            font.pixelSize: 10
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        text: modelData.summary
                                        color: ThemeService.textPrimary
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        visible: modelData.body !== ""
                                        text: modelData.body
                                        color: ThemeService.textSecondary
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                }

                                // Botón cerrar notificación individual
                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: "#252a3a"
                                    anchors.top: parent.top

                                    Text {
                                        anchors.centerIn: parent
                                        text: "✕"
                                        color: ThemeService.textMuted
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationService.dismissItem(modelData.uid)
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
