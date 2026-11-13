// ~/.config/quickshell/bar/modules/MiniMusicModule.qml
// =============================================================================
// MÓDULO: Mini Reproductor de Música Estilo Agua (MiniMusicModule.qml)
// =============================================================================
// Propósito: Cápsula compacta ubicada al lado de la hora en `Bar.qml`.
//   - Detecta automáticamente música activa vía MPRIS (`Quickshell.Services.Mpris`).
//   - Muestra barras de onda de agua animadas cuando la música está sonando,
//     el título de la canción y botón Play/Pause (`▶` / `⏸`).
//   - Al hacer clic en el título abre el Centro de Control para controles
//     completos (anterior/siguiente/volumen).
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Desaparece el mini reproductor junto a la hora en la barra superior.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `MiniMusicModule 1.0 MiniMusicModule.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Colocado dentro de `centerGroup` junto a `TimeDateModule`.
// =============================================================================

import QtQuick
import Quickshell.Services.Mpris
import "../../components"
import "../../services"

LiquidCapsule {
    id: root

    property bool isVertical: false
    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property bool hasTrack: player !== null && ((player.trackTitle && player.trackTitle !== "") || player.isPlaying)
    readonly property bool isPlaying: player !== null && player.playbackState === MprisPlaybackState.Playing

    signal openControlCenterRequested()

    visible: hasTrack && !isVertical
    activeHighlight: isPlaying
    accentGlowColor: ThemeService.accentCyan
    paddingH: 10
    paddingV: 6

    onClicked: {
        if (root.player && root.player.canTogglePlaying) {
            root.player.togglePlaying();
        }
    }
    onRightClicked: root.openControlCenterRequested()

    property real waveTick: 0.0
    Timer {
        interval: 60
        repeat: true
        running: root.visible && root.isPlaying
        onTriggered: {
            root.waveTick += 0.25;
            if (root.waveTick > Math.PI * 200) root.waveTick = 0;
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: 7

        // Ondas líquidas animadas cuando la música está tocando
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2.5

            Repeater {
                model: 4
                delegate: Rectangle {
                    required property int index
                    width: 3
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.isPlaying ? ThemeService.accentCyan : ThemeService.textMuted
                    height: root.isPlaying
                        ? 6 + Math.abs(Math.sin(root.waveTick + index * 1.15)) * 11
                        : 5
                }
            }
        }

        // Título de la canción actual
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.player && root.player.trackTitle ? root.player.trackTitle : "Música"
            color: ThemeService.textPrimary
            font.family: ThemeService.fontFamily
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
            width: Math.min(implicitWidth, 130)
        }

        // Indicador Play / Pause
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.isPlaying ? "⏸" : "▶"
            color: root.isPlaying ? ThemeService.accentCyan : ThemeService.textSecondary
            font.pixelSize: 11
        }
    }
}
