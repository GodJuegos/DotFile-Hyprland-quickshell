// ~/.config/quickshell/bar/modules/PowerMenu.qml
// =============================================================================
// MÓDULO: Menú de Apagado Estilo GNOME con Efecto Agua (PowerMenu.qml)
// =============================================================================
// CARACTERÍSTICAS:
// 1. Diseño limpio estilo GNOME Power Menu desplegable desde la barra superior
//    con cuello líquido cóncavo ("efecto gota de agua") y cristal translúcido.
// 2. Conserva el hook de animación de agua (`LiquidHoldButton` / `WaterFill`):
//    al presionar o mantener cualquier opción (Apagar, Reiniciar, Suspender,
//    Bloquear, Cerrar Sesión), la cápsula se llena de izquierda a derecha con
//    olas de agua y ejecuta la acción al completarse.
// 3. Auto-cierre inteligente cuando el puntero entra al cuadro y luego sale,
//    al hacer clic afuera o al presionar Escape.
// =============================================================================
// CÓMO AGREGAR UN NUEVO BOTÓN AL MENÚ DE APAGADO:
// 1. Copia uno de los bloques `LiquidHoldButton { ... }` dentro de `actionsColumn`.
// 2. Cambia `iconText`, `labelText`, `subText`, `waveColor` y `onTriggered`.
// =============================================================================
// CÓMO CAMBIAR COLORES Y TIEMPOS:
// - `cardBgColor`: Fondo de la tarjeta GNOME (usa "#e611131a" para cristal oscuro).
// - `holdDuration`: Milisegundos que tarda el agua en llenar el botón (ej. 850).
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"
import "../../components"

PanelWindow {
    id: root

    visible: false
    color: "transparent"

    WlrLayershell.namespace: "qs-powermenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: -1

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Colores personalizables
    readonly property color accentColor: "#e87898"
    readonly property color cardBgColor: "#eb12141c"

    signal lockRequested()
    signal switchUserRequested()

    // Control de cierre automático al salir con el puntero
    property bool mouseHasEntered: false
    property real dropProgress: 0.0

    function open() {
        closeTimer.stop();
        mouseHasEntered = false;
        resetAllWaterButtons();
        visible = true;
        dropProgress = 0.0;
        openAnim.restart();
    }

    function close() {
        closeTimer.stop();
        mouseHasEntered = false;
        resetAllWaterButtons();
        visible = false;
    }

    function toggle() {
        if (visible) close();
        else open();
    }

    function resetAllWaterButtons() {
        if (btnPowerOff) btnPowerOff.resetWater();
        if (btnReboot) btnReboot.resetWater();
        if (btnSuspend) btnSuspend.resetWater();
        if (btnLock) btnLock.resetWater();
        if (btnSwitchUser) btnSwitchUser.resetWater();
        if (btnLogout) btnLogout.resetWater();
    }

    function runAction(cmd) {
        actionProc.command = ["bash", "-c", cmd];
        actionProc.running = true;
        root.close();
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "dropProgress"
        from: 0.0
        to: 1.0
        duration: 320
        easing.type: Easing.OutBack
        easing.overshoot: 0.8
    }

    Process {
        id: actionProc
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

    // =========================================================================
    // CONTENEDOR DESPLEGABLE ESTILO GNOME DESDE LA BARRA SUPERIOR
    // =========================================================================
    Item {
        id: dropContainer
        width: 286
        height: 382

        anchors.top: parent.top
        anchors.topMargin: ConfigService.barPosition === "top"
            ? (ConfigService.barThickness + ConfigService.barMargin + 2)
            : 14
        anchors.right: parent.right
        anchors.rightMargin: ConfigService.barMargin + 4

        transformOrigin: Item.TopRight
        scale: 0.86 + 0.14 * root.dropProgress
        opacity: Math.min(1.0, root.dropProgress * 1.35)

        // Cuello cóncavo superior ("efecto agua" unido al botón de la barra)
        Canvas {
            anchors.bottom: panelCard.top
            anchors.right: panelCard.right
            anchors.rightMargin: 8
            width: 84
            height: 10
            visible: ConfigService.barPosition === "top"
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = root.cardBgColor;
                ctx.beginPath();
                ctx.moveTo(0, height);
                ctx.quadraticCurveTo(16, height, 22, 0);
                ctx.lineTo(width - 22, 0);
                ctx.quadraticCurveTo(width - 16, height, width, height);
                ctx.closePath();
                ctx.fill();
            }
        }

        // Tarjeta Principal Estilo GNOME Liquid Glass
        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: 22
            color: root.cardBgColor
            border.width: 1.3
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
            clip: true

            focus: root.visible
            Keys.onEscapePressed: root.close()

            // Brillo superior de refracción tipo cristal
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

            Column {
                id: actionsColumn
                anchors.fill: parent
                anchors.margins: 16
                spacing: 9

                // Cabecera estilo GNOME
                Item {
                    width: parent.width
                    height: 30

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Rectangle {
                            width: 24
                            height: 24
                            radius: 12
                            color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.18)
                            Text {
                                anchors.centerIn: parent
                                text: "⏻"
                                color: root.accentColor
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Energía"
                            color: ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.Bold
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Presiona para llenar"
                        color: ThemeService.textMuted
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                }

                // =============================================================
                // BOTONES DE ACCIÓN ESTILO GNOME CON LLENADO DE AGUA
                // =============================================================
                LiquidHoldButton {
                    id: btnSuspend
                    width: parent.width
                    height: 44
                    cornerRadius: 12
                    orientation: "horizontal"
                    waveColor: "#64d2ff"
                    iconText: "☾"
                    labelText: "Suspender"
                    subText: "Ahorro de energía en RAM"
                    holdDuration: 750
                    onTriggered: root.runAction("systemctl suspend")
                }

                LiquidHoldButton {
                    id: btnReboot
                    width: parent.width
                    height: 44
                    cornerRadius: 12
                    orientation: "horizontal"
                    waveColor: "#c978ff"
                    iconText: "↻"
                    labelText: "Reiniciar"
                    subText: "Reiniciar el sistema"
                    holdDuration: 850
                    onTriggered: root.runAction("systemctl reboot")
                }

                LiquidHoldButton {
                    id: btnPowerOff
                    width: parent.width
                    height: 44
                    cornerRadius: 12
                    orientation: "horizontal"
                    waveColor: "#e87898"
                    iconText: "⏻"
                    labelText: "Apagar..."
                    subText: "Apagar el equipo"
                    holdDuration: 900
                    onTriggered: root.runAction("systemctl poweroff")
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                }

                LiquidHoldButton {
                    id: btnLock
                    width: parent.width
                    height: 40
                    cornerRadius: 12
                    orientation: "horizontal"
                    waveColor: "#ffd60a"
                    iconText: "🔒"
                    labelText: "Bloquear pantalla"
                    holdDuration: 700
                    onTriggered: {
                        root.close();
                        root.lockRequested();
                    }
                }

                // Dispara la cortina elegante, bloquea la sesión y abre el selector de GDM
                LiquidHoldButton {
                    id: btnSwitchUser
                    width: parent.width
                    height: 40
                    cornerRadius: 12
                    orientation: "horizontal"
                    waveColor: "#5ac8fa"
                    iconText: "⇄"
                    labelText: "Cambiar de usuario"
                    holdDuration: 700
                    onTriggered: {
                        root.close();
                        root.switchUserRequested();
                    }
                }

                LiquidHoldButton {
                    id: btnLogout
                    width: parent.width
                    height: 40
                    cornerRadius: 12
                    orientation: "horizontal"
                    waveColor: "#a6e3a1"
                    iconText: "⎋"
                    labelText: "Cerrar sesión"
                    holdDuration: 750
                    onTriggered: root.runAction("hyprctl dispatch 'hl.dsp.exit()'")
                }
            }
        }
    }
}
