// ~/.config/quickshell/bar/modules/MusicEdgeWavesOverlay.qml
// =============================================================================
// MÓDULO: Bordes de Pantalla con Ondas de Agua al Tocar Música (MusicEdgeWavesOverlay.qml)
// =============================================================================
// Propósito: Cuando hay música sonando (`MprisPlaybackState.Playing`), dibuja
// un marco líquido brillante alrededor de los 4 bordes de la pantalla con
// ondas de agua que fluyen suavemente (inspirado en `efecto_agua.mp4`).
//
// OPTIMIZACIÓN PARA 4 GB RAM:
// - Usa `Loader { active: root.isPlaying }` para que el `PanelWindow` y el
//   `Canvas` SOLO existan en memoria mientras la música esté reproduciéndose.
//   Al pausar o cerrar la música, se destruye por completo (0 MB RAM, 0% CPU).
// - Usa `mask: Region {}` para ser 100% transparente a clics.
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Desaparecen las ondas de agua en los bordes de la pantalla cuando suena música.
// - `Bar.qml` fallará al iniciar Quickshell si aún instancia `MusicEdgeWavesOverlay`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `MusicEdgeWavesOverlay 1.0 MusicEdgeWavesOverlay.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Instancia `MusicEdgeWavesOverlay { id: musicEdgeWaves }`.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import "../../services"

Scope {
    id: root

    readonly property bool isPlaying: {
        var list = Mpris.players.values;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].playbackState === MprisPlaybackState.Playing) {
                return true;
            }
        }
        return false;
    }

    property real wavePhase: 0.0

    Timer {
        interval: 40
        repeat: true
        running: root.isPlaying
        onTriggered: {
            root.wavePhase += 0.14;
            if (root.wavePhase > Math.PI * 200) root.wavePhase = 0;
        }
    }

    Loader {
        active: root.isPlaying
        sourceComponent: Component {
            Variants {
                model: Quickshell.screens

                PanelWindow {
                    id: edgeWin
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
                    WlrLayershell.namespace: "qs-music-waves"
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    color: "transparent"
                    mask: Region {}

                    Connections {
                        target: root
                        function onWavePhaseChanged() { edgeCanvas.requestPaint(); }
                    }

                    Canvas {
                        id: edgeCanvas
                        anchors.fill: parent
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            var ac = ThemeService.accentCyan;
                            var ph = root.wavePhase;
                            var r = Math.round(ac.r * 255);
                            var g = Math.round(ac.g * 255);
                            var b = Math.round(ac.b * 255);

                            ctx.save();
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";

                            // Halo sutil líquido en los 4 bordes
                            ctx.strokeStyle = "rgba(" + r + "," + g + "," + b + ",0.22)";
                            ctx.lineWidth = 6.0;
                            ctx.strokeRect(3, 3, width - 6, height - 6);

                            // Ondas fluidas en el borde superior e inferior
                            ctx.strokeStyle = "rgba(" + r + "," + g + "," + b + ",0.68)";
                            ctx.lineWidth = 2.0;

                            // Borde superior
                            ctx.beginPath();
                            for (var x = 0; x <= width; x += 14) {
                                var yTop = 2.5 + Math.sin(x * 0.015 + ph) * 2.2 + Math.cos(x * 0.032 - ph * 1.4) * 1.1;
                                if (x === 0) ctx.moveTo(x, yTop);
                                else ctx.lineTo(x, yTop);
                            }
                            ctx.stroke();

                            // Borde inferior
                            ctx.beginPath();
                            for (var x2 = 0; x2 <= width; x2 += 14) {
                                var yBot = height - 2.5 - Math.sin(x2 * 0.015 - ph) * 2.2 - Math.cos(x2 * 0.032 + ph * 1.4) * 1.1;
                                if (x2 === 0) ctx.moveTo(x2, yBot);
                                else ctx.lineTo(x2, yBot);
                            }
                            ctx.stroke();

                            // Borde izquierdo
                            ctx.beginPath();
                            for (var y = 0; y <= height; y += 14) {
                                var xLeft = 2.5 + Math.sin(y * 0.018 + ph * 1.1) * 2.2;
                                if (y === 0) ctx.moveTo(xLeft, y);
                                else ctx.lineTo(xLeft, y);
                            }
                            ctx.stroke();

                            // Borde derecho
                            ctx.beginPath();
                            for (var y2 = 0; y2 <= height; y2 += 14) {
                                var xRight = width - 2.5 - Math.sin(y2 * 0.018 - ph * 1.1) * 2.2;
                                if (y2 === 0) ctx.moveTo(xRight, y2);
                                else ctx.lineTo(xRight, y2);
                            }
                            ctx.stroke();

                            ctx.restore();
                        }
                    }
                }
            }
        }
    }
}
