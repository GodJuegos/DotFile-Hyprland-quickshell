// ~/.config/quickshell/bar/modules/WallpaperBackground.qml
// =============================================================================
// MÓDULO: Fondo de Pantalla Estático/Animado + Transición de Agua (WallpaperBackground.qml)
// =============================================================================
// Propósito: Renderiza el fondo de pantalla actual en `WlrLayer.Background`:
//   - MODO ÓPTIMO (Estáticos .jpg/.jpeg/.png/.webp): usa `Image` con `sourceSize`
//     limitado a la resolución del monitor y NO carga `MediaPlayer` en RAM.
//   - MODO ANIMADO (Videos .mp4/.mkv/.webm/.mov/.gif): carga `MediaPlayer` bajo
//     demanda mediante `Loader`.
//   - TRANSICIÓN DE AGUA: el `Canvas` de transición se crea bajo demanda solo
//     durante los 950ms del cambio de fondo y se libera al terminar para ahorrar RAM.
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Desaparece el fondo de pantalla (estático o animado) y la animación de agua.
// - `Bar.qml` fallará al iniciar Quickshell si aún instancia `WallpaperBackground`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `WallpaperBackground 1.0 WallpaperBackground.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Instancia `WallpaperBackground { id: wallpaperBg }`.
// 3. `~/.config/quickshell/services/WallpaperService.qml`: Provee `currentWallpaper`, `currentIsVideo` y `transitionRequested`.
// =============================================================================

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import "../../services"

Scope {
    id: root

    property string oldImageUrl: ""
    property bool transitioning: false
    property real revealProgress: 0.0

    readonly property var blotches: [
        { cx: 0.50, cy: 0.50, delay: 0.00, speed: 1.05, phase: 0.2, lobes: 7 },
        { cx: 0.22, cy: 0.28, delay: 0.06, speed: 0.95, phase: 1.4, lobes: 6 },
        { cx: 0.78, cy: 0.24, delay: 0.08, speed: 0.98, phase: 2.3, lobes: 8 },
        { cx: 0.18, cy: 0.75, delay: 0.10, speed: 0.92, phase: 3.1, lobes: 6 },
        { cx: 0.80, cy: 0.76, delay: 0.05, speed: 1.00, phase: 4.5, lobes: 7 },
        { cx: 0.45, cy: 0.18, delay: 0.12, speed: 0.90, phase: 5.2, lobes: 5 },
        { cx: 0.56, cy: 0.82, delay: 0.11, speed: 0.94, phase: 0.9, lobes: 6 }
    ]

    Connections {
        target: WallpaperService
        function onTransitionRequested(oldPath, newPath, oldWasVideo) {
            if (!oldPath || oldPath === "") return;
            var resolvedOld = oldWasVideo ? (WallpaperService.videoThumbs[oldPath] || "") : oldPath;
            root.oldImageUrl = resolvedOld !== "" ? ("file://" + resolvedOld) : "";
            root.revealProgress = 0.0;
            root.transitioning = true;
            revealAnim.restart();
        }
    }

    NumberAnimation {
        id: revealAnim
        target: root
        property: "revealProgress"
        from: 0.0
        to: 1.0
        duration: 950
        easing.type: Easing.OutCubic
        onFinished: {
            root.transitioning = false;
            root.oldImageUrl = "";
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bgWin
            required property var modelData
            screen: modelData

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "qs-wallpaper-bg"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "#0b0e17"

            // Modo ÓPTIMO: Imagen estática limitada a la resolución de pantalla
            Image {
                anchors.fill: parent
                visible: !WallpaperService.currentIsVideo
                source: (!WallpaperService.currentIsVideo && WallpaperService.currentWallpaper)
                    ? ("file://" + WallpaperService.currentWallpaper)
                    : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                cache: false
                sourceSize.width: bgWin.width > 0 ? bgWin.width : 1920
                sourceSize.height: bgWin.height > 0 ? bgWin.height : 1080
            }

            // Modo ANIMADO bajo demanda: solo existe en RAM si el fondo es video
            Loader {
                anchors.fill: parent
                active: WallpaperService.currentIsVideo && WallpaperService.currentWallpaper !== ""
                sourceComponent: Component {
                    Item {
                        anchors.fill: parent
                        MediaPlayer {
                            id: bgVideoPlayer
                            source: "file://" + WallpaperService.currentWallpaper
                            loops: MediaPlayer.Infinite
                            audioOutput: AudioOutput { muted: true }
                            videoOutput: bgVideoOut
                            Component.onCompleted: play()
                        }
                        VideoOutput {
                            id: bgVideoOut
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                        }
                    }
                }
            }

            // Canvas de transición bajo demanda: se destruye al terminar los 950ms para ahorrar RAM
            Loader {
                anchors.fill: parent
                active: root.transitioning
                sourceComponent: Component {
                    Canvas {
                        id: transitionCanvas
                        anchors.fill: parent

                        Component.onCompleted: {
                            if (root.oldImageUrl !== "") {
                                loadImage(root.oldImageUrl);
                            }
                            requestPaint();
                        }

                        Connections {
                            target: root
                            function onRevealProgressChanged() {
                                transitionCanvas.requestPaint();
                            }
                        }

                        onImageLoaded: requestPaint()

                        function traceOrganicBlotch(ctx, cx, cy, baseR, phase, lobes) {
                            var steps = 36;
                            for (var s = 0; s <= steps; s++) {
                                var ang = (s / steps) * Math.PI * 2;
                                var wave = 1.0
                                    + 0.18 * Math.sin(ang * lobes + phase)
                                    + 0.10 * Math.cos(ang * (lobes - 2) - phase * 1.3)
                                    + 0.06 * Math.sin(ang * (lobes + 3) + phase * 0.7);
                                var r = baseR * wave;
                                var px = cx + Math.cos(ang) * r;
                                var py = cy + Math.sin(ang) * r;
                                if (s === 0) ctx.moveTo(px, py);
                                else ctx.lineTo(px, py);
                            }
                            ctx.closePath();
                        }

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            if (!root.transitioning) return;

                            ctx.save();
                            ctx.globalCompositeOperation = "source-over";
                            if (root.oldImageUrl !== "" && isImageLoaded(root.oldImageUrl)) {
                                ctx.drawImage(root.oldImageUrl, 0, 0, width, height);
                            } else {
                                ctx.fillStyle = "#101420";
                                ctx.fillRect(0, 0, width, height);
                            }

                            var maxDiag = Math.sqrt(width * width + height * height) * 0.85;
                            var p = root.revealProgress;

                            ctx.globalCompositeOperation = "destination-out";
                            ctx.fillStyle = "#000000";
                            for (var i = 0; i < root.blotches.length; i++) {
                                var b = root.blotches[i];
                                var localP = Math.max(0.0, Math.min(1.0, (p - b.delay) / (1.0 - b.delay)));
                                if (localP <= 0.001) continue;
                                var eased = 1.0 - Math.pow(1.0 - localP, 2.4);
                                var r = eased * maxDiag * b.speed;
                                ctx.beginPath();
                                traceOrganicBlotch(ctx, b.cx * width, b.cy * height, r, b.phase + p * 1.8, b.lobes);
                                ctx.fill();
                            }

                            if (p > 0.02 && p < 0.92) {
                                ctx.globalCompositeOperation = "source-over";
                                ctx.strokeStyle = "rgba(255, 255, 255, " + (0.28 * (1.0 - p)) + ")";
                                ctx.lineWidth = 2.5;
                                for (var j = 0; j < root.blotches.length; j++) {
                                    var b2 = root.blotches[j];
                                    var lp2 = Math.max(0.0, Math.min(1.0, (p - b2.delay) / (1.0 - b2.delay)));
                                    if (lp2 <= 0.001) continue;
                                    var e2 = 1.0 - Math.pow(1.0 - lp2, 2.4);
                                    var r2 = e2 * maxDiag * b2.speed;
                                    ctx.beginPath();
                                    traceOrganicBlotch(ctx, b2.cx * width, b2.cy * height, r2, b2.phase + p * 1.8, b2.lobes);
                                    ctx.stroke();
                                }
                            }

                            ctx.restore();
                        }
                    }
                }
            }
        }
    }
}
