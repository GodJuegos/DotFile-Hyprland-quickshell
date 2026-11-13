// ~/.config/quickshell/bar/modules/LockScreen.qml
// =============================================================================
// MÓDULO: Pantalla de Bloqueo AOD + Salvapantallas de Clima (LockScreen.qml)
// =============================================================================
// CARACTERÍSTICAS:
// 1. Bloqueo real de sesión Wayland (`WlSessionLock`) con contraseña de usuario
//    verificada por PAM (`PamContext`).
// 2. Modo AOD (Always-On Display) ultraligero: fondo oscuro para enfriar/ahorrar
//    energía mientras tus DESCARGAS, TERMINAL y MÚSICA siguen funcionando.
// 3. Optimización térmica automática al bloquear:
//    - Cambia el perfil de energía a `power-saver` (`powerprofilesctl`).
//    - Pausa temporalmente `wobble` y `blur:variant` de Hyprland mientras está
//      bloqueado y los restaura al desbloquear.
// 4. Salvapantallas de Clima (como Windows, pero optimizado a ~24 FPS y 20 partículas):
//    Cambia automáticamente cada 5 minutos entre:
//      0: "rain"    -> Lluvia suave
//      1: "storm"   -> Tormenta con lluvia y relámpagos tenues
//      2: "bubbles" -> Burbujas de agua estilo cristal líquido
//      3: "stars"   -> Noche despejada con partículas suaves
// 5. Bloqueo automático por espera (`IdleMonitor` a los 5 minutos sin uso).
// =============================================================================
// CÓMO PERSONALIZAR:
// - `idleTimeoutSeconds`: Segundos de espera antes de bloquear solo (300 = 5 min).
// - `weatherCycleMs`: Cada cuántos ms cambia el clima del salvapantallas (300000 = 5 min).
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Deja de funcionar el bloqueo automático tras inactividad (`IdleMonitor`) y
//   el bloqueo manual por IPC (`quickshell ipc call lockscreen lock`) desde
//   `PowerMenu.qml` o `keybinds.lua`.
// - `Bar.qml` fallará al iniciar Quickshell si aún instancia `LockScreen`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `LockScreen 1.0 LockScreen.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Instancia `LockScreen { id: lockScreen }`
//    y el `IpcHandler { target: "lockscreen" }`.
// 3. `~/.config/quickshell/bar/modules/PowerMenu.qml`: Botón "Bloquear" que
//    llama a `lockScreen.lock()` / IPC `lockscreen lock`.
// 4. `~/.config/hypr/config/keybinds.lua`: Si tienes un atajo para bloquear
//    pantalla con `quickshell ipc call lockscreen lock`.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import "../../services"

Scope {
    id: root

    // Tiempo de espera sin uso antes de activar el bloqueo AOD (300 seg = 5 min)
    property int idleTimeoutSeconds: 300
    // Cambio automático de clima cada 5 minutos (300000 ms)
    property int weatherCycleMs: 300000

    property bool isLocked: lockSession.locked
    property string savedPowerProfile: "balanced"
    property string passwordBuffer: ""
    property string errorMessage: ""
    property bool authenticating: false

    // Estado del salvapantallas: 0=rain, 1=storm, 2=bubbles, 3=stars
    property int weatherIndex: 0
    readonly property var weatherModes: [
        { id: "rain",    icon: "🌧", label: "Lluvia suave" },
        { id: "storm",   icon: "⛈", label: "Tormenta eléctrica" },
        { id: "bubbles", icon: "🫧", label: "Burbujas líquidas" },
        { id: "stars",   icon: "✨", label: "Brisa nocturna" }
    ]

    property var activePlayer: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null

    function lock() {
        if (lockSession.locked) return;
        passwordBuffer = "";
        errorMessage = "";
        authenticating = false;
        enterPowerSaveProc.running = true;
        lockSession.locked = true;
    }

    function unlockSuccess() {
        lockSession.locked = false;
        passwordBuffer = "";
        errorMessage = "";
        authenticating = false;
        restorePowerProc.command = [
            "bash", "-c",
            "powerprofilesctl set " + root.savedPowerProfile + " >/dev/null 2>&1; " +
            "hyprctl --batch 'keyword decoration:wobble:enabled true ; keyword decoration:blur:variant 8' >/dev/null 2>&1"
        ];
        restorePowerProc.running = true;
    }

    function submitPassword() {
        if (root.authenticating || root.passwordBuffer.length === 0) return;
        root.authenticating = true;
        root.errorMessage = "";
        pam.start();
    }

    // Guarda perfil actual, activa power-saver y reduce efectos de GPU al bloquear
    Process {
        id: enterPowerSaveProc
        command: [
            "bash", "-c",
            "CUR=$(powerprofilesctl get 2>/dev/null || echo balanced); " +
            "echo \"$CUR\"; " +
            "powerprofilesctl set power-saver >/dev/null 2>&1; " +
            "hyprctl --batch 'keyword decoration:wobble:enabled false ; keyword decoration:blur:variant 0' >/dev/null 2>&1"
        ]
        stdout: SplitParser {
            onRead: data => {
                var p = data.trim();
                if (p === "balanced" || p === "performance" || p === "power-saver") {
                    root.savedPowerProfile = p;
                }
            }
        }
    }

    Process {
        id: restorePowerProc
    }

    Process {
        id: mediaProc
    }

    // Autenticación real contra PAM del sistema Linux
    PamContext {
        id: pam
        user: Quickshell.env("USER")
        config: "system-auth"

        onPamMessage: {
            if (pam.responseRequired) {
                pam.respond(root.passwordBuffer);
            }
        }

        onCompleted: result => {
            root.authenticating = false;
            if (result === PamResult.Success) {
                root.unlockSuccess();
            } else {
                root.passwordBuffer = "";
                root.errorMessage = "Contraseña incorrecta";
            }
        }

        onError: {
            root.authenticating = false;
            root.errorMessage = "Error de autenticación PAM";
        }
    }

    // Detector nativo de inactividad Wayland (entra a AOD si no se usa en 5 min)
    IdleMonitor {
        enabled: !lockSession.locked && root.idleTimeoutSeconds > 0
        timeout: root.idleTimeoutSeconds
        respectInhibitors: true
        onIsIdleChanged: {
            if (isIdle && !lockSession.locked) {
                root.lock();
            }
        }
    }

    // Cambio de clima cada 5 minutos mientras está bloqueado
    Timer {
        interval: root.weatherCycleMs
        repeat: true
        running: lockSession.locked
        onTriggered: {
            root.weatherIndex = (root.weatherIndex + 1) % root.weatherModes.length;
        }
    }

    // Bloqueo de sesión Wayland
    WlSessionLock {
        id: lockSession
        locked: false

        surface: Component {
            WlSessionLockSurface {
                id: lockSurface
                color: "#05070d"

                // Desplazamiento sutil anti-quemado según el ciclo de clima
                readonly property real driftX: (root.weatherIndex % 2 === 0 ? -1 : 1) * 14
                readonly property real driftY: (root.weatherIndex < 2 ? -10 : 10)

                // =============================================================
                // SALVAPANTALLAS DE CLIMA ULTRALIGERO (~24 FPS, 20 PARTÍCULAS)
                // =============================================================
                Canvas {
                    id: weatherCanvas
                    anchors.fill: parent
                    renderTarget: Canvas.Image

                    property var particles: []
                    property real flashAlpha: 0.0
                    property int tickCount: 0

                    function initParticles() {
                        var list = [];
                        for (var i = 0; i < 20; i++) {
                            list.push({
                                x: Math.random(),
                                y: Math.random(),
                                speed: 0.004 + Math.random() * 0.008,
                                size: 3 + Math.random() * 14,
                                drift: (Math.random() - 0.5) * 0.0015
                            });
                        }
                        particles = list;
                    }

                    Component.onCompleted: initParticles()

                    Timer {
                        interval: 42 // ~24 FPS: suavidad con consumo casi nulo
                        repeat: true
                        running: lockSession.locked && lockSurface.visible
                        onTriggered: {
                            var mode = root.weatherModes[root.weatherIndex].id;
                            var list = weatherCanvas.particles;
                            weatherCanvas.tickCount++;

                            for (var i = 0; i < list.length; i++) {
                                var p = list[i];
                                if (mode === "rain" || mode === "storm") {
                                    p.y += p.speed * (mode === "storm" ? 1.85 : 1.25);
                                    p.x += 0.0018;
                                    if (p.y > 1.05) { p.y = -0.05; p.x = Math.random(); }
                                    if (p.x > 1.05) { p.x = -0.05; }
                                } else if (mode === "bubbles") {
                                    p.y -= p.speed * 0.45;
                                    p.x += Math.sin(weatherCanvas.tickCount * 0.05 + i) * 0.0008;
                                    if (p.y < -0.08) { p.y = 1.08; p.x = Math.random(); }
                                } else {
                                    // Brisa nocturna / estrellas
                                    p.x += p.drift;
                                    if (p.x < 0) p.x = 1;
                                    if (p.x > 1) p.x = 0;
                                }
                            }

                            // Relámpago sutil ocasional en modo tormenta
                            if (mode === "storm") {
                                if (weatherCanvas.flashAlpha > 0.01) {
                                    weatherCanvas.flashAlpha *= 0.82;
                                } else if (weatherCanvas.tickCount % 190 === 0) {
                                    weatherCanvas.flashAlpha = 0.16;
                                }
                            } else {
                                weatherCanvas.flashAlpha = 0.0;
                            }

                            weatherCanvas.requestPaint();
                        }
                    }

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        var mode = root.weatherModes[root.weatherIndex].id;
                        var list = particles;

                        // Destello tenue de relámpago en tormenta
                        if (flashAlpha > 0.01) {
                            ctx.fillStyle = Qt.rgba(0.65, 0.82, 1.0, flashAlpha);
                            ctx.fillRect(0, 0, width, height);
                        }

                        for (var i = 0; i < list.length; i++) {
                            var p = list[i];
                            var px = p.x * width;
                            var py = p.y * height;

                            if (mode === "rain" || mode === "storm") {
                                ctx.beginPath();
                                ctx.moveTo(px, py);
                                ctx.lineTo(px + 5, py + (mode === "storm" ? 26 : 18));
                                ctx.strokeStyle = mode === "storm"
                                    ? "rgba(130, 200, 255, 0.34)"
                                    : "rgba(100, 210, 255, 0.24)";
                                ctx.lineWidth = 1.3;
                                ctx.stroke();
                            } else if (mode === "bubbles") {
                                ctx.beginPath();
                                ctx.arc(px, py, p.size, 0, Math.PI * 2);
                                ctx.fillStyle = "rgba(46, 196, 214, 0.08)";
                                ctx.fill();
                                ctx.strokeStyle = "rgba(100, 210, 255, 0.26)";
                                ctx.lineWidth = 1.0;
                                ctx.stroke();
                            } else {
                                var pulse = 0.15 + 0.20 * Math.abs(Math.sin(tickCount * 0.03 + i));
                                ctx.beginPath();
                                ctx.arc(px, py, 1.8, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(0.75, 0.90, 1.0, pulse);
                                ctx.fill();
                            }
                        }
                    }
                }

                // =============================================================
                // CONTENIDO CENTRAL AOD (Reloj + Clima + Música + Contraseña)
                // =============================================================
                Column {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: lockSurface.driftX
                    anchors.verticalCenterOffset: lockSurface.driftY
                    width: 390
                    spacing: 18

                    Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }

                    // 1. RELOJ Y FECHA AOD
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 2

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: DateTimeService.timeString
                            color: "#e6edf7"
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 72
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: DateTimeService.weekdayShort + ", " + DateTimeService.dayNumber + " " + DateTimeService.monthShort
                            color: ThemeService.accentCyan
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 16
                            font.weight: Font.Bold
                        }
                    }

                    // 2. PÍLDORA DE ESTADO TÉRMICO + CLIMA DEL SALVAPANTALLAS
                    // (Haz clic en ella para probar/cambiar de clima al instante)
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: statusRow.implicitWidth + 28
                        height: 32
                        radius: 16
                        color: "#cc10131c"
                        border.width: 1
                        border.color: Qt.rgba(0.39, 0.82, 1.0, 0.28)

                        Row {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: root.weatherModes[root.weatherIndex].icon + " " + root.weatherModes[root.weatherIndex].label
                                color: "#cdd6f4"
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            Text {
                                text: "•"
                                color: ThemeService.textMuted
                                font.pixelSize: 11
                            }

                            Text {
                                text: "Modo ahorro activo • Tareas en curso"
                                color: "#a6e3a1"
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.weatherIndex = (root.weatherIndex + 1) % root.weatherModes.length
                        }
                    }

                    // 3. WIDGET DE MÚSICA AOD (Sigue sonando y se controla aquí)
                    Rectangle {
                        width: parent.width
                        height: 76
                        radius: 18
                        color: "#cc10131c"
                        border.width: 1
                        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.14)
                        visible: root.activePlayer !== null

                        Row {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            Rectangle {
                                width: 52
                                height: 52
                                radius: 11
                                color: "#1d2230"
                                clip: true
                                anchors.verticalCenter: parent.verticalCenter

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    source: (root.activePlayer && root.activePlayer.trackArtUrl) ? root.activePlayer.trackArtUrl : ""
                                    visible: status === Image.Ready
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !root.activePlayer || !root.activePlayer.trackArtUrl
                                    text: "♫"
                                    color: ThemeService.accentCyan
                                    font.pixelSize: 22
                                }
                            }

                            Column {
                                width: parent.width - 178
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: (root.activePlayer && root.activePlayer.trackTitle) ? root.activePlayer.trackTitle : "Música"
                                    color: ThemeService.textPrimary
                                    font.family: ThemeService.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: (root.activePlayer && root.activePlayer.trackArtist) ? root.activePlayer.trackArtist : ""
                                    color: ThemeService.textSecondary
                                    font.family: ThemeService.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: "#1f2433"
                                    Text { anchors.centerIn: parent; text: "⏮"; color: ThemeService.textPrimary; font.pixelSize: 12 }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer) root.activePlayer.previous()
                                    }
                                }

                                Rectangle {
                                    width: 34; height: 34; radius: 17
                                    color: ThemeService.accentCyan
                                    Text {
                                        anchors.centerIn: parent
                                        text: (root.activePlayer && root.activePlayer.isPlaying) ? "⏸" : "▶"
                                        color: "#090d14"
                                        font.pixelSize: 13
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer) root.activePlayer.togglePlaying()
                                    }
                                }

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: "#1f2433"
                                    Text { anchors.centerIn: parent; text: "⏭"; color: ThemeService.textPrimary; font.pixelSize: 12 }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer) root.activePlayer.next()
                                    }
                                }
                            }
                        }
                    }

                    // 4. CAMPO DE CONTRASEÑA LIQUID GLASS PARA DESBLOQUEAR
                    Rectangle {
                        width: parent.width
                        height: 50
                        radius: 16
                        color: "#cc121622"
                        border.width: 1.4
                        border.color: root.errorMessage !== ""
                            ? "#f38ba8"
                            : Qt.rgba(0.39, 0.82, 1.0, passwordInput.activeFocus ? 0.65 : 0.25)

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 8
                            spacing: 10

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "🔒"
                                font.pixelSize: 14
                            }

                            TextInput {
                                id: passwordInput
                                width: parent.width - 74
                                anchors.verticalCenter: parent.verticalCenter
                                focus: true
                                echoMode: TextInput.Password
                                color: ThemeService.textPrimary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 14
                                clip: true
                                enabled: !root.authenticating

                                text: root.passwordBuffer
                                onTextChanged: {
                                    if (text !== root.passwordBuffer) {
                                        root.passwordBuffer = text;
                                        if (root.errorMessage !== "") root.errorMessage = "";
                                    }
                                }
                                Keys.onReturnPressed: root.submitPassword()
                                Keys.onEnterPressed: root.submitPassword()

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: passwordInput.text.length === 0
                                    text: root.authenticating ? "Verificando..." : "Contraseña para desbloquear..."
                                    color: ThemeService.textMuted
                                    font.family: ThemeService.fontFamily
                                    font.pixelSize: 13
                                }
                            }

                            Rectangle {
                                width: 34
                                height: 34
                                radius: 12
                                anchors.verticalCenter: parent.verticalCenter
                                color: ThemeService.accentCyan

                                Text {
                                    anchors.centerIn: parent
                                    text: "→"
                                    color: "#090d14"
                                    font.pixelSize: 16
                                    font.weight: Font.Black
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.submitPassword()
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.errorMessage !== ""
                        text: root.errorMessage
                        color: "#f38ba8"
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }
}
