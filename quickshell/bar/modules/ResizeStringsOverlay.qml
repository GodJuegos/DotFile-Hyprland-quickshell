// ~/.config/quickshell/bar/modules/ResizeStringsOverlay.qml
// =============================================================================
// MÓDULO: Hilos Tensores al Redimensionar Ventanas Flotantes (ResizeStringsOverlay.qml)
// =============================================================================
// Propósito: Cuando agarras una esquina o borde de una ventana en modo
// flotante para cambiar su tamaño, dibuja 4 "hilos" luminosos desde las 4
// esquinas de la pantalla hasta las 4 esquinas de la ventana (junto con nodos
// y escuadras en cada esquina) como si sostuvieran la ventana mientras la
// encoges o estiras. Al soltar el ratón, la animación se desvanece suavemente.
//
// DISEÑO DE BAJO CONSUMO:
// - Cuando estás en modo mosaico (tiling), el monitor de tamaño está
//   COMPLETAMENTE APAGADO (0% CPU, 0 procesos).
// - Solo se activa cuando enfocas una ventana flotante (notificado por eventos
//   desde `window_controls.lua`) y acelera a ~50fps únicamente mientras el
//   tamaño está cambiando en vivo.
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Desaparece el efecto visual de hilos/tensores en las esquinas al
//   redimensionar ventanas flotantes (el redimensionado sigue funcionando
//   normalmente en Hyprland).
// - `Bar.qml` fallará al iniciar Quickshell si aún instancia `ResizeStringsOverlay`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `ResizeStringsOverlay 1.0 ResizeStringsOverlay.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Instancia `ResizeStringsOverlay { id: resizeStringsOverlay }`
//    y el `IpcHandler { target: "resizestrings" }`.
// 3. `~/.config/hypr/config/window_controls.lua`: Llama por IPC a
//    `quickshell ipc call resizestrings setFloating true/false` al cambiar de ventana.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    id: root

    property bool floatingFocused: false
    property bool isResizing: false
    property real overlayAlpha: 0.0

    property int activeMonitorId: -1
    property var monitorOffsets: ({})

    property real winX: 0
    property real winY: 0
    property real winW: 0
    property real winH: 0

    property real lastW: -1
    property real lastH: -1

    Behavior on overlayAlpha {
        NumberAnimation {
            duration: root.isResizing ? 110 : 220
            easing.type: Easing.OutCubic
        }
    }

    function setFloating(enabled) {
        var flag = (enabled === true || enabled === "true" || enabled === "1");
        root.floatingFocused = flag;
        if (!flag) {
            root.isResizing = false;
            root.overlayAlpha = 0.0;
            root.lastW = -1;
            root.lastH = -1;
        } else {
            if (Object.keys(root.monitorOffsets).length === 0 && !monProc.running) {
                monProc.running = true;
            }
            if (!winProc.running) {
                winProc.running = true;
            }
        }
    }

    // Cache de offsets de monitores para soportar múltiples pantallas
    Process {
        id: monProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var mons = JSON.parse(this.text);
                    var map = {};
                    for (var i = 0; i < mons.length; i++) {
                        map[mons[i].id] = { x: mons[i].x, y: mons[i].y, name: mons[i].name };
                    }
                    root.monitorOffsets = map;
                } catch (e) {}
            }
        }
    }

    // Lee la geometría viva de la ventana flotante activa
    Process {
        id: winProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var w = JSON.parse(this.text);
                    if (!w || !w.floating || w.fullscreen > 0) {
                        if (root.isResizing) {
                            root.isResizing = false;
                            root.overlayAlpha = 0.0;
                        }
                        root.lastW = -1;
                        root.lastH = -1;
                        return;
                    }

                    var nw = w.size ? w.size[0] : 0;
                    var nh = w.size ? w.size[1] : 0;
                    var nx = w.at ? w.at[0] : 0;
                    var ny = w.at ? w.at[1] : 0;

                    if (root.lastW > 0 && root.lastH > 0 && (Math.abs(nw - root.lastW) >= 1 || Math.abs(nh - root.lastH) >= 1)) {
                        root.isResizing = true;
                        root.overlayAlpha = 1.0;
                        releaseTimer.restart();
                    }

                    root.lastW = nw;
                    root.lastH = nh;
                    root.winX = nx;
                    root.winY = ny;
                    root.winW = nw;
                    root.winH = nh;
                    root.activeMonitorId = (w.monitor !== undefined) ? w.monitor : 0;
                } catch (e) {}
            }
        }
    }

    // Timer activo solo cuando hay una ventana flotante enfocada
    Timer {
        id: watchTimer
        interval: root.isResizing ? 20 : 120
        repeat: true
        running: root.floatingFocused
        onTriggered: {
            if (!winProc.running) {
                winProc.running = true;
            }
        }
    }

    // Si el tamaño deja de cambiar durante 180ms (se soltó el ratón), oculta los hilos
    Timer {
        id: releaseTimer
        interval: 180
        repeat: false
        onTriggered: {
            root.isResizing = false;
            root.overlayAlpha = 0.0;
        }
    }

    Loader {
        active: root.floatingFocused || root.overlayAlpha > 0.01
        sourceComponent: Component {
            Variants {
                model: Quickshell.screens

                PanelWindow {
                    id: overlayWin
                    required property var modelData
                    screen: modelData

                    anchors {
                        top: true
                        bottom: true
                        left: true
                        right: true
                    }

                    exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.namespace: "qs-resize-strings"
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    color: "transparent"

                    // 100% transparente a clics: nunca bloquea el ratón ni el redimensionado
                    mask: Region {}

                    readonly property var monInfo: root.monitorOffsets[root.activeMonitorId]
                    readonly property bool onThisScreen: Boolean(root.monInfo && root.monInfo.name === (modelData.name || ""))

                    visible: root.overlayAlpha > 0.01 && onThisScreen

                    onVisibleChanged: if (visible) stringsCanvas.requestPaint()

                    Connections {
                        target: root
                        function onWinXChanged() { if (overlayWin.visible) stringsCanvas.requestPaint(); }
                        function onWinYChanged() { if (overlayWin.visible) stringsCanvas.requestPaint(); }
                        function onWinWChanged() { if (overlayWin.visible) stringsCanvas.requestPaint(); }
                        function onWinHChanged() { if (overlayWin.visible) stringsCanvas.requestPaint(); }
                        function onOverlayAlphaChanged() { if (overlayWin.visible) stringsCanvas.requestPaint(); }
                    }

                    Canvas {
                        id: stringsCanvas
                        anchors.fill: parent

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            var alpha = root.overlayAlpha;
                            if (alpha <= 0.01 || !overlayWin.monInfo) return;

                            var lx = root.winX - overlayWin.monInfo.x;
                            var ly = root.winY - overlayWin.monInfo.y;
                            var lw = root.winW;
                            var lh = root.winH;
                            if (lw <= 10 || lh <= 10) return;

                            var corners = [
                                { wx: lx,      wy: ly,      sx: 0,     sy: 0,      dx: 1,  dy: 1  },
                                { wx: lx + lw, wy: ly,      sx: width, sy: 0,      dx: -1, dy: 1  },
                                { wx: lx,      wy: ly + lh, sx: 0,     sy: height, dx: 1,  dy: -1 },
                                { wx: lx + lw, wy: ly + lh, sx: width, sy: height, dx: -1, dy: -1 }
                            ];

                            ctx.save();
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";

                            // 1. Hilos tensores desde cada esquina del monitor hasta cada esquina de la ventana
                            for (var i = 0; i < corners.length; i++) {
                                var c = corners[i];

                                ctx.beginPath();
                                ctx.moveTo(c.sx, c.sy);
                                ctx.lineTo(c.wx, c.wy);
                                ctx.strokeStyle = "rgba(46, 196, 214, " + (0.22 * alpha) + ")";
                                ctx.lineWidth = 4.5;
                                ctx.stroke();

                                var grad = ctx.createLinearGradient(c.sx, c.sy, c.wx, c.wy);
                                grad.addColorStop(0.0, "rgba(46, 196, 214, " + (0.20 * alpha) + ")");
                                grad.addColorStop(0.7, "rgba(110, 230, 245, " + (0.65 * alpha) + ")");
                                grad.addColorStop(1.0, "rgba(255, 255, 255, " + (0.95 * alpha) + ")");

                                ctx.beginPath();
                                ctx.moveTo(c.sx, c.sy);
                                ctx.lineTo(c.wx, c.wy);
                                ctx.strokeStyle = grad;
                                ctx.lineWidth = 1.6;
                                ctx.stroke();
                            }

                            // 2. Perímetro sutil alrededor de la ventana flotante
                            ctx.beginPath();
                            ctx.rect(lx, ly, lw, lh);
                            ctx.strokeStyle = "rgba(46, 196, 214, " + (0.42 * alpha) + ")";
                            ctx.lineWidth = 1.2;
                            ctx.stroke();

                            // 3. Escuadras y nodos luminosos sujetando las 4 esquinas
                            var bracketLen = 18;
                            for (var j = 0; j < corners.length; j++) {
                                var k = corners[j];

                                ctx.beginPath();
                                ctx.moveTo(k.wx + k.dx * bracketLen, k.wy);
                                ctx.lineTo(k.wx, k.wy);
                                ctx.lineTo(k.wx, k.wy + k.dy * bracketLen);
                                ctx.strokeStyle = "rgba(255, 255, 255, " + (0.92 * alpha) + ")";
                                ctx.lineWidth = 2.4;
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(k.wx, k.wy, 5.5, 0, Math.PI * 2);
                                ctx.fillStyle = "rgba(46, 196, 214, " + (0.45 * alpha) + ")";
                                ctx.fill();

                                ctx.beginPath();
                                ctx.arc(k.wx, k.wy, 3.0, 0, Math.PI * 2);
                                ctx.fillStyle = "rgba(255, 255, 255, " + (0.98 * alpha) + ")";
                                ctx.fill();
                            }

                            ctx.restore();
                        }
                    }
                }
            }
        }
    }
}
