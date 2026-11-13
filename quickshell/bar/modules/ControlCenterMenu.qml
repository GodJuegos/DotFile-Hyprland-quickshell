// ~/.config/quickshell/bar/modules/ControlCenterMenu.qml
// =============================================================================
// MÓDULO: Centro de Control Liquid Glass (ControlCenterMenu.qml)
// =============================================================================
// Basado en tu segunda imagen de referencia, adaptado al estilo Agua + Cristal:
//   1. Cabecera superior: Usuario + Logo Hyprland + 4 botones rápidos.
//   2. Tarjeta de Música (MPRIS / playerctl) con barra de progreso ondulada
//      animada ("efecto agua") y carátula.
//   3. Bloque izquierdo: Día de la semana, número gigante, mes/año y Calendario
//      mensual completo con el día actual resaltado.
//   4. Bloque derecho:
//      - 4 botones rápidos interactivos (Wi-Fi, Bluetooth, Perfil de Energía,
//        Captura Satty) con feedback líquido.
//      - 2 tanques verticales de agua (`WaterFill` en modo "vertical") para
//        controlar Brillo y Volumen arrastrando o con la rueda del ratón.
//   5. Barra inferior "Estado / Próximo": Resumen rápido de red y energía
//      (sin sección de notificaciones, tal como pediste).
// =============================================================================
// CÓMO AGREGAR UN NUEVO BOTÓN RÁPIDO:
// - Añade un bloque `Rectangle` (o `LiquidHoldButton`) dentro de `quickTogglesCol`.
// - Ajusta `height` de cada botón para que quepan todos en los 216 px de alto.
// =============================================================================
// CÓMO CAMBIAR COLORES:
// - `accentColor`: Color principal de los tanques y botones activos ("#2ec4d6"
//   cian líquido o "#7ea678" verde salvia como la foto).
// - `cardBgColor`: Fondo cristalino oscuro de la ventana ("#eb12141c").
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Deja de abrirse el Centro de Control Liquid Glass (calendario, música,
//   Wi-Fi, Bluetooth, perfil de energía, brillo y volumen) al hacer clic en
//   el logo de Hyprland.
// - `Bar.qml` fallará al iniciar Quickshell si aún referencia `ControlCenterMenu`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `ControlCenterMenu 1.0 ControlCenterMenu.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Instancia `ControlCenterMenu { id: controlCenterMenu }`
//    y el `IpcHandler { target: "controlcenter" }`.
// 3. `~/.config/quickshell/bar/modules/HyprlandLogoModule.qml`: Botón que lo abre.
// 4. `~/.config/hypr/config/rules.lua`: Regla `hl.layer_rule` para el namespace
//    `qs-control-center` (blur, ignore_alpha y animaciones).
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "../../services"
import "../../components"

PanelWindow {
    id: root

    visible: false
    color: "transparent"

    WlrLayershell.namespace: "qs-controlcenter"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: -1

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    signal openPowerMenuRequested()

    // Colores del tema Liquid Glass + Agua
    readonly property color accentColor: "#2ec4d6"
    readonly property color accentSecondary: "#64d2ff"
    readonly property color cardBgColor: "#eb11141d"
    readonly property color innerCardColor: "#991a1e2b"
    readonly property color innerBorderColor: "#26ffffff"

    property bool mouseHasEntered: false
    property real dropProgress: 0.0

    // Estado del sistema (se actualiza solo al abrir, 0% uso en reposo)
    property string currentUser: Quickshell.env("USER") || "hyprdev"
    property bool wifiEnabled: true
    property string wifiSsid: "Wi-Fi"
    property bool btEnabled: true
    property string powerProfile: "balanced"
    property int brightnessPercent: 75

    // Audio reactivo vía PipeWire
    property var defaultSink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: [root.defaultSink]
    }
    readonly property bool isMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    readonly property int volumePercent: (defaultSink && defaultSink.audio && !isNaN(defaultSink.audio.volume))
        ? Math.round(defaultSink.audio.volume * 100)
        : 50

    // Reproductor multimedia MPRIS
    property var activePlayer: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    property real wavePhase: 0.0

    // Calendario mensual calculado dinámicamente
    property var calendarCells: []
    property string monthYearLabel: ""
    property string weekdayFullLabel: ""
    property string dayNumberLabel: ""

    function buildCalendar() {
        var now = new Date();
        var year = now.getFullYear();
        var month = now.getMonth();
        var today = now.getDate();

        var monthsFull = [
            "ENERO", "FEBRERO", "MARZO", "ABRIL", "MAYO", "JUNIO",
            "JULIO", "AGOSTO", "SEPTIEMBRE", "OCTUBRE", "NOVIEMBRE", "DICIEMBRE"
        ];
        var daysFull = [
            "DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"
        ];

        root.weekdayFullLabel = daysFull[now.getDay()];
        root.dayNumberLabel = String(today);
        root.monthYearLabel = monthsFull[month] + " " + year;

        var firstDay = new Date(year, month, 1).getDay(); // 0=Dom..6=Sab
        var daysInMonth = new Date(year, month + 1, 0).getDate();

        var cells = [];
        for (var i = 0; i < firstDay; i++) {
            cells.push({ day: "", isToday: false });
        }
        for (var d = 1; d <= daysInMonth; d++) {
            cells.push({ day: String(d), isToday: d === today });
        }
        while (cells.length < 35) {
            cells.push({ day: "", isToday: false });
        }
        root.calendarCells = cells;
    }

    function formatTime(sec) {
        if (!sec || isNaN(sec) || sec < 0) return "0:00";
        var total = Math.floor(sec);
        var m = Math.floor(total / 60);
        var s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    function open() {
        closeTimer.stop();
        mouseHasEntered = false;
        buildCalendar();
        visible = true;
        dropProgress = 0.0;
        openAnim.restart();
        statusPoller.running = true;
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

    function setVolumeFraction(f) {
        var clamped = Math.max(0.0, Math.min(1.0, f));
        if (defaultSink && defaultSink.audio) {
            defaultSink.audio.volume = clamped;
        }
    }

    function setBrightnessFraction(f) {
        var pct = Math.max(5, Math.min(100, Math.round(f * 100)));
        root.brightnessPercent = pct;
        actionProc.command = [
            "bash", "-c",
            "if command -v brightnessctl >/dev/null 2>&1; then brightnessctl -q set " + pct + "%; " +
            "elif command -v ddcutil >/dev/null 2>&1; then ddcutil setvcp 10 " + pct + " >/dev/null 2>&1 & fi"
        ];
        actionProc.running = true;
    }

    function cyclePowerProfile() {
        var next = "balanced";
        if (root.powerProfile === "balanced") next = "performance";
        else if (root.powerProfile === "performance") next = "power-saver";
        root.powerProfile = next;
        actionProc.command = ["powerprofilesctl", "set", next];
        actionProc.running = true;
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

    Process {
        id: statusPoller
        command: [
            "bash", "-c",
            "echo \"WIFI:$(nmcli radio wifi 2>/dev/null || echo enabled)\"; " +
            "echo \"SSID:$(nmcli -t -f active,ssid dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}')\"; " +
            "echo \"BT:$(bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo on || echo off)\"; " +
            "echo \"PP:$(powerprofilesctl get 2>/dev/null || echo balanced)\""
        ]
        stdout: SplitParser {
            onRead: data => {
                var line = data.trim();
                if (line.indexOf("WIFI:") === 0) root.wifiEnabled = (line.substring(5).trim() === "enabled");
                else if (line.indexOf("SSID:") === 0) {
                    var s = line.substring(5).trim();
                    root.wifiSsid = s.length > 0 ? s : (root.wifiEnabled ? "Wi-Fi On" : "Wi-Fi Off");
                }
                else if (line.indexOf("BT:") === 0) root.btEnabled = (line.substring(3).trim() === "on");
                else if (line.indexOf("PP:") === 0) root.powerProfile = line.substring(3).trim();
            }
        }
    }

    // Animación de ola de música solo cuando el panel está visible y reproduciendo
    Timer {
        interval: 35
        repeat: true
        running: root.visible && root.activePlayer && root.activePlayer.isPlaying
        onTriggered: {
            root.wavePhase = (root.wavePhase + 0.18) % (Math.PI * 20);
            waveProgressCanvas.requestPaint();
        }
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
    // CONTENEDOR DESPLEGABLE DESDE EL BOTÓN HYPRLAND DE LA BARRA SUPERIOR
    // =========================================================================
    Item {
        id: dropContainer
        width: 446
        height: 492

        anchors.top: parent.top
        anchors.topMargin: ConfigService.barPosition === "top"
            ? (ConfigService.barThickness + ConfigService.barMargin + 2)
            : 14
        anchors.left: parent.left
        anchors.leftMargin: ConfigService.barMargin + 2

        transformOrigin: Item.TopLeft
        scale: 0.86 + 0.14 * root.dropProgress
        opacity: Math.min(1.0, root.dropProgress * 1.35)

        // Cuello líquido cóncavo superior ("efecto gota de agua")
        Canvas {
            anchors.bottom: panelCard.top
            anchors.left: panelCard.left
            anchors.leftMargin: 6
            width: 88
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

        // Tarjeta Principal Liquid Glass
        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: 24
            color: root.cardBgColor
            border.width: 1.4
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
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

            Column {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // =============================================================
                // 1. CABECERA SUPERIOR: Usuario + 4 Botones Rápidos (como la foto)
                // =============================================================
                Item {
                    width: parent.width
                    height: 36

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 10
                            color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22)
                            border.width: 1
                            border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.5)

                            Text {
                                anchors.centerIn: parent
                                text: root.currentUser.charAt(0).toUpperCase()
                                color: root.accentSecondary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 15
                                font.weight: Font.Black
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Text {
                                text: root.currentUser
                                color: ThemeService.textPrimary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }
                            Text {
                                text: "Hyprland Liquid Glass"
                                color: ThemeService.textMuted
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }

                    // 4 Iconos de acción rápida arriba a la derecha
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        // Botón 1: Captura rápida con Satty
                        Rectangle {
                            width: 32; height: 32; radius: 16
                            color: root.innerCardColor
                            border.width: 1; border.color: root.innerBorderColor
                            Text { anchors.centerIn: parent; text: "✂"; color: ThemeService.textSecondary; font.pixelSize: 13 }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.close();
                                    actionProc.command = ["bash", "-c", "grim -g \"$(slurp)\" - | satty -f -"];
                                    actionProc.running = true;
                                }
                            }
                        }

                        // Botón 2: Terminal Kitty
                        Rectangle {
                            width: 32; height: 32; radius: 16
                            color: root.innerCardColor
                            border.width: 1; border.color: root.innerBorderColor
                            Text { anchors.centerIn: parent; text: "⌘"; color: ThemeService.textSecondary; font.pixelSize: 14 }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.close();
                                    actionProc.command = ["kitty"];
                                    actionProc.running = true;
                                }
                            }
                        }

                        // Botón 3: Abrir Energía (PowerMenu)
                        Rectangle {
                            width: 32; height: 32; radius: 16
                            color: Qt.rgba(0.91, 0.47, 0.60, 0.16)
                            border.width: 1; border.color: Qt.rgba(0.91, 0.47, 0.60, 0.4)
                            Text { anchors.centerIn: parent; text: "⏻"; color: "#e87898"; font.pixelSize: 14; font.weight: Font.Bold }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.close();
                                    root.openPowerMenuRequested();
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 2. TARJETA DE MÚSICA CON ONDA LÍQUIDA (igual a la 2da imagen)
                // =============================================================
                Rectangle {
                    width: parent.width
                    height: 102
                    radius: 16
                    color: "#88221921"
                    border.width: 1
                    border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.25)

                    Row {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        // Carátula del álbum
                        Rectangle {
                            width: 76
                            height: 76
                            radius: 12
                            color: "#2a202c"
                            clip: true
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                source: (root.activePlayer && root.activePlayer.trackArtUrl) ? root.activePlayer.trackArtUrl : ""
                                asynchronous: true
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !root.activePlayer || !root.activePlayer.trackArtUrl
                                text: "♫"
                                color: root.accentColor
                                font.pixelSize: 28
                                font.weight: Font.Bold
                            }
                        }

                        // Información + Barra ondulada de agua
                        Column {
                            width: parent.width - 138
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Text {
                                width: parent.width
                                text: (root.activePlayer && root.activePlayer.trackTitle)
                                    ? root.activePlayer.trackTitle
                                    : "Sin reproducción activa"
                                color: ThemeService.textPrimary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: (root.activePlayer && root.activePlayer.trackArtist)
                                    ? root.activePlayer.trackArtist
                                    : "Abre música o usa playerctl"
                                color: ThemeService.textSecondary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            Text {
                                text: root.activePlayer
                                    ? (root.formatTime(root.activePlayer.position) + " / " + root.formatTime(root.activePlayer.length))
                                    : "0:00 / 0:00"
                                color: ThemeService.textMuted
                                font.family: ThemeService.monoFont
                                font.pixelSize: 10
                            }

                            // Controles Anterior | Onda sinusoidal | Siguiente
                            Row {
                                width: parent.width
                                height: 18
                                spacing: 6

                                Text {
                                    text: "⏮"
                                    color: ThemeService.textSecondary
                                    font.pixelSize: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.activePlayer) root.activePlayer.previous();
                                            else { actionProc.command = ["playerctl", "previous"]; actionProc.running = true; }
                                        }
                                    }
                                }

                                Canvas {
                                    id: waveProgressCanvas
                                    width: parent.width - 36
                                    height: 16
                                    anchors.verticalCenter: parent.verticalCenter

                                    readonly property real progress: {
                                        if (!root.activePlayer || !root.activePlayer.length || root.activePlayer.length <= 0) return 0.35;
                                        return Math.max(0.05, Math.min(1.0, root.activePlayer.position / root.activePlayer.length));
                                    }

                                    onProgressChanged: requestPaint()
                                    onVisibleChanged: if (visible) requestPaint()

                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        var midY = height * 0.5;
                                        var splitX = width * progress;

                                        // Línea restante derecha
                                        ctx.beginPath();
                                        ctx.moveTo(splitX, midY);
                                        ctx.lineTo(width, midY);
                                        ctx.strokeStyle = "rgba(255,255,255,0.22)";
                                        ctx.lineWidth = 2.0;
                                        ctx.stroke();

                                        // Onda sinusoidal líquida izquierda
                                        ctx.beginPath();
                                        for (var x = 0; x <= splitX; x += 3) {
                                            var y = midY + Math.sin(x * 0.25 - root.wavePhase) * 3.0;
                                            if (x === 0) ctx.moveTo(x, y);
                                            else ctx.lineTo(x, y);
                                        }
                                        ctx.strokeStyle = root.accentSecondary.toString();
                                        ctx.lineWidth = 2.4;
                                        ctx.stroke();

                                        // Punto indicador
                                        ctx.beginPath();
                                        ctx.arc(splitX, midY, 3.5, 0, Math.PI * 2);
                                        ctx.fillStyle = "#ffffff";
                                        ctx.fill();
                                    }
                                }

                                Text {
                                    text: "⏭"
                                    color: ThemeService.textSecondary
                                    font.pixelSize: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.activePlayer) root.activePlayer.next();
                                            else { actionProc.command = ["playerctl", "next"]; actionProc.running = true; }
                                        }
                                    }
                                }
                            }
                        }

                        // Botón Play / Pause a la derecha
                        Rectangle {
                            width: 38
                            height: 38
                            radius: 11
                            color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.24)
                            border.width: 1
                            border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.55)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: (root.activePlayer && root.activePlayer.isPlaying) ? "⏸" : "▶"
                                color: ThemeService.textPrimary
                                font.pixelSize: 14
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.activePlayer) root.activePlayer.togglePlaying();
                                    else { actionProc.command = ["playerctl", "play-pause"]; actionProc.running = true; }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 3. ZONA CENTRAL: CALENDARIO (Izq) + CONTROLES Y AGUA (Der)
                // =============================================================
                Row {
                    width: parent.width
                    height: 236
                    spacing: 12

                    // ---------------------------------------------------------
                    // TARJETA IZQUIERDA: FECHA GRANDE + CALENDARIO MENSUAL
                    // ---------------------------------------------------------
                    Rectangle {
                        width: (parent.width - 12) * 0.50
                        height: parent.height
                        radius: 16
                        color: root.innerCardColor
                        border.width: 1
                        border.color: root.innerBorderColor

                        Column {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Row {
                                width: parent.width
                                Column {
                                    width: parent.width - 52
                                    Text {
                                        text: root.weekdayFullLabel
                                        color: root.accentSecondary
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        font.letterSpacing: 1.0
                                    }
                                    Text {
                                        text: root.dayNumberLabel
                                        color: ThemeService.textPrimary
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 34
                                        font.weight: Font.Black
                                        lineHeight: 0.9
                                    }
                                }
                                Column {
                                    width: 52
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text {
                                        anchors.right: parent.right
                                        text: DateTimeService.timeString
                                        color: ThemeService.textPrimary
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        text: "Hyprland"
                                        color: ThemeService.textMuted
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 9
                                    }
                                }
                            }

                            Text {
                                text: root.monthYearLabel
                                color: ThemeService.textMuted
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.letterSpacing: 0.8
                            }

                            // Cabecera días de la semana (D L M X J V S)
                            Grid {
                                width: parent.width
                                columns: 7
                                rowSpacing: 3

                                Repeater {
                                    model: ["D", "L", "M", "X", "J", "V", "S"]
                                    delegate: Text {
                                        required property string modelData
                                        width: (parent.width) / 7
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData
                                        color: ThemeService.textMuted
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                // Días del mes
                                Repeater {
                                    model: root.calendarCells
                                    delegate: Item {
                                        required property var modelData
                                        width: (parent.width) / 7
                                        height: 20

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 19
                                            height: 19
                                            radius: 6
                                            visible: modelData.isToday
                                            color: root.accentColor
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.day
                                            color: modelData.isToday ? "#11141d" : ThemeService.textSecondary
                                            font.family: ThemeService.fontFamily
                                            font.pixelSize: 10
                                            font.weight: modelData.isToday ? Font.Black : Font.Normal
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // TARJETA DERECHA: 4 BOTONES RÁPIDOS + 2 TANQUES DE AGUA
                    // ---------------------------------------------------------
                    Rectangle {
                        width: (parent.width - 12) * 0.50
                        height: parent.height
                        radius: 16
                        color: root.innerCardColor
                        border.width: 1
                        border.color: root.innerBorderColor

                        Row {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            // Columna izquierda: 4 interruptores rápidos
                            Column {
                                id: quickTogglesCol
                                width: (parent.width - 10) * 0.54
                                height: parent.height
                                spacing: 7

                                // 1. Wi-Fi
                                Rectangle {
                                    width: parent.width
                                    height: 47
                                    radius: 11
                                    color: root.wifiEnabled
                                        ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.88)
                                        : "#232838"

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.wifiEnabled ? "📡" : "✕"
                                            color: root.wifiEnabled ? "#11141d" : ThemeService.textSecondary
                                            font.pixelSize: 13
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 84
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            text: root.wifiEnabled ? root.wifiSsid : "Wi-Fi Off"
                                            color: root.wifiEnabled ? "#11141d" : ThemeService.textSecondary
                                            font.family: ThemeService.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.wifiEnabled = !root.wifiEnabled;
                                            actionProc.command = ["nmcli", "radio", "wifi", root.wifiEnabled ? "on" : "off"];
                                            actionProc.running = true;
                                        }
                                    }
                                }

                                // 2. Bluetooth
                                Rectangle {
                                    width: parent.width
                                    height: 47
                                    radius: 11
                                    color: root.btEnabled
                                        ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.88)
                                        : "#232838"

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "ᛒ"
                                            color: root.btEnabled ? "#11141d" : ThemeService.textSecondary
                                            font.pixelSize: 14
                                            font.weight: Font.Bold
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.btEnabled ? "On" : "Off"
                                            color: root.btEnabled ? "#11141d" : ThemeService.textSecondary
                                            font.family: ThemeService.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.btEnabled = !root.btEnabled;
                                            actionProc.command = ["bluetoothctl", "power", root.btEnabled ? "on" : "off"];
                                            actionProc.running = true;
                                        }
                                    }
                                }

                                // 3. Perfil de energía (balanced / performance / power-saver)
                                Rectangle {
                                    width: parent.width
                                    height: 47
                                    radius: 11
                                    color: "#232838"
                                    border.width: 1
                                    border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.3)

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "⚙"
                                            color: root.accentSecondary
                                            font.pixelSize: 14
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.powerProfile === "power-saver" ? "Eco" : (root.powerProfile === "performance" ? "Max" : "Auto")
                                            color: ThemeService.textSecondary
                                            font.family: ThemeService.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.cyclePowerProfile()
                                    }
                                }

                                // 4. Silenciar Audio Rápido (Mute)
                                Rectangle {
                                    width: parent.width
                                    height: 47
                                    radius: 11
                                    color: root.isMuted ? "#4a2330" : "#232838"

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.isMuted ? "✕" : "◈"
                                            color: root.isMuted ? "#f38ba8" : root.accentSecondary
                                            font.pixelSize: 14
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.isMuted ? "Mute" : "Audio"
                                            color: root.isMuted ? "#f38ba8" : ThemeService.textSecondary
                                            font.family: ThemeService.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.defaultSink && root.defaultSink.audio) {
                                                root.defaultSink.audio.muted = !root.defaultSink.audio.muted;
                                            }
                                        }
                                    }
                                }
                            }

                            // Columna derecha: 2 Tanques Verticales de Agua (Brillo y Volumen)
                            Row {
                                width: (parent.width - 10) * 0.46
                                height: parent.height
                                spacing: 8

                                // Tanque 1: BRILLO
                                Rectangle {
                                    width: (parent.width - 8) * 0.5
                                    height: parent.height
                                    radius: 16
                                    color: "#222736"
                                    border.width: 1
                                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                    clip: true

                                    WaterFill {
                                        anchors.fill: parent
                                        cornerRadius: 15
                                        orientation: "vertical"
                                        waveColor: "#64d2ff"
                                        liquidOpacity: 0.9
                                        waveAmplitude: 3.5
                                        animating: root.visible
                                        fillLevel: root.brightnessPercent / 100.0
                                    }

                                    Text {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 10
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "☀"
                                        color: root.brightnessPercent > 18 ? "#11141d" : ThemeService.textPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.SizeVerCursor
                                        onPressed: mouse => root.setBrightnessFraction(1.0 - (mouse.y / height))
                                        onPositionChanged: mouse => { if (pressed) root.setBrightnessFraction(1.0 - (mouse.y / height)); }
                                        onWheel: wheel => root.setBrightnessFraction((root.brightnessPercent / 100.0) + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
                                    }
                                }

                                // Tanque 2: VOLUMEN
                                Rectangle {
                                    width: (parent.width - 8) * 0.5
                                    height: parent.height
                                    radius: 16
                                    color: "#222736"
                                    border.width: 1
                                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                    clip: true

                                    WaterFill {
                                        anchors.fill: parent
                                        cornerRadius: 15
                                        orientation: "vertical"
                                        waveColor: root.isMuted ? "#f38ba8" : root.accentColor
                                        liquidOpacity: 0.92
                                        waveAmplitude: 3.5
                                        animating: root.visible
                                        fillLevel: Math.max(0.0, Math.min(1.0, root.volumePercent / 100.0))
                                    }

                                    Text {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 10
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.volumePercent + "%"
                                        color: root.volumePercent > 20 ? "#11141d" : ThemeService.textPrimary
                                        font.family: ThemeService.fontFamily
                                        font.pixelSize: 9
                                        font.weight: Font.Black
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.SizeVerCursor
                                        onPressed: mouse => root.setVolumeFraction(1.0 - (mouse.y / height))
                                        onPositionChanged: mouse => { if (pressed) root.setVolumeFraction(1.0 - (mouse.y / height)); }
                                        onWheel: wheel => root.setVolumeFraction((root.volumePercent / 100.0) + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 4. PIE DE ESTADO RÁPIDO (Sin notificaciones, tal como pediste)
                // =============================================================
                Rectangle {
                    width: parent.width
                    height: 48
                    radius: 14
                    color: root.innerCardColor
                    border.width: 1
                    border.color: root.innerBorderColor

                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                text: "Sistema"
                                color: ThemeService.textPrimary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            Text {
                                text: "•  Red: " + root.wifiSsid + "   •   Perfil: " + root.powerProfile
                                color: ThemeService.textSecondary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 11
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: DateTimeService.weekdayShort + " " + DateTimeService.dayNumber + " " + DateTimeService.monthShort
                            color: root.accentSecondary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }
}
