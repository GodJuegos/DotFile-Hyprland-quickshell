// ~/.config/quickshell/bar/modules/SystemMonitorMenu.qml
// =============================================================================
// MÓDULO: Monitor del Sistema Estilo Agua (SystemMonitorMenu.qml)
// =============================================================================
// Propósito: Muestra 5 tarjetas Liquid Glass con tanques de agua animados
// (CPU %, RAM GB, Temperatura °C, Disco GB/% y Red ↓/↑) al hacer clic en
// el botón del monitor en la barra superior.
//
// OPTIMIZACIÓN DE RAM/CPU:
// - El `Timer` de lectura (`/proc/stat`, `/proc/meminfo`, `/proc/net/dev`,
//   `thermal_zone`, `df`) y la animación de olas SOLO corren mientras el menú
//   está abierto (`visible == true`). Cerrado consume 0% CPU.
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Deja de abrirse el panel visual de CPU/RAM/Temp/Disco/Red estilo agua.
// - `Bar.qml` fallará al iniciar Quickshell si aún instancia `SystemMonitorMenu`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `SystemMonitorMenu 1.0 SystemMonitorMenu.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Botón en la barra + instancia `SystemMonitorMenu`.
// 3. `~/.config/hypr/config/rules.lua`: Namespace `qs-sysmon` para blur.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

PanelWindow {
    id: root

    property bool isOpen: false
    visible: isOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-sysmon"
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    property real cpuPct: 0
    property real ramPct: 0
    property string ramText: "0.0G"
    property real tempC: 0
    property real diskPct: 0
    property string diskUsedText: "0G"
    property string diskTotalText: "0G"
    property string netDownText: "0 B/s"
    property string netUpText: "0 B/s"
    property real netLevel: 0.08
    property real wavePhase: 0.0

    property real prevIdle: 0
    property real prevTotal: 0
    property real prevRx: 0
    property real prevTx: 0

    function open() {
        root.isOpen = true;
        sampleNow();
    }
    function close() { root.isOpen = false; }
    function toggle() { if (root.isOpen) close(); else open(); }

    function fmtRate(bytesPerSec) {
        if (bytesPerSec < 1024) return Math.round(bytesPerSec) + " B/s";
        if (bytesPerSec < 1048576) return (bytesPerSec / 1024).toFixed(1) + " KB/s";
        return (bytesPerSec / 1048576).toFixed(1) + " MB/s";
    }

    function sampleNow() {
        if (!statsProc.running) statsProc.running = true;
    }

    Timer {
        interval: 1200
        repeat: true
        running: root.isOpen
        onTriggered: root.sampleNow()
    }

    Timer {
        interval: 45
        repeat: true
        running: root.isOpen
        onTriggered: {
            root.wavePhase += 0.14;
            if (root.wavePhase > Math.PI * 200) root.wavePhase = 0;
        }
    }

    Process {
        id: statsProc
        command: [
            "python3", "-c",
            "import os, glob, shutil, json\n" +
            "with open('/proc/stat') as f:\n" +
            "  p = [int(x) for x in f.readline().split()[1:8]]\n" +
            "idle, total = p[3] + p[4], sum(p)\n" +
            "mem = {}\n" +
            "with open('/proc/meminfo') as f:\n" +
            "  for l in f:\n" +
            "    k, v = l.split(':')\n" +
            "    mem[k] = int(v.strip().split()[0])\n" +
            "mt = mem.get('MemTotal', 1)\n" +
            "ma = mem.get('MemAvailable', 0)\n" +
            "mu = max(0, mt - ma)\n" +
            "temp = 0.0\n" +
            "for z in sorted(glob.glob('/sys/class/hwmon/hwmon*/temp*_input')) + sorted(glob.glob('/sys/class/thermal/thermal_zone*/temp')):\n" +
            "  try:\n" +
            "    v = int(open(z).read().strip())\n" +
            "    if v > 1000: v = v / 1000.0\n" +
            "    if 15 < v < 115: temp = v; break\n" +
            "  except: pass\n" +
            "du = shutil.disk_usage('/')\n" +
            "rx = tx = 0\n" +
            "with open('/proc/net/dev') as f:\n" +
            "  for l in f.readlines()[2:]:\n" +
            "    iface, data = l.split(':')\n" +
            "    if iface.strip() == 'lo': continue\n" +
            "    cols = data.split()\n" +
            "    rx += int(cols[0]); tx += int(cols[8])\n" +
            "print(json.dumps({\n" +
            "  'idle': idle, 'total': total,\n" +
            "  'ramUsedG': mu / 1048576.0, 'ramPct': (mu / mt) * 100.0,\n" +
            "  'temp': temp,\n" +
            "  'diskUsedG': du.used / (1024**3), 'diskTotalG': du.total / (1024**3), 'diskPct': (du.used / du.total) * 100.0,\n" +
            "  'rx': rx, 'tx': tx\n" +
            "}))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(this.text.trim());
                    if (root.prevTotal > 0 && d.total > root.prevTotal) {
                        var dt = d.total - root.prevTotal;
                        var di = d.idle - root.prevIdle;
                        root.cpuPct = Math.max(0, Math.min(100, ((dt - di) / dt) * 100.0));
                    }
                    root.prevTotal = d.total;
                    root.prevIdle = d.idle;

                    root.ramPct = Math.max(0, Math.min(100, d.ramPct));
                    root.ramText = d.ramUsedG.toFixed(1) + "G";
                    root.tempC = Math.round(d.temp);
                    root.diskPct = Math.max(0, Math.min(100, d.diskPct));
                    root.diskUsedText = d.diskUsedG.toFixed(1) + "G";
                    root.diskTotalText = d.diskTotalG.toFixed(1) + "G";

                    if (root.prevRx > 0) {
                        var drx = Math.max(0, (d.rx - root.prevRx) / 1.2);
                        var dtx = Math.max(0, (d.tx - root.prevTx) / 1.2);
                        root.netDownText = root.fmtRate(drx);
                        root.netUpText = root.fmtRate(dtx);
                        root.netLevel = Math.max(0.08, Math.min(0.85, (drx + dtx) / 2097152.0 + 0.08));
                    }
                    root.prevRx = d.rx;
                    root.prevTx = d.tx;
                } catch (e) {}
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    // Panel flotante arriba a la derecha
    Rectangle {
        id: cardContainer
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: ConfigService.barPosition === "top" ? (ConfigService.barThickness + ConfigService.barMargin * 2 + 8) : 20
        anchors.rightMargin: 16
        width: 392
        height: 368
        radius: 22
        color: "#eb121624"
        border.width: 1
        border.color: "#44ffffff"

        MouseArea { anchors.fill: parent } // Evita cerrar al tocar dentro

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Fila superior: CPU, RAM, Temp
            Row {
                width: parent.width
                height: 166
                spacing: 10

                WaterStatCard {
                    width: (parent.width - 20) / 3
                    height: parent.height
                    title: "CPU"
                    iconText: "⚙"
                    fillRatio: root.cpuPct / 100.0
                    bottomRightText: Math.round(root.cpuPct) + "%"
                    phase: root.wavePhase
                    waterColor: ThemeService.accentCyan
                }

                WaterStatCard {
                    width: (parent.width - 20) / 3
                    height: parent.height
                    title: "RAM"
                    iconText: "▥"
                    fillRatio: root.ramPct / 100.0
                    bottomRightText: root.ramText
                    phase: root.wavePhase + 1.4
                    waterColor: ThemeService.accentCyan
                }

                WaterStatCard {
                    width: (parent.width - 20) / 3
                    height: parent.height
                    title: "Temp"
                    iconText: "🌡"
                    fillRatio: Math.max(0.08, Math.min(1.0, root.tempC / 95.0))
                    bottomRightText: root.tempC + "°"
                    phase: root.wavePhase + 2.7
                    waterColor: root.tempC >= 78 ? ThemeService.accentRed : ThemeService.accentCyan
                }
            }

            // Fila inferior: Disco + Red
            Row {
                width: parent.width
                height: 166
                spacing: 10

                WaterStatCard {
                    width: (parent.width - 10) / 2
                    height: parent.height
                    title: root.diskTotalText
                    iconText: "◫"
                    fillRatio: root.diskPct / 100.0
                    bottomLeftText: root.diskUsedText
                    bottomRightText: Math.round(root.diskPct) + "%"
                    phase: root.wavePhase + 0.8
                    waterColor: ThemeService.accentCyan
                }

                WaterStatCard {
                    id: netCard
                    width: (parent.width - 10) / 2
                    height: parent.height
                    title: "Net"
                    iconText: "📶"
                    fillRatio: root.netLevel
                    phase: root.wavePhase + 2.1
                    waterColor: ThemeService.accentCyan

                    Column {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 4
                        spacing: 6
                        z: 5

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 112
                            height: 26
                            radius: 13
                            color: "#33ffffff"
                            Text {
                                anchors.centerIn: parent
                                text: "↓  " + root.netDownText
                                color: "#ffffff"
                                font.family: ThemeService.monoFont
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 112
                            height: 26
                            radius: 13
                            color: "#33ffffff"
                            Text {
                                anchors.centerIn: parent
                                text: "↑  " + root.netUpText
                                color: "#ffffff"
                                font.family: ThemeService.monoFont
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }
    }

    component WaterStatCard: Rectangle {
        id: card
        property string title: ""
        property string iconText: ""
        property string bottomLeftText: ""
        property string bottomRightText: ""
        property real fillRatio: 0.3
        property real phase: 0.0
        property color waterColor: ThemeService.accentCyan

        property real animRatio: fillRatio
        Behavior on animRatio { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

        radius: 18
        color: "#881b2030"
        border.width: 1
        border.color: "#33ffffff"
        clip: true

        onPhaseChanged: if (root.isOpen) tankCanvas.requestPaint()
        onAnimRatioChanged: if (root.isOpen) tankCanvas.requestPaint()

        // Tanque de agua ondulante
        Canvas {
            id: tankCanvas
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var ratio = Math.max(0.03, Math.min(0.95, card.animRatio));
                var waterTop = height * (1.0 - ratio);

                ctx.save();
                ctx.beginPath();
                ctx.moveTo(0, height);
                for (var x = 0; x <= width; x += 6) {
                    var y = waterTop + Math.sin(x * 0.05 + card.phase) * 3.2;
                    ctx.lineTo(x, y);
                }
                ctx.lineTo(width, height);
                ctx.closePath();

                var grad = ctx.createLinearGradient(0, waterTop, 0, height);
                grad.addColorStop(0.0, Qt.rgba(card.waterColor.r, card.waterColor.g, card.waterColor.b, 0.72));
                grad.addColorStop(1.0, Qt.rgba(card.waterColor.r * 0.7, card.waterColor.g * 0.7, card.waterColor.b * 0.85, 0.92));
                ctx.fillStyle = grad;
                ctx.fill();

                // Cresta luminosa del agua
                ctx.beginPath();
                for (var x2 = 0; x2 <= width; x2 += 6) {
                    var y2 = waterTop + Math.sin(x2 * 0.05 + card.phase) * 3.2;
                    if (x2 === 0) ctx.moveTo(x2, y2);
                    else ctx.lineTo(x2, y2);
                }
                ctx.strokeStyle = "rgba(255,255,255,0.55)";
                ctx.lineWidth = 1.6;
                ctx.stroke();
                ctx.restore();
            }
        }

        // Cabecera: icono izquierda + título derecha
        Text {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 12
            text: card.iconText
            color: ThemeService.textSecondary
            font.pixelSize: 13
            z: 4
        }

        Text {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 12
            text: card.title
            color: ThemeService.textPrimary
            font.family: ThemeService.fontFamily
            font.pixelSize: 12
            font.bold: true
            z: 4
        }

        // Valores inferiores
        Text {
            visible: card.bottomLeftText !== ""
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 12
            text: card.bottomLeftText
            color: "#ffffff"
            font.family: ThemeService.monoFont
            font.pixelSize: 12
            font.bold: true
            z: 4
        }

        Text {
            visible: card.bottomRightText !== ""
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 12
            text: card.bottomRightText
            color: "#ffffff"
            font.family: ThemeService.monoFont
            font.pixelSize: 19
            font.bold: true
            z: 4
        }
    }
}
