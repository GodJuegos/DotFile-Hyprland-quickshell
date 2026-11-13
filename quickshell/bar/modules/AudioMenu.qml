// ~/.config/quickshell/bar/modules/AudioMenu.qml
// =============================================================================
// MÓDULO: Panel Desplegable de Audio, Salidas, Música y Radar (AudioMenu.qml)
// =============================================================================
// CARACTERÍSTICAS (Basado en tus 2 capturas de referencia):
// 1. Tanque Cuadrado de Agua Vertical (`WaterFill` en modo "vertical", color cian
//    `#2ec4d6`) arriba a la izquierda mostrando el `%` de volumen con olas en vivo.
//    Puedes usar la rueda del ratón o arrastrar dentro del tanque para subir/bajar
//    el nivel de agua y el volumen.
// 2. Cabecera del dispositivo activo arriba a la derecha (nombre, identificador
//    PipeWire `alsa_output...` / `bluez_output...`, botón mute y barra cian).
// 3. Pestañas (`Outputs` | `Inputs` | `Streams` | `⚡ Radar`):
//    - `Outputs`: Lista todas las salidas de audio de PipeWire. La salida activa
//      se muestra resaltada en cian (`Active default`) y las demás muestran su
//      propio control de volumen individual. Haz clic en cualquiera para activarla.
//    - `Inputs`: Lista micrófonos/entradas con control de ganancia individual.
//    - `Streams`: Control de Música (`Mpris` / `playerctl`) + volumen por aplicación.
//    - `⚡ Radar`: Vista orbital con rayos eléctricos (`EnergyBeams`) y botón
//      `Scan` que se llena con agua rosa de izquierda a derecha.
// 4. Auto-cierre inteligente cuando el puntero entra al cuadro y luego sale.
// =============================================================================
// CÓMO CAMBIAR COLORES:
// - `accentCyan`: Color del agua y controles de audio (`#2ec4d6`).
// - `accentPink`: Color del modo Radar/Scan (`#c978ff`).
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

    WlrLayershell.namespace: "qs-audiomenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: -1

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Colores exactos de las capturas de referencia
    readonly property color accentCyan: "#2ec4d6"
    readonly property color accentPink: "#c978ff"
    readonly property color cardBgColor: "#f411131a"
    readonly property color itemBgColor: "#191c26"

    // Pestaña activa: "outputs", "inputs", "streams", "radar"
    property string activeTab: "outputs"

    // Control de auto-cierre al salir con el puntero
    property bool mouseHasEntered: false
    property real dropProgress: 0.0

    // Seguimiento reactivo de todos los nodos de PipeWire
    PwObjectTracker {
        objects: Pipewire.nodes.values
    }

    property var defaultSink: Pipewire.defaultAudioSink
    property var defaultSource: Pipewire.defaultAudioSource

    readonly property bool isMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    readonly property int currentVolume: (defaultSink && defaultSink.audio && !isNaN(defaultSink.audio.volume))
        ? Math.round(defaultSink.audio.volume * 100)
        : 0

    // Listas filtradas de nodos PipeWire
    readonly property var outputSinks: {
        var list = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n && n.audio && n.isSink && !n.isStream) {
                list.push(n);
            }
        }
        return list;
    }

    readonly property var inputSources: {
        var list = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n && n.audio && !n.isSink && !n.isStream) {
                list.push(n);
            }
        }
        return list;
    }

    readonly property var streamNodes: {
        var list = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n && n.audio && n.isStream) {
                list.push(n);
            }
        }
        return list;
    }

    property var activePlayer: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    property bool btScanning: false

    function open() {
        closeTimer.stop();
        mouseHasEntered = false;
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

    function setMasterVolume(fraction) {
        var clamped = Math.max(0.0, Math.min(1.0, fraction));
        if (defaultSink && defaultSink.audio) {
            defaultSink.audio.volume = clamped;
        }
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
        id: helperProc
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
    // CONTENEDOR DESPLEGABLE CON EFECTO AGUA DESDE LA BARRA SUPERIOR
    // =========================================================================
    Item {
        id: dropContainer
        width: 440
        height: 500

        anchors.top: parent.top
        anchors.topMargin: ConfigService.barPosition === "top"
            ? (ConfigService.barThickness + ConfigService.barMargin + 2)
            : 14
        anchors.right: parent.right
        anchors.rightMargin: ConfigService.barMargin + 48

        transformOrigin: Item.TopRight
        scale: 0.86 + 0.14 * root.dropProgress
        opacity: Math.min(1.0, root.dropProgress * 1.35)

        // Cuello cóncavo superior ("efecto agua" unido a la barra superior)
        Canvas {
            anchors.bottom: panelCard.top
            anchors.right: panelCard.right
            anchors.rightMargin: 18
            width: 110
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
            radius: 22
            color: root.cardBgColor
            border.width: 1.4
            border.color: root.activeTab === "radar"
                ? Qt.rgba(root.accentPink.r, root.accentPink.g, root.accentPink.b, 0.35)
                : Qt.rgba(root.accentCyan.r, root.accentCyan.g, root.accentCyan.b, 0.32)
            clip: true

            focus: root.visible
            Keys.onEscapePressed: root.close()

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

            // =================================================================
            // 1. CABECERA SUPERIOR: TANQUE DE AGUA (76%) + DISPOSITIVO ACTIVO
            //    (Idéntico a tu captura de referencia de Audio)
            // =================================================================
            Item {
                id: topAudioHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 18
                height: 110

                // TANQUE CUADRADO DE AGUA CON OLAS VERTICALES (Izquierda)
                Rectangle {
                    id: waterTankBox
                    width: 108
                    height: 108
                    radius: 14
                    color: "#171a24"
                    border.width: 2.2
                    border.color: root.isMuted ? "#f38ba8" : root.accentCyan
                    clip: true

                    WaterFill {
                        id: masterTankWater
                        anchors.fill: parent
                        anchors.margins: 2
                        cornerRadius: 12
                        orientation: "vertical"
                        waveColor: root.isMuted ? "#f38ba8" : root.accentCyan
                        liquidOpacity: 0.92
                        waveAmplitude: 4.2
                        animating: root.visible
                        fillLevel: Math.max(0.0, Math.min(1.0, root.currentVolume / 100.0))
                    }

                    // Porcentaje grande dentro del tanque (76%)
                    Text {
                        anchors.centerIn: parent
                        text: root.isMuted ? "MUTE" : (root.currentVolume + "%")
                        color: root.currentVolume > 48 ? "#141820" : "#ffffff"
                        font.family: ConfigService.fontFamily
                        font.pixelSize: root.isMuted ? 20 : 26
                        font.weight: Font.Black
                    }

                    // Arrastrar o usar scroll en el tanque cambia el volumen como agua
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeVerCursor
                        onPressed: mouse => {
                            root.setMasterVolume(1.0 - (mouse.y / height));
                        }
                        onPositionChanged: mouse => {
                            if (pressed) {
                                root.setMasterVolume(1.0 - (mouse.y / height));
                            }
                        }
                        onWheel: wheel => {
                            var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                            root.setMasterVolume((root.currentVolume / 100.0) + delta);
                        }
                    }
                }

                // INFORMACIÓN DE LA SALIDA ACTIVA + BARRA DE VOLUMEN (Derecha)
                Column {
                    anchors.left: waterTankBox.right
                    anchors.leftMargin: 16
                    anchors.right: parent.right
                    anchors.verticalCenter: waterTankBox.verticalCenter
                    spacing: 6

                    Text {
                        width: parent.width
                        text: root.defaultSink
                            ? (root.defaultSink.description || root.defaultSink.name || "Salida de Audio")
                            : "Sin salida activa"
                        color: "#ffffff"
                        font.family: ConfigService.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: root.defaultSink ? (root.defaultSink.name || "pipewire.sink") : "pipewire"
                        color: "#7f849c"
                        font.family: ConfigService.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }

                    Item { width: 1; height: 4 }

                    // Fila de Botón Mute + Barra Deslizante Cian + %
                    Row {
                        width: parent.width
                        height: 28
                        spacing: 10

                        // Botón circular de Mute
                        Rectangle {
                            width: 28
                            height: 28
                            radius: 14
                            color: "#222634"
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: root.isMuted ? "🔇" : "🔊"
                                color: root.isMuted ? "#f38ba8" : "#9399b2"
                                font.family: ConfigService.fontFamily
                                font.pixelSize: 14
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.defaultSink && root.defaultSink.audio) {
                                        root.defaultSink.audio.muted = !root.defaultSink.audio.muted;
                                    }
                                }
                            }
                        }

                        // Píldora deslizante cian (Slider)
                        Rectangle {
                            id: masterSliderTrack
                            width: parent.width - 82
                            height: 16
                            radius: 8
                            color: "#222634"
                            anchors.verticalCenter: parent.verticalCenter
                            clip: true

                            Rectangle {
                                width: Math.max(8, parent.width * Math.min(1.0, root.currentVolume / 100.0))
                                height: parent.height
                                radius: 8
                                color: root.isMuted ? "#f38ba8" : root.accentCyan
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => root.setMasterVolume(mouse.x / width)
                                onPositionChanged: mouse => {
                                    if (pressed) root.setMasterVolume(mouse.x / width);
                                }
                            }
                        }

                        Text {
                            width: 34
                            text: root.currentVolume + "%"
                            color: "#9399b2"
                            font.family: ConfigService.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            horizontalAlignment: Text.AlignRight
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // =================================================================
            // 2. BARRA DE PESTAÑAS: [ Outputs | Inputs | Streams | ⚡ Radar ]
            // =================================================================
            Rectangle {
                id: tabsBar
                anchors.top: topAudioHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 14
                height: 38
                radius: 10
                color: "#181b24"
                border.width: 1
                border.color: "#252938"

                Row {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "outputs", label: "Outputs" },
                            { id: "inputs",  label: "Inputs" },
                            { id: "streams", label: "Streams" },
                            { id: "radar",   label: "⚡ Rayos" }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCurrent: root.activeTab === modelData.id
                            width: (tabsBar.width - 18) / 4
                            height: parent.height
                            radius: 8
                            color: isCurrent
                                ? (modelData.id === "radar" ? root.accentPink : root.accentCyan)
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: parent.isCurrent ? "#12151e" : "#7f849c"
                                font.family: ConfigService.fontFamily
                                font.pixelSize: 12
                                font.weight: parent.isCurrent ? Font.Bold : Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeTab = modelData.id
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 3A. CONTENIDO DE SALIDAS / ENTRADAS / MÚSICA (Outputs, Inputs, Streams)
            // =================================================================
            Flickable {
                id: devicesFlick
                anchors.top: tabsBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 18
                anchors.topMargin: 12
                contentHeight: devicesColumn.implicitHeight
                clip: true
                visible: root.activeTab !== "radar"

                Column {
                    id: devicesColumn
                    width: parent.width
                    spacing: 10

                    // ---------------------------------------------------------
                    // TARJETA DE MÚSICA (Visible en la pestaña "Streams")
                    // ---------------------------------------------------------
                    Rectangle {
                        width: parent.width
                        height: 68
                        radius: 12
                        color: "#191c26"
                        border.width: 1
                        border.color: "#262b3a"
                        visible: root.activeTab === "streams"

                        Row {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            Rectangle {
                                width: 44
                                height: 44
                                radius: 10
                                color: "#232838"
                                Text {
                                    anchors.centerIn: parent
                                    text: "🎵"
                                    color: root.accentCyan
                                    font.family: ConfigService.fontFamily
                                    font.pixelSize: 20
                                }
                            }

                            Column {
                                width: parent.width - 170
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: (root.activePlayer && root.activePlayer.trackTitle)
                                        ? root.activePlayer.trackTitle
                                        : "Reproductor Multimedia"
                                    color: "#ffffff"
                                    font.family: ConfigService.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: (root.activePlayer && root.activePlayer.trackArtist)
                                        ? root.activePlayer.trackArtist
                                        : "Usa playerctl / MPRIS"
                                    color: "#7f849c"
                                    font.family: ConfigService.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: "#232838"
                                    Text { anchors.centerIn: parent; text: "⏮"; color: "#ffffff"; font.pixelSize: 13 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.activePlayer) root.activePlayer.previous();
                                            else {
                                                helperProc.command = ["playerctl", "previous"];
                                                helperProc.running = true;
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 34; height: 34; radius: 17
                                    color: root.accentCyan
                                    Text {
                                        anchors.centerIn: parent
                                        text: (root.activePlayer && root.activePlayer.isPlaying) ? "⏸" : "▶"
                                        color: "#12151e"
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.activePlayer) root.activePlayer.togglePlaying();
                                            else {
                                                helperProc.command = ["playerctl", "play-pause"];
                                                helperProc.running = true;
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: "#232838"
                                    Text { anchors.centerIn: parent; text: "⏭"; color: "#ffffff"; font.pixelSize: 13 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.activePlayer) root.activePlayer.next();
                                            else {
                                                helperProc.command = ["playerctl", "next"];
                                                helperProc.running = true;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // LISTA DE NODOS DE AUDIO (Outputs / Inputs / Streams)
                    // ---------------------------------------------------------
                    Repeater {
                        model: root.activeTab === "outputs"
                            ? root.outputSinks
                            : (root.activeTab === "inputs" ? root.inputSources : root.streamNodes)

                        delegate: Rectangle {
                            id: devCard
                            required property var modelData
                            readonly property bool isDefault: (root.activeTab === "outputs" && modelData === root.defaultSink)
                                || (root.activeTab === "inputs" && modelData === root.defaultSource)
                            readonly property int devVol: (modelData && modelData.audio && !isNaN(modelData.audio.volume))
                                ? Math.round(modelData.audio.volume * 100)
                                : 0
                            readonly property bool devMuted: (modelData && modelData.audio) ? modelData.audio.muted : false

                            width: devicesColumn.width
                            height: isDefault ? 58 : 84
                            radius: 12
                            color: isDefault ? root.accentCyan : root.itemBgColor
                            border.width: isDefault ? 0 : 1
                            border.color: "#252938"

                            // Cabecera del dispositivo (Clic para elegir como salida/entrada predeterminada)
                            Item {
                                id: devHeaderArea
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 54

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 12

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.activeTab === "inputs" ? "🎤" : "🔊"
                                        color: devCard.isDefault ? "#12151e" : "#ffffff"
                                        font.family: ConfigService.fontFamily
                                        font.pixelSize: 18
                                    }

                                    Column {
                                        width: parent.width - 40
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2

                                        Text {
                                            width: parent.width
                                            text: devCard.modelData
                                                ? (devCard.modelData.description || devCard.modelData.name || "Dispositivo")
                                                : "Dispositivo"
                                            color: devCard.isDefault ? "#12151e" : "#ffffff"
                                            font.family: ConfigService.fontFamily
                                            font.pixelSize: 13
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            text: devCard.isDefault
                                                ? "Active default"
                                                : (devCard.modelData ? (devCard.modelData.name || "") : "")
                                            color: devCard.isDefault ? "#1e2631" : "#7f849c"
                                            font.family: ConfigService.fontFamily
                                            font.pixelSize: 11
                                            font.weight: devCard.isDefault ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.activeTab === "outputs" && devCard.modelData) {
                                            Pipewire.preferredDefaultAudioSink = devCard.modelData;
                                        } else if (root.activeTab === "inputs" && devCard.modelData) {
                                            Pipewire.preferredDefaultAudioSource = devCard.modelData;
                                        }
                                    }
                                }
                            }

                            // Barra de volumen individual para los dispositivos secundarios (igual a la foto)
                            Row {
                                visible: !devCard.isDefault
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                anchors.bottomMargin: 10
                                height: 20
                                spacing: 10

                                Text {
                                    text: devCard.devMuted ? "🔇" : "🔊"
                                    color: devCard.devMuted ? "#f38ba8" : "#7f849c"
                                    font.family: ConfigService.fontFamily
                                    font.pixelSize: 13
                                    anchors.verticalCenter: parent.verticalCenter

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (devCard.modelData && devCard.modelData.audio) {
                                                devCard.modelData.audio.muted = !devCard.modelData.audio.muted;
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: parent.width - 68
                                    height: 12
                                    radius: 6
                                    color: "#232734"
                                    anchors.verticalCenter: parent.verticalCenter
                                    clip: true

                                    Rectangle {
                                        width: Math.max(6, parent.width * Math.min(1.0, devCard.devVol / 100.0))
                                        height: parent.height
                                        radius: 6
                                        color: devCard.devMuted ? "#585b70" : root.accentCyan
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: mouse => {
                                            if (devCard.modelData && devCard.modelData.audio) {
                                                devCard.modelData.audio.volume = Math.max(0.0, Math.min(1.0, mouse.x / width));
                                            }
                                        }
                                        onPositionChanged: mouse => {
                                            if (pressed && devCard.modelData && devCard.modelData.audio) {
                                                devCard.modelData.audio.volume = Math.max(0.0, Math.min(1.0, mouse.x / width));
                                            }
                                        }
                                    }
                                }

                                Text {
                                    width: 34
                                    text: devCard.devVol + "%"
                                    color: "#7f849c"
                                    font.family: ConfigService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    horizontalAlignment: Text.AlignRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 3B. PESTAÑA "⚡ RAYOS" DENTRO DE AUDIO: Radar con Botón Scan Rosa
            //     (Conecta el dispositivo de audio central mediante rayos a Scan,
            //      Unpair, Hi-Fi A2DP y Batería/Volumen como en tu segunda imagen)
            // =================================================================
            Item {
                id: audioRadarView
                anchors.top: tabsBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 10
                visible: root.activeTab === "radar"

                readonly property real cx: width * 0.5
                readonly property real cy: height * 0.5

                EnergyBeams {
                    anchors.fill: parent
                    centerX: audioRadarView.cx
                    centerY: audioRadarView.cy
                    coreRadius: 50
                    haloRadius: 64
                    beamColor: root.accentPink
                    active: root.visible && root.activeTab === "radar"
                    targets: [
                        { x: scanBtn.x + scanBtn.width * 0.35, y: scanBtn.y + scanBtn.height * 0.5, clipRadius: 20, color: "#c978ff" },
                        { x: unpairBtn.x + unpairBtn.width * 0.75, y: unpairBtn.y + unpairBtn.height * 0.5, clipRadius: 24, color: "#c978ff" },
                        { x: volNodeBtn.x + volNodeBtn.width * 0.25, y: volNodeBtn.y + volNodeBtn.height * 0.5, clipRadius: 22, color: "#c978ff" },
                        { x: codecNodeBtn.x + codecNodeBtn.width * 0.5, y: codecNodeBtn.y + codecNodeBtn.height * 0.35, clipRadius: 20, color: "#c978ff" }
                    ]
                }

                // Círculo Central de Auriculares (como "JBL Tune 720BT Connected" en la imagen)
                Rectangle {
                    width: 100
                    height: 100
                    radius: 50
                    x: audioRadarView.cx - 50
                    y: audioRadarView.cy - 50
                    color: root.accentPink
                    border.width: 2
                    border.color: "#f2d6ff"

                    Column {
                        anchors.centerIn: parent
                        spacing: 2

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "🎧"
                            font.pixelSize: 24
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 88
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: root.defaultSink ? (root.defaultSink.description || "Audio") : "Audio"
                            color: "#161320"
                            font.family: ConfigService.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.btScanning ? "Scanning..." : "Connected"
                            color: "#2d243b"
                            font.family: ConfigService.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }
                    }
                }

                // Botón "Scan" con llenado de agua rosa (Arriba-Derecha)
                LiquidHoldButton {
                    id: scanBtn
                    width: 118
                    height: 40
                    x: audioRadarView.cx + 16
                    y: audioRadarView.cy - 116
                    icon: "📡"
                    label: root.btScanning ? "Scanning" : "Scan"
                    liquidColor: "#c978ff"
                    holdDuration: 850
                    onConfirmed: {
                        root.btScanning = true;
                        helperProc.command = ["bash", "-c", "bluetoothctl --timeout 5 scan on >/dev/null 2>&1 &"];
                        helperProc.running = true;
                    }
                }

                // Botón "Unpair / Mute" (Arriba-Izquierda)
                LiquidHoldButton {
                    id: unpairBtn
                    width: 118
                    height: 40
                    x: audioRadarView.cx - 178
                    y: audioRadarView.cy - 86
                    icon: "🗑"
                    label: "Unpair"
                    liquidColor: "#c978ff"
                    holdDuration: 850
                    onConfirmed: {
                        if (root.defaultSink && root.defaultSink.audio) {
                            root.defaultSink.audio.muted = !root.defaultSink.audio.muted;
                        }
                    }
                }

                // Nodo de Porcentaje (Derecha)
                LiquidHoldButton {
                    id: volNodeBtn
                    width: 112
                    height: 40
                    x: audioRadarView.cx + 76
                    y: audioRadarView.cy - 16
                    icon: "🔋"
                    label: root.currentVolume + "%"
                    liquidColor: "#c978ff"
                    holdDuration: 700
                    onConfirmed: {
                        root.activeTab = "outputs";
                    }
                }

                // Nodo "Hi-Fi (A2DP)" (Abajo)
                LiquidHoldButton {
                    id: codecNodeBtn
                    width: 138
                    height: 40
                    x: audioRadarView.cx - 50
                    y: audioRadarView.cy + 74
                    icon: "🔊"
                    label: "Hi-Fi (A2DP)"
                    liquidColor: "#c978ff"
                    holdDuration: 700
                    onConfirmed: {
                        root.activeTab = "outputs";
                    }
                }
            }
        }
    }
}
