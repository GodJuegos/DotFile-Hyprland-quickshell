// ~/.config/quickshell/components/EnergyBeams.qml
// =============================================================================
// COMPONENTE: Rayos de Energía Líquida (EnergyBeams.qml)
// =============================================================================
// Reproduce matemáticamente el shader `assets/shaders/liquid_beams_clipped.frag`
// en un Canvas acelerado a 55 FPS (y 0% CPU cuando `visible` es false).
// Conecta un núcleo circular central (`centerX`, `centerY`, `coreRadius`) con
// múltiples nodos satélites (`targets: [{x, y, width, height, active}, ...]`)
// mediante 3 filamentos eléctricos sinusoidales animados ("rayos").
// =============================================================================
// CÓMO PERSONALIZAR COLORES Y VELOCIDAD:
// - `beamColor`: Color principal de los rayos (ej. "#d484ff" rosa/púrpura o ThemeService.accentColor).
// - `coreColor`: Color del núcleo central brillante.
// - `speed`: Velocidad de oscilación eléctrica (por defecto 0.085).
// =============================================================================

import QtQuick
import "../services"

Item {
    id: root

    // Coordenadas del centro del núcleo y radios
    property real centerX: width * 0.5
    property real centerY: height * 0.5
    property real coreRadius: 56
    property real haloRadius: 72

    // Lista de nodos destino: [{ x: real, y: real, w: real, h: real, color: string }]
    property var targets: []

    // Colores personalizables
    property color beamColor: "#d484ff"
    property color coreGlowColor: "#b866f2"
    property real phase: 0.0
    property bool active: visible

    Timer {
        id: beamTimer
        interval: 18 // ~55 FPS
        repeat: true
        running: root.active && root.visible && root.targets.length > 0
        onTriggered: {
            root.phase = (root.phase + 0.09) % (Math.PI * 200);
            beamCanvas.requestPaint();
        }
    }

    onTargetsChanged: beamCanvas.requestPaint()
    onVisibleChanged: if (visible) beamCanvas.requestPaint()

    Canvas {
        id: beamCanvas
        anchors.fill: parent
        renderTarget: Canvas.Image

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var cx = root.centerX;
            var cy = root.centerY;
            var rCore = root.coreRadius;
            var rHalo = root.haloRadius;

            // 1. Halo exterior translúcido alrededor del núcleo central
            ctx.beginPath();
            ctx.arc(cx, cy, rHalo, 0, Math.PI * 2);
            ctx.fillStyle = Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, 0.16);
            ctx.fill();

            // 2. Dibujar los 3 filamentos eléctricos ("rayos") hacia cada satélite
            var list = root.targets || [];
            for (var i = 0; i < list.length; i++) {
                var t = list[i];
                if (!t) continue;

                var tx = t.x;
                var ty = t.y;
                var dx = tx - cx;
                var dy = ty - cy;
                var dist = Math.sqrt(dx * dx + dy * dy);
                if (dist <= rCore + 4) continue;

                var ux = dx / dist;
                var uy = dy / dist;
                // Vector perpendicular normalizado
                var nx = -uy;
                var ny = ux;

                // Punto de inicio en el borde del núcleo circular
                var startDist = rCore - 2;
                // Punto final en el borde de la cápsula satélite
                var endDist = Math.max(startDist + 10, dist - (t.clipRadius !== undefined ? t.clipRadius : 28));
                var beamLen = endDist - startDist;

                var nodeColor = t.color ? Qt.color(t.color) : root.beamColor;

                // Dibujar 3 hebras sinusoidales entrelazadas (exactamente como liquid_beams_clipped.frag)
                for (var s = 0; s < 3; s++) {
                    ctx.beginPath();
                    var steps = 22;
                    for (var step = 0; step <= steps; step++) {
                        var progress = step / steps; // 0.0 -> 1.0
                        var d = startDist + progress * beamLen;

                        // Envolvente que se estrecha en los extremos (sin(progress * PI))
                        var env = Math.sin(progress * Math.PI);
                        // Chispa eléctrica de alta + media frecuencia
                        var wave1 = Math.sin(progress * 10.5 - root.phase * (1.2 + s * 0.35) + i * 1.7 + s * 2.1);
                        var wave2 = Math.cos(progress * 21.0 + root.phase * (1.9 - s * 0.25) - s * 1.4) * 0.45;
                        var amp = (3.8 + s * 1.4) * env;
                        var offset = (wave1 + wave2) * amp;

                        var px = cx + ux * d + nx * offset;
                        var py = cy + uy * d + ny * offset;

                        if (step === 0) ctx.moveTo(px, py);
                        else ctx.lineTo(px, py);
                    }

                    // Brillo exterior en la primera hebra
                    if (s === 0) {
                        ctx.strokeStyle = Qt.rgba(nodeColor.r, nodeColor.g, nodeColor.b, 0.35);
                        ctx.lineWidth = 4.2;
                        ctx.stroke();
                    }

                    // Filamento eléctrico brillante
                    ctx.strokeStyle = s === 1
                        ? Qt.rgba(1.0, 0.92, 1.0, 0.88)
                        : Qt.rgba(nodeColor.r, nodeColor.g, nodeColor.b, 0.72);
                    ctx.lineWidth = s === 1 ? 1.7 : 1.25;
                    ctx.stroke();
                }

                // Punto de chispa en la unión con el núcleo y con la cápsula
                var sx = cx + ux * startDist;
                var sy = cy + uy * startDist;
                var ex = cx + ux * endDist;
                var ey = cy + uy * endDist;

                ctx.beginPath();
                ctx.arc(sx, sy, 3.0, 0, Math.PI * 2);
                ctx.arc(ex, ey, 2.8, 0, Math.PI * 2);
                ctx.fillStyle = Qt.rgba(1.0, 0.95, 1.0, 0.85);
                ctx.fill();
            }
        }
    }
}
