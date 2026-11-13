// ~/.config/quickshell/bar/modules/NotificationDropToast.qml
// =============================================================================
// MÓDULO: Gota de Agua desde el Inferior de la Pantalla -> Impacto en la Hora
// =============================================================================
// CÓMO FUNCIONA LA ANIMACIÓN:
//   1. FASE 1 (Nace abajo, `buildDropProgress`): En el borde inferior aparece
//      un charco/menisco de agua cian estirando una gota.
//   2. FASE 2 (Viaje al reloj, `dropProgress`): La gota sube con estela líquida
//      hasta chocar con el borde superior de la hora (`clockTopY`).
//   3. FASE 3 (Choque y tarjeta, `splashProgress` + `cardProgress`): Genera
//      ondas concéntricas + 6 salpicaduras que forman la tarjeta de notificación
//      debajo de la hora.
//   4. FASE 4 (`holdTimer`): Espera 3 s para leer y se oculta (`hideAnim`).
// =============================================================================
// QUÉ PUEDES CAMBIAR SOLO AQUÍ (sin tocar otros archivos):
//   * Duración de cada fase -> Edita `duration:` en `sequenceAnim` y `holdTimer.interval`.
//   * Color de la gota, ondas y salpicaduras -> Edita `#7ce0ff`, `#8be4ff` y
//     `rgba(0.39, 0.82, 1.0, ...)` dentro de `fxCanvas.onPaint`.
//   * Tamaño / bordes de la tarjeta -> Edita `width`, `height`, `radius`, `color`
//     en `toastCard`.
// SI NECESITAS UN NUEVO ATRIBUTO DEL MENSAJE (ej. prioridad, botones, sonido):
//   * Primero añádelo al objeto `entry` en `services/NotificationService.qml`,
//     y luego muéstralo aquí dentro de `toastCard`.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services"

PanelWindow {
    id: root

    visible: active
    color: "transparent"

    WlrLayershell.namespace: "qs-notif-toast"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusiveZone: -1

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        item: toastCard
    }

    signal openHistoryRequested()

    property bool active: false
    property var currentEntry: null

    // Progreso de las fases
    property real buildDropProgress: 0.0 // 0 -> 1: se forma el agua y la gota en el borde inferior
    property real dropProgress: 0.0      // 0 -> 1: viaja desde abajo hasta el borde de la hora
    property real splashProgress: 0.0    // 0 -> 1: ondas concéntricas + salpicaduras en la hora
    property real cardProgress: 0.0      // 0 -> 1: salpicadura convertida en tarjeta de notificación

    readonly property real clockTopY: ConfigService.barMargin
    readonly property real clockBottomY: ConfigService.barMargin + ConfigService.barThickness

    Connections {
        target: NotificationService
        function onNewNotificationArrived(entry) {
            root.playDropSequence(entry);
        }
    }

    function playDropSequence(entry) {
        holdTimer.stop();
        sequenceAnim.stop();
        hideAnim.stop();

        root.currentEntry = entry;
        root.buildDropProgress = 0.0;
        root.dropProgress = 0.0;
        root.splashProgress = 0.0;
        root.cardProgress = 0.0;
        root.active = true;

        sequenceAnim.restart();
    }

    SequentialAnimation {
        id: sequenceAnim

        // FASE 1: Se forma la acumulación de agua y la gota abajo en la pantalla
        NumberAnimation {
            target: root
            property: "buildDropProgress"
            from: 0.0
            to: 1.0
            duration: 300
            easing.type: Easing.OutCubic
        }

        // FASE 2: La gota se desprende desde abajo y sube hasta chocar con la hora
        NumberAnimation {
            target: root
            property: "dropProgress"
            from: 0.0
            to: 1.0
            duration: 460
            easing.type: Easing.InOutQuad
        }

        // Destello en el cristal de TimeDateModule al impactar
        ScriptAction {
            script: NotificationService.clockDropletLanded()
        }

        // FASE 3: Impacto -> ondas en el borde + salpicaduras que forman la tarjeta
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "splashProgress"
                from: 0.0
                to: 1.0
                duration: 520
                easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                PauseAnimation { duration: 140 }
                NumberAnimation {
                    target: root
                    property: "cardProgress"
                    from: 0.0
                    to: 1.0
                    duration: 380
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.15
                }
            }
        }

        // FASE 4: Espera para leer la notificación
        ScriptAction {
            script: holdTimer.restart()
        }
    }

    Timer {
        id: holdTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (!toastHover.hovered) {
                hideAnim.restart();
            }
        }
    }

    SequentialAnimation {
        id: hideAnim
        NumberAnimation {
            target: root
            property: "cardProgress"
            from: 1.0
            to: 0.0
            duration: 280
            easing.type: Easing.InCubic
        }
        ScriptAction {
            script: {
                root.active = false;
                root.buildDropProgress = 0.0;
                root.dropProgress = 0.0;
                root.splashProgress = 0.0;
                root.cardProgress = 0.0;
            }
        }
    }

    onBuildDropProgressChanged: fxCanvas.requestPaint()
    onDropProgressChanged: fxCanvas.requestPaint()
    onSplashProgressChanged: fxCanvas.requestPaint()

    // =========================================================================
    // CANVAS FULL-HEIGHT: GOTA DESDE EL BORDE INFERIOR HASTA LA HORA
    // =========================================================================
    Canvas {
        id: fxCanvas
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: 440
        visible: root.active && (root.buildDropProgress < 1.0 || root.dropProgress < 1.0 || root.splashProgress < 1.0)
        renderTarget: Canvas.Image

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var cx = width * 0.5;
            var bottomY = height;
            var impactY = root.clockTopY + 3;

            // 1. Charco / menisco de agua en el borde INFERIOR estirando una gota
            var poolFade = root.dropProgress > 0.0 ? Math.max(0.0, 1.0 - root.dropProgress * 2.5) : 1.0;
            if (root.buildDropProgress > 0.0 && poolFade > 0.01) {
                var bp = root.buildDropProgress;
                var domeW = 76 * (0.4 + 0.6 * bp);
                var domeH = (12 + 16 * bp) * poolFade;

                ctx.beginPath();
                ctx.moveTo(cx - domeW, bottomY);
                ctx.quadraticCurveTo(cx - domeW * 0.45, bottomY - domeH * 0.35, cx, bottomY - domeH);
                ctx.quadraticCurveTo(cx + domeW * 0.45, bottomY - domeH * 0.35, cx + domeW, bottomY);
                ctx.closePath();

                var poolGrad = ctx.createLinearGradient(cx, bottomY - domeH, cx, bottomY);
                poolGrad.addColorStop(0.0, Qt.rgba(0.39, 0.82, 1.0, 0.85 * poolFade));
                poolGrad.addColorStop(1.0, Qt.rgba(0.18, 0.77, 0.84, 0.35 * poolFade));
                ctx.fillStyle = poolGrad;
                ctx.fill();

                // Gota formándose en la punta antes de despegar
                if (root.dropProgress === 0.0) {
                    var tipY = bottomY - domeH - 6 * bp;
                    ctx.beginPath();
                    ctx.arc(cx, tipY, 3.0 + 3.2 * bp, 0, Math.PI * 2);
                    ctx.fillStyle = "#8be4ff";
                    ctx.fill();
                }
            }

            // 2. Gota viajando desde el borde inferior hasta el borde superior de la hora
            if (root.dropProgress > 0.0 && root.dropProgress < 1.0) {
                var startY = bottomY - 28;
                var dy = startY + (impactY - startY) * root.dropProgress;

                // Estela líquida detrás de la gota (hacia abajo)
                var gradTrail = ctx.createLinearGradient(cx, dy, cx, dy + 42);
                gradTrail.addColorStop(0.0, "rgba(139, 228, 255, 0.85)");
                gradTrail.addColorStop(1.0, "rgba(46, 196, 214, 0.0)");
                ctx.beginPath();
                ctx.moveTo(cx, dy);
                ctx.lineTo(cx, dy + 42);
                ctx.strokeStyle = gradTrail;
                ctx.lineWidth = 3.2;
                ctx.stroke();

                // Gota aerodinámica subiendo hacia la hora
                ctx.beginPath();
                ctx.moveTo(cx, dy - 8);
                ctx.quadraticCurveTo(cx + 7, dy + 2, cx, dy + 10);
                ctx.quadraticCurveTo(cx - 7, dy + 2, cx, dy - 8);
                ctx.closePath();
                ctx.fillStyle = "#7ce0ff";
                ctx.fill();
            }

            // 3. Ondas concéntricas + salpicaduras al chocar contra el borde de la hora
            if (root.splashProgress > 0.0 && root.splashProgress < 1.0) {
                var sp = root.splashProgress;
                var alpha = (1.0 - sp);

                for (var r = 0; r < 2; r++) {
                    var rp = Math.max(0.0, sp - r * 0.16);
                    if (rp <= 0.0) continue;
                    var rx = 14 + rp * 96;
                    var ry = 4 + rp * 18;
                    ctx.beginPath();
                    ctx.ellipse(cx - rx, impactY - ry * 0.5, rx * 2, ry);
                    ctx.strokeStyle = Qt.rgba(0.39, 0.82, 1.0, (1.0 - rp) * 0.88);
                    ctx.lineWidth = 2.2 - rp * 1.4;
                    ctx.stroke();
                }

                var drops = [
                    { vx: -58, vy: -14, g: 85, size: 3.8 },
                    { vx: -34, vy: -22, g: 98, size: 4.4 },
                    { vx: -16, vy: -18, g: 105, size: 3.2 },
                    { vx:  16, vy: -18, g: 105, size: 3.2 },
                    { vx:  34, vy: -22, g: 98, size: 4.4 },
                    { vx:  58, vy: -14, g: 85, size: 3.8 }
                ];

                for (var i = 0; i < drops.length; i++) {
                    var d = drops[i];
                    var px = cx + d.vx * sp;
                    var py = impactY + d.vy * sp + 0.5 * d.g * sp * sp;
                    ctx.beginPath();
                    ctx.arc(px, py, Math.max(1.2, d.size * (1.0 - sp * 0.45)), 0, Math.PI * 2);
                    ctx.fillStyle = Qt.rgba(0.60, 0.90, 1.0, alpha * 0.95);
                    ctx.fill();
                }
            }
        }
    }

    // =========================================================================
    // TARJETA DE NOTIFICACIÓN (Nace de la salpicadura justo debajo de la hora)
    // =========================================================================
    Rectangle {
        id: toastCard
        width: 356
        height: 78
        anchors.top: parent.top
        anchors.topMargin: root.clockBottomY + 8
        anchors.horizontalCenter: parent.horizontalCenter

        transformOrigin: Item.Top
        scale: 0.18 + 0.82 * root.cardProgress
        opacity: Math.min(1.0, root.cardProgress * 1.4)
        visible: root.active && root.cardProgress > 0.01

        radius: 20
        color: "#eb11141d"
        border.width: 1.4
        border.color: Qt.rgba(0.39, 0.82, 1.0, 0.45)
        clip: true

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 28
            anchors.rightMargin: 28
            height: 1.5
            opacity: 0.7
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: "#64d2ff" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        HoverHandler {
            id: toastHover
            onHoveredChanged: {
                if (hovered) {
                    holdTimer.stop();
                } else if (root.active && root.cardProgress >= 0.95) {
                    holdTimer.restart();
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                holdTimer.stop();
                sequenceAnim.stop();
                hideAnim.stop();
                root.active = false;
                root.openHistoryRequested();
            }
        }

        Row {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            Rectangle {
                width: 46
                height: 46
                radius: 13
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(0.18, 0.77, 0.84, 0.18)
                border.width: 1
                border.color: Qt.rgba(0.39, 0.82, 1.0, 0.45)

                Image {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    fillMode: Image.PreserveAspectFit
                    source: (root.currentEntry && root.currentEntry.appIcon)
                        ? Quickshell.iconPath(root.currentEntry.appIcon, true)
                        : ""
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: !root.currentEntry || !root.currentEntry.appIcon
                    text: "💧"
                    font.pixelSize: 20
                }
            }

            Column {
                width: parent.width - 70
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Row {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: root.currentEntry ? root.currentEntry.appName : ""
                        color: ThemeService.accentCyan
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "•  " + (root.currentEntry ? root.currentEntry.timeText : "")
                        color: ThemeService.textMuted
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 10
                    }
                }

                Text {
                    width: parent.width
                    text: root.currentEntry ? root.currentEntry.summary : ""
                    color: ThemeService.textPrimary
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    visible: root.currentEntry && root.currentEntry.body !== ""
                    text: root.currentEntry ? root.currentEntry.body : ""
                    color: ThemeService.textSecondary
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
        }
    }
}
