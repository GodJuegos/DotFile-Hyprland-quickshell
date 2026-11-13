// ~/.config/quickshell/bar/modules/WallpaperSelector.qml
// =============================================================================
// MÓDULO: Selector Carrusel de Fondos + Filtro Estático/Animado + Carpeta (WallpaperSelector.qml)
// =============================================================================
// Propósito: Carrusel central en paralelogramos para elegir fondos de pantalla:
//   - Botón superior para filtrar en la misma carpeta:
//       * `🖼️ Estáticos` (.jpg, .jpeg, .png, .webp) -> Modo óptimo (0% CPU).
//       * `🎬 Animados` (.mp4, .mkv, .webm, .mov, .gif) -> Video en bucle.
//   - Botón `📁 Carpeta` para cambiar la ruta donde se buscan los fondos.
//   - Navegación: Flechas ← / →, rueda del ratón o clic en tarjetas laterales.
//   - Aplicar: Clic en tarjeta central o `Enter`.
//   - Atajo: `SUPER + W` (en `keybinds.lua`).
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Deja de abrirse el selector visual de fondos con `SUPER + W` o IPC
//   `quickshell ipc call wallpaper toggle`.
// - `Bar.qml` fallará al iniciar Quickshell si aún instancia `WallpaperSelector`.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `WallpaperSelector 1.0 WallpaperSelector.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Instancia `WallpaperSelector` e `IpcHandler { target: "wallpaper" }`.
// 3. `~/.config/hypr/config/keybinds.lua`: Atajo `SUPER + W` -> `quickshell ipc call wallpaper toggle`.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

PanelWindow {
    id: root

    property bool isOpen: false
    property int currentIndex: 0
    property bool showVideoOpts: false

    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-wallpaper-selector"
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    function open() {
        WallpaperService.refreshWallpapers();
        syncIndexToCurrent();
        root.isOpen = true;
        keyHandler.forceActiveFocus();
    }

    function syncIndexToCurrent() {
        var list = WallpaperService.wallpapers;
        var idx = list.indexOf(WallpaperService.currentWallpaper);
        root.currentIndex = (idx >= 0) ? idx : 0;
    }

    function close() {
        root.isOpen = false;
    }

    function toggle() {
        if (root.isOpen) close();
        else open();
    }

    function openNativeFolderPicker() {
        if (dirPickerProc.running) return;
        root.isOpen = false;
        dirPickerProc.startDir = WallpaperService.wallpaperDir + "/";
        dirPickerProc.running = true;
    }

    // Selector gráfico nativo GTK (estilo Nemo) usando `yad --file --directory`
    Process {
        id: dirPickerProc
        property string startDir: ""
        command: [
            "yad", "--file", "--directory",
            "--title=Seleccionar carpeta de fondos",
            "--width=820", "--height=540",
            "--filename=" + dirPickerProc.startDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var chosen = this.text.trim();
                if (chosen !== "") {
                    WallpaperService.setWallpaperDir(chosen);
                    root.currentIndex = 0;
                }
                root.open();
            }
        }
    }

    function step(delta) {
        var count = WallpaperService.wallpapers.length;
        if (count === 0) return;
        root.currentIndex = (root.currentIndex + delta + count) % count;
    }

    function applySelected() {
        var list = WallpaperService.wallpapers;
        if (list.length === 0) return;
        var chosen = list[root.currentIndex];
        WallpaperService.applyWallpaper(chosen);
        root.close();
    }

    // Fondo atenuado; clic fuera para cerrar
    Rectangle {
        anchors.fill: parent
        color: "#66080b12"
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
            onWheel: (wheel) => {
                if (wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0) root.step(-1);
                else root.step(1);
            }
        }
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: root.isOpen

        Keys.onLeftPressed: root.step(-1)
        Keys.onRightPressed: root.step(1)
        Keys.onReturnPressed: root.applySelected()
        Keys.onEnterPressed: root.applySelected()
        Keys.onEscapePressed: root.close()

        // Barra superior de controles: Filtro Estáticos / Animados + Botón Carpeta
        Row {
            id: topControls
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: carouselArea.top
            anchors.bottomMargin: 16
            spacing: 10

            // Filtro: Imágenes estáticas vs Videos animados
            Rectangle {
                height: 36
                width: filterRow.implicitWidth + 12
                radius: 18
                color: "#cc101420"
                border.width: 1
                border.color: "#44ffffff"

                Row {
                    id: filterRow
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        height: 28
                        width: imgBtnText.implicitWidth + 20
                        radius: 14
                        color: WallpaperService.filterMode === "images" ? ThemeService.accentCyan : "transparent"
                        Text {
                            id: imgBtnText
                            anchors.centerIn: parent
                            text: "🖼️ Estáticos (" + WallpaperService.imageWallpapers.length + ")"
                            color: WallpaperService.filterMode === "images" ? "#0b0e17" : ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 12
                            font.bold: WallpaperService.filterMode === "images"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                WallpaperService.setFilterMode("images");
                                root.currentIndex = 0;
                            }
                        }
                    }

                    Rectangle {
                        height: 28
                        width: vidBtnText.implicitWidth + 20
                        radius: 14
                        color: WallpaperService.filterMode === "videos" ? ThemeService.accentCyan : "transparent"
                        Text {
                            id: vidBtnText
                            anchors.centerIn: parent
                            text: "🎬 Animados (" + WallpaperService.videoWallpapers.length + ")"
                            color: WallpaperService.filterMode === "videos" ? "#0b0e17" : ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 12
                            font.bold: WallpaperService.filterMode === "videos"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                WallpaperService.setFilterMode("videos");
                                root.currentIndex = 0;
                            }
                        }
                    }
                }
            }

            // Botón cambiar carpeta (abre selector gráfico GTK estilo Nemo)
            Rectangle {
                height: 36
                width: dirBtnText.implicitWidth + 24
                radius: 18
                color: "#cc101420"
                border.width: 1
                border.color: "#44ffffff"

                Text {
                    id: dirBtnText
                    anchors.centerIn: parent
                    text: "📁 " + WallpaperService.wallpaperDir.replace(WallpaperService.homeDir, "~") + "  ▾"
                    color: ThemeService.textPrimary
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 12
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openNativeFolderPicker()
                }
            }

            // Botón Opciones Avanzadas de Video (Optimización RAM)
            Rectangle {
                height: 36
                width: optBtnText.implicitWidth + 24
                radius: 18
                color: root.showVideoOpts ? ThemeService.accentCyan : "#cc101420"
                border.width: 1
                border.color: "#44ffffff"

                Text {
                    id: optBtnText
                    anchors.centerIn: parent
                    text: "⚙ Opciones Video"
                    color: root.showVideoOpts ? "#0b0e17" : ThemeService.textPrimary
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 12
                    font.bold: root.showVideoOpts
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showVideoOpts = !root.showVideoOpts
                }
            }
        }

        // Panel Opciones Avanzadas de Video (Calidad Eco vs Original + Auto-pausa)
        Rectangle {
            visible: root.showVideoOpts
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: topControls.top
            anchors.bottomMargin: 10
            width: 470
            height: 112
            radius: 16
            color: "#e6121624"
            border.width: 1
            border.color: ThemeService.accentCyan
            z: 200

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Fila 1: Calidad / Optimización de video
                Row {
                    width: parent.width
                    spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Video:"
                        color: ThemeService.textSecondary
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        width: 58
                    }
                    Rectangle {
                        height: 28
                        width: ecoTxt.implicitWidth + 18
                        radius: 14
                        color: WallpaperService.videoQualityMode === "eco" ? ThemeService.accentCyan : "#22ffffff"
                        Text {
                            id: ecoTxt
                            anchors.centerIn: parent
                            text: "🌿 Eco 720p30 (Ahorra RAM)"
                            color: WallpaperService.videoQualityMode === "eco" ? "#0b0e17" : ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 11
                            font.bold: WallpaperService.videoQualityMode === "eco"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperService.setVideoQualityMode("eco")
                        }
                    }
                    Rectangle {
                        height: 28
                        width: normTxt.implicitWidth + 18
                        radius: 14
                        color: WallpaperService.videoQualityMode === "normal" ? ThemeService.accentCyan : "#22ffffff"
                        Text {
                            id: normTxt
                            anchors.centerIn: parent
                            text: "✨ Original (RAM de sobra)"
                            color: WallpaperService.videoQualityMode === "normal" ? "#0b0e17" : ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 11
                            font.bold: WallpaperService.videoQualityMode === "normal"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperService.setVideoQualityMode("normal")
                        }
                    }
                }

                // Fila 2: Auto-pausa con ventanas en pantalla completa
                Row {
                    width: parent.width
                    spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Auto-pausa en pantalla completa / maximizada:"
                        color: ThemeService.textSecondary
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 12
                    }
                    Rectangle {
                        height: 26
                        width: apTxt.implicitWidth + 18
                        radius: 13
                        color: WallpaperService.autoPauseVideo ? ThemeService.accentGreen : "#33ffffff"
                        Text {
                            id: apTxt
                            anchors.centerIn: parent
                            text: WallpaperService.autoPauseVideo ? "Activado" : "Desactivado"
                            color: WallpaperService.autoPauseVideo ? "#0b0e17" : ThemeService.textPrimary
                            font.family: ThemeService.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperService.setAutoPauseVideo(!WallpaperService.autoPauseVideo)
                        }
                    }
                }

                Text {
                    text: "Consejo: Con fondos estáticos (.jpg/.png) el reproductor de video se descarga por completo."
                    color: ThemeService.textMuted
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 10
                }
            }
        }

        // Carrusel horizontal centrado con tarjetas en paralelogramo
        Item {
            id: carouselArea
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.92, 1200)
            height: 330

            Text {
                anchors.centerIn: parent
                visible: WallpaperService.wallpapers.length === 0
                color: ThemeService.textSecondary
                font.family: ThemeService.fontFamily
                font.pixelSize: 15
                text: WallpaperService.filterMode === "videos"
                    ? "No hay videos (.mp4/.mkv/.webm/.mov/.gif) en esta carpeta"
                    : "No hay imágenes (.jpg/.jpeg/.png/.webp) en esta carpeta"
            }

            Repeater {
                model: WallpaperService.wallpapers

                delegate: Item {
                    id: cardWrapper
                    required property string modelData
                    required property int index

                    readonly property int count: WallpaperService.wallpapers.length
                    readonly property int rawOffset: {
                        var d = index - root.currentIndex;
                        if (count > 3) {
                            if (d > count / 2) d -= count;
                            if (d < -count / 2) d += count;
                        }
                        return d;
                    }
                    readonly property bool isCenter: rawOffset === 0
                    readonly property bool inWindow: Math.abs(rawOffset) <= 2
                    readonly property bool isVid: WallpaperService.isVideoFile(modelData)
                    readonly property string thumbPath: isVid ? (WallpaperService.videoThumbs[modelData] || "") : modelData

                    visible: inWindow
                    width: 340
                    height: 230

                    x: carouselArea.width / 2 - width / 2 + rawOffset * 255
                    y: carouselArea.height / 2 - height / 2
                    z: 100 - Math.abs(rawOffset)
                    scale: isCenter ? 1.18 : (Math.abs(rawOffset) === 1 ? 0.84 : 0.68)
                    opacity: isCenter ? 1.0 : (Math.abs(rawOffset) === 1 ? 0.72 : 0.40)

                    Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            1.0, -0.25, 0.0, 0.0,
                            0.0,  1.0,  0.0, 0.0,
                            0.0,  0.0,  1.0, 0.0,
                            0.0,  0.0,  0.0, 1.0
                        )
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "#141824"
                        border.width: cardWrapper.isCenter ? 2.5 : 1.0
                        border.color: cardWrapper.isCenter ? ThemeService.accentCyan : "#44ffffff"
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: cardWrapper.isCenter ? 2 : 0
                            source: cardWrapper.thumbPath !== "" ? ("file://" + cardWrapper.thumbPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 520
                            sourceSize.height: 340
                        }

                        // Etiqueta sutil cuando es video animado
                        Rectangle {
                            visible: cardWrapper.isVid
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 10
                            width: 64
                            height: 22
                            radius: 6
                            color: "#b3000000"
                            Text {
                                anchors.centerIn: parent
                                text: "▶ VIDEO"
                                color: "#ffffff"
                                font.family: ThemeService.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: "#000000"
                            opacity: cardWrapper.isCenter ? 0.0 : 0.35
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (cardWrapper.isCenter) {
                                root.applySelected();
                            } else {
                                root.currentIndex = cardWrapper.index;
                            }
                        }
                    }
                }
            }
        }

        // Nombre del archivo actual y ayuda rápida abajo del carrusel
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: carouselArea.bottom
            anchors.topMargin: 18
            width: hintText.implicitWidth + 32
            height: 36
            radius: 18
            color: "#b3101420"
            border.width: 1
            border.color: "#44ffffff"

            Text {
                id: hintText
                anchors.centerIn: parent
                color: ThemeService.textPrimary
                font.family: ThemeService.fontFamily
                font.pixelSize: 13
                text: {
                    var list = WallpaperService.wallpapers;
                    if (list.length === 0) return "Cambia de pestaña o elige otra carpeta arriba";
                    var p = list[root.currentIndex] || "";
                    var name = p.split("/").pop();
                    return (WallpaperService.filterMode === "videos" ? "🎬  " : "🌊  ")
                        + name + "   •   ←/→ Elegir   •   Enter Aplicar   •   Esc Cerrar";
                }
            }
        }
    }
}
