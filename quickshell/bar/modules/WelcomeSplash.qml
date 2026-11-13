// ~/.config/quickshell/bar/modules/WelcomeSplash.qml
// =============================================================================
// MÓDULO: Pantalla de Bienvenida con Video al Entrar a Hyprland (WelcomeSplash.qml)
// =============================================================================
// CÓMO FUNCIONA:
// 1. DETECCIÓN ÚNICA POR SESIÓN: Al arrancar Quickshell, `startupCheckProc`
//    revisa si existe el archivo marca `$XDG_RUNTIME_DIR/qs-welcome-<instancia>.done`.
//    - Si NO existe (primera vez que entras a Hyprland): lo crea e inicia la bienvenida.
//    - Si SÍ existe (recarga en vivo de Quickshell): se omite para no interrumpirte.
// 2. CARGA EN PARALELO: Mientras `WelcomeSplash` cubre la pantalla en `WlrLayer.Overlay`,
//    el resto de `Bar.qml` (fondo, barra, servicios, tema) sigue cargándose debajo.
// 3. REPRODUCCIÓN BAJO DEMANDA: El `Loader` solo instancia `MediaPlayer` mientras
//    `root.active` es true; al terminar el video (o al omitir), se destruye para
//    liberar toda la RAM de video.
// 4. PRUEBA MANUAL: Puedes volver a mostrarlo cuando quieras con:
//    `quickshell ipc call welcome show`
// =============================================================================

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    id: root

    property bool active: false
    property bool closing: false
    property real splashOpacity: 0.0
    property real cardProgress: 0.0
    property real loadProgress: 0.0
    property string statusText: "Inicializando entorno Hyprland..."
    property string rawUser: Quickshell.env("USER") || "Usuario"
    property string displayName: rawUser

    // Inicia la secuencia: activa el overlay, lanza animaciones de entrada,
    // reinicia la barra de progreso y consulta el nombre real del usuario.
    function startWelcome() {
        if (root.active) return;
        root.closing = false;
        root.splashOpacity = 0.0;
        root.cardProgress = 0.0;
        root.loadProgress = 0.08;
        root.statusText = "Inicializando entorno Hyprland...";
        root.active = true;

        fadeInAnim.restart();
        cardInAnim.restart();
        loadProgressAnim.restart();
        statusStepTimer.step = 0;
        statusStepTimer.restart();
        safetyTimeoutTimer.restart();
        userInfoProc.running = true;
    }

    // Finaliza la bienvenida con desvanecimiento suave; al terminar `fadeOutAnim`,
    // `root.active` pasa a false y el Loader destruye el reproductor de video.
    function finishWelcome() {
        if (!root.active || root.closing) return;
        root.closing = true;
        safetyTimeoutTimer.stop();
        statusStepTimer.stop();
        root.loadProgress = 1.0;
        root.statusText = "¡Todo listo!";
        fadeOutAnim.restart();
    }

    // Verifica si ya se mostró en esta sesión de Hyprland
    Process {
        id: startupCheckProc
        command: [
            "bash", "-c",
            "STAMP=\"${XDG_RUNTIME_DIR:-/tmp}/qs-welcome-${HYPRLAND_INSTANCE_SIGNATURE:-default}.done\"; " +
            "if [ ! -f \"$STAMP\" ]; then touch \"$STAMP\"; echo SHOW; else echo SKIP; fi"
        ]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data.trim() === "SHOW") {
                    root.startWelcome();
                }
            }
        }
    }

    // Obtiene el nombre completo del usuario si existe en /etc/passwd, si no usa $USER
    Process {
        id: userInfoProc
        command: [
            "bash", "-c",
            "FULL=$(getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1); " +
            "if [ -n \"$FULL\" ]; then echo \"$FULL\"; else echo \"$USER\"; fi"
        ]
        stdout: SplitParser {
            onRead: data => {
                var trimmed = data.trim();
                if (trimmed !== "") {
                    root.displayName = trimmed;
                }
            }
        }
    }

    Component.onCompleted: {
        userInfoProc.running = true;
    }

    NumberAnimation {
        id: fadeInAnim
        target: root
        property: "splashOpacity"
        from: 0.0
        to: 1.0
        duration: 500
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: cardInAnim
        target: root
        property: "cardProgress"
        from: 0.0
        to: 1.0
        duration: 750
        easing.type: Easing.OutBack
        easing.overshoot: 0.6
    }

    NumberAnimation {
        id: loadProgressAnim
        target: root
        property: "loadProgress"
        from: 0.08
        to: 1.0
        duration: 9200
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: fadeOutAnim
        target: root
        property: "splashOpacity"
        from: 1.0
        to: 0.0
        duration: 700
        easing.type: Easing.OutCubic
        onFinished: {
            root.active = false;
            root.closing = false;
        }
    }

    Timer {
        id: statusStepTimer
        property int step: 0
        interval: 2200
        repeat: true
        onTriggered: {
            step += 1;
            if (step === 1) {
                root.statusText = "Cargando configuraciones y tema Liquid Glass...";
            } else if (step === 2) {
                root.statusText = "Preparando fondo de pantalla y módulos...";
            } else if (step === 3) {
                root.statusText = "Sincronizando barra y servicios...";
            } else {
                root.statusText = "¡Todo listo!";
                stop();
            }
        }
    }

    // Respaldo de seguridad por si el video tarda o falla al decodificar
    Timer {
        id: safetyTimeoutTimer
        interval: 11500
        repeat: false
        onTriggered: root.finishWelcome()
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: welcomeWin
            required property var modelData
            readonly property bool isPrimary: Quickshell.screens.length > 0 && modelData === Quickshell.screens[0]

            screen: modelData
            visible: root.active
            color: "#05070d"

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-welcome"
            WlrLayershell.keyboardFocus: root.active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                anchors.fill: parent
                opacity: root.splashOpacity
                focus: root.active

                Keys.onEscapePressed: root.finishWelcome()
                Keys.onSpacePressed: root.finishWelcome()
                Keys.onReturnPressed: root.finishWelcome()

                // Reproductor de video cargado bajo demanda para liberar RAM al terminar
                Loader {
                    id: videoLoader
                    anchors.fill: parent
                    active: root.active

                    sourceComponent: Item {
                        anchors.fill: parent

                        MediaPlayer {
                            id: welcomePlayer
                            source: Qt.resolvedUrl("../../assets/videos/welcome.mp4")
                            audioOutput: AudioOutput {
                                muted: !welcomeWin.isPrimary
                                volume: 0.45
                            }
                            videoOutput: welcomeVideoOut

                            Component.onCompleted: play()

                            onMediaStatusChanged: {
                                if (mediaStatus === MediaPlayer.EndOfMedia && welcomeWin.isPrimary) {
                                    root.finishWelcome();
                                } else if (mediaStatus === MediaPlayer.InvalidMedia && welcomeWin.isPrimary) {
                                    root.finishWelcome();
                                }
                            }

                            onErrorOccurred: (error, errorString) => {
                                console.warn("WelcomeSplash video error:", errorString);
                                if (welcomeWin.isPrimary) {
                                    root.finishWelcome();
                                }
                            }
                        }

                        VideoOutput {
                            id: welcomeVideoOut
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                        }
                    }
                }

                // Viñeta sutil para garantizar legibilidad del saludo sobre el video
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#55070912" }
                        GradientStop { position: 0.45; color: "#78080b16" }
                        GradientStop { position: 1.0; color: "#b5060810" }
                    }
                }

                // Tarjeta central Liquid Glass con "Bienvenido" + nombre de usuario
                Rectangle {
                    id: welcomeCard
                    anchors.centerIn: parent
                    width: Math.min(parent.width * 0.82, 460)
                    height: 252
                    radius: 28
                    color: Qt.rgba(0.06, 0.08, 0.14, 0.56)
                    border.width: 1.3
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.20)
                    scale: 0.90 + 0.10 * root.cardProgress
                    opacity: Math.min(1.0, root.cardProgress * 1.25)

                    // Reflejo superior tipo cristal
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 36
                        anchors.rightMargin: 36
                        height: 1.5
                        opacity: 0.65
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: "#ffffff" }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 56
                        spacing: 12

                        // Avatar circular con inicial del usuario
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 66
                            height: 66
                            radius: 33
                            color: Qt.rgba(ThemeService.accentCyan.r, ThemeService.accentCyan.g, ThemeService.accentCyan.b, 0.16)
                            border.width: 1.6
                            border.color: Qt.rgba(ThemeService.accentCyan.r, ThemeService.accentCyan.g, ThemeService.accentCyan.b, 0.65)

                            Text {
                                anchors.centerIn: parent
                                text: root.displayName.length > 0 ? root.displayName.charAt(0).toUpperCase() : "U"
                                color: "#ffffff"
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 28
                                font.weight: Font.Bold
                            }
                        }

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Bienvenido"
                                color: ThemeService.textSecondary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 16
                                font.weight: Font.Medium
                                font.letterSpacing: 1.2
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.displayName
                                color: "#ffffff"
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 30
                                font.weight: Font.Bold
                            }
                        }

                        // Barra de progreso mientras cargan las configuraciones
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            spacing: 7

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.min(parent.width, 280)
                                height: 5
                                radius: 2.5
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.14)
                                clip: true

                                Rectangle {
                                    height: parent.height
                                    width: parent.width * Math.max(0.05, Math.min(1.0, root.loadProgress))
                                    radius: 2.5
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: ThemeService.accentCyan }
                                        GradientStop { position: 1.0; color: ThemeService.accentPurple }
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.statusText
                                color: ThemeService.textSecondary
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 12
                            }
                        }
                    }
                }

                // Indicación discreta para omitir
                Text {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 28
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Haz clic o presiona Esc para continuar"
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.finishWelcome()
                }
            }
        }
    }
}
