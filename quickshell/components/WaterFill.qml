// ~/.config/quickshell/components/WaterFill.qml
// =============================================================================
// COMPONENTE REUTILIZABLE (HOOK VISUAL): WaterFill
// Propósito: Renderiza un llenado de líquido con olas sinusoidales suaves.
// Soporta 2 modos de dirección (`orientation`):
//   1. "vertical"   -> El agua sube de abajo hacia arriba (ej: Tanque de 76% de Audio, CPU/RAM).
//   2. "horizontal" -> El agua avanza de izquierda a derecha con cresta ondulada
//                      (ej: Botón "Scan" rosa o botones de mantener presionado para Apagar/Reiniciar).
// =============================================================================
// CÓMO CAMBIAR COLORES Y PARÁMETROS:
// - `fillLevel`: Nivel de 0.0 (vacío) a 1.0 (100% lleno).
// - `waveColor`: Color principal del líquido (ej: "#d484ff" rosa/lila, "#2ec4d6" cian, "#ff453a" rojo).
// - `orientation`: "vertical" o "horizontal".
// - `waveAmplitude`: Altura de las olas en píxeles (por defecto 5.0).
// - OPTIMIZACIÓN: El Timer a 60 FPS solo se activa cuando `animating` es true o cuando
//   el nivel se está moviendo. En reposo consume 0% de CPU/GPU.
// =============================================================================

import QtQuick
import "../services"

Item {
    id: root

    // Nivel de llenado (0.0 a 1.0)
    property real fillLevel: 0.0

    // Dirección del llenado: "vertical" (abajo->arriba) o "horizontal" (izquierda->derecha)
    property string orientation: "vertical"

    // Color del agua
    property color waveColor: ThemeService.accentCyan

    // Opacidad del agua (0.0 a 1.0)
    property real liquidOpacity: 0.88

    // Radio de las esquinas para recortar el agua a la forma del botón/contenedor
    property real cornerRadius: 14

    // Amplitud (tamaño) de la ola en píxeles
    property real waveAmplitude: 5.0

    // Si es true, las olas se mueven continuamente (ej. en el tanque de audio o mientras se presiona)
    property bool animating: false

    // Fase interna de la onda sinusoidal
    property real wavePhase: 0.0

    // Duración de la animación cuando se usa animateTo()
    property int animDuration: 900

    signal fillCompleted()

    NumberAnimation {
        id: levelAnim
        target: root
        property: "fillLevel"
        duration: root.animDuration
        easing.type: Easing.InOutSine
        onFinished: {
            if (root.fillLevel >= 0.99) {
                root.animating = false;
                root.fillCompleted();
            } else if (root.fillLevel <= 0.005) {
                root.animating = false;
            }
        }
    }

    // Función para animar el agua hacia un valor (ej: animateTo(1.0, 1200))
    function animateTo(targetValue, customDuration) {
        levelAnim.stop();
        if (customDuration !== undefined) {
            levelAnim.duration = customDuration;
        } else {
            levelAnim.duration = root.animDuration;
        }
        levelAnim.from = root.fillLevel;
        levelAnim.to = targetValue;
        root.animating = true;
        levelAnim.start();
    }

    function stopAndReset() {
        levelAnim.stop();
        levelAnim.duration = 220;
        levelAnim.from = root.fillLevel;
        levelAnim.to = 0.0;
        levelAnim.start();
    }

    clip: true

    Canvas {
        id: waveCanvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();

            var w = width;
            var h = height;

            if (w <= 0 || h <= 0 || root.fillLevel <= 0.002) {
                return;
            }

            ctx.save();

            // Recorte con bordes redondeados del contenedor (compatible con Qt6 QML Context2D)
            var r = Math.min(root.cornerRadius, w * 0.5, h * 0.5);
            ctx.beginPath();
            ctx.moveTo(r, 0);
            ctx.lineTo(w - r, 0);
            ctx.quadraticCurveTo(w, 0, w, r);
            ctx.lineTo(w, h - r);
            ctx.quadraticCurveTo(w, h, w - r, h);
            ctx.lineTo(r, h);
            ctx.quadraticCurveTo(0, h, 0, h - r);
            ctx.lineTo(0, r);
            ctx.quadraticCurveTo(0, 0, r, 0);
            ctx.closePath();
            ctx.clip();

            // Si está al 100%, llena todo el rectángulo limpiamente
            if (root.fillLevel >= 0.995) {
                ctx.fillStyle = Qt.rgba(root.waveColor.r, root.waveColor.g, root.waveColor.b, root.liquidOpacity);
                ctx.fillRect(0, 0, w, h);
                ctx.restore();
                return;
            }

            var amp = root.waveAmplitude;
            // Suaviza la amplitud muy cerca de 0% o 100%
            var edgeDamp = Math.min(1.0, Math.min(root.fillLevel * 6.0, (1.0 - root.fillLevel) * 6.0));
            amp = amp * edgeDamp;

            if (root.orientation === "horizontal") {
                // =============================================================
                // MODO HORIZONTAL (Izquierda -> Derecha, como el botón "Scan")
                // =============================================================
                var fillX = w * root.fillLevel;

                // Capa trasera de la ola (más suave)
                ctx.beginPath();
                ctx.moveTo(0, 0);
                for (var y1 = 0; y1 <= h; y1 += 3) {
                    var wx1 = fillX + Math.cos((y1 / 11.0) - root.wavePhase * 1.1) * (amp * 1.15);
                    ctx.lineTo(wx1, y1);
                }
                ctx.lineTo(0, h);
                ctx.closePath();
                ctx.fillStyle = Qt.rgba(root.waveColor.r, root.waveColor.g, root.waveColor.b, root.liquidOpacity * 0.45);
                ctx.fill();

                // Capa principal del líquido
                ctx.beginPath();
                ctx.moveTo(0, 0);
                for (var y = 0; y <= h; y += 3) {
                    var wx = fillX + Math.sin((y / 9.5) + root.wavePhase) * amp;
                    ctx.lineTo(wx, y);
                }
                ctx.lineTo(0, h);
                ctx.closePath();

                var gradH = ctx.createLinearGradient(0, 0, fillX + amp, 0);
                gradH.addColorStop(0.0, Qt.rgba(root.waveColor.r * 0.85, root.waveColor.g * 0.85, root.waveColor.b * 0.85, root.liquidOpacity));
                gradH.addColorStop(1.0, Qt.rgba(root.waveColor.r, root.waveColor.g, root.waveColor.b, root.liquidOpacity));
                ctx.fillStyle = gradH;
                ctx.fill();

                // Borde brillante de espuma en la cresta de la ola
                ctx.beginPath();
                for (var y2 = 0; y2 <= h; y2 += 3) {
                    var wx2 = fillX + Math.sin((y2 / 9.5) + root.wavePhase) * amp;
                    if (y2 === 0) ctx.moveTo(wx2, y2);
                    else ctx.lineTo(wx2, y2);
                }
                ctx.strokeStyle = Qt.rgba(1.0, 1.0, 1.0, 0.65);
                ctx.lineWidth = 1.8;
                ctx.stroke();

            } else {
                // =============================================================
                // MODO VERTICAL (Abajo -> Arriba, como el tanque 76% de Audio)
                // =============================================================
                var waterHeight = h * root.fillLevel;
                var surfaceY = h - waterHeight;

                // Ola secundaria trasera para dar profundidad 3D
                ctx.beginPath();
                ctx.moveTo(0, h);
                for (var x1 = 0; x1 <= w; x1 += 4) {
                    var wy1 = surfaceY + Math.cos((x1 / 18.0) - root.wavePhase * 0.9) * (amp * 1.1);
                    ctx.lineTo(x1, wy1);
                }
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fillStyle = Qt.rgba(root.waveColor.r, root.waveColor.g, root.waveColor.b, root.liquidOpacity * 0.45);
                ctx.fill();

                // Ola principal frontal
                ctx.beginPath();
                ctx.moveTo(0, h);
                for (var x = 0; x <= w; x += 4) {
                    var wy = surfaceY + Math.sin((x / 16.0) + root.wavePhase) * amp;
                    ctx.lineTo(x, wy);
                }
                ctx.lineTo(w, h);
                ctx.closePath();

                var gradV = ctx.createLinearGradient(0, surfaceY, 0, h);
                gradV.addColorStop(0.0, Qt.rgba(root.waveColor.r, root.waveColor.g, root.waveColor.b, root.liquidOpacity));
                gradV.addColorStop(1.0, Qt.rgba(root.waveColor.r * 0.78, root.waveColor.g * 0.78, root.waveColor.b * 0.78, root.liquidOpacity));
                ctx.fillStyle = gradV;
                ctx.fill();

                // Línea brillante en la superficie del agua
                ctx.beginPath();
                for (var x2 = 0; x2 <= w; x2 += 4) {
                    var wy2 = surfaceY + Math.sin((x2 / 16.0) + root.wavePhase) * amp;
                    if (x2 === 0) ctx.moveTo(x2, wy2);
                    else ctx.lineTo(x2, wy2);
                }
                ctx.strokeStyle = Qt.rgba(1.0, 1.0, 1.0, 0.55);
                ctx.lineWidth = 1.6;
                ctx.stroke();
            }

            ctx.restore();
        }
    }

    // Timer de movimiento de olas (solo corre cuando está animando o cambiando de nivel)
    Timer {
        interval: 18 // ~55 FPS suaves
        running: root.visible && (root.animating || levelAnim.running) && root.fillLevel > 0.002 && root.fillLevel < 0.998
        repeat: true
        onTriggered: {
            root.wavePhase += 0.16;
            waveCanvas.requestPaint();
        }
    }

    onFillLevelChanged: waveCanvas.requestPaint()
    onWaveColorChanged: waveCanvas.requestPaint()
    onWidthChanged: waveCanvas.requestPaint()
    onHeightChanged: waveCanvas.requestPaint()
}
