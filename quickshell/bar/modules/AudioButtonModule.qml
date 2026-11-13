// ~/.config/quickshell/bar/modules/AudioButtonModule.qml
// =============================================================================
// MÓDULO: Botón de Sonido en la Barra Superior (AudioButtonModule.qml)
// =============================================================================
// Propósito: Cápsula de cristal en la barra superior (al lado del botón de
// apagado) que muestra el icono de volumen actual y el porcentaje.
// - Clic izquierdo: Abre/cierra el panel desplegable de Audio (`AudioMenu.qml`).
// - Clic derecho o central: Silencia / reactiva el audio (Mute toggle).
// - Rueda del ratón (Scroll): Sube o baja el volumen de 5% en 5%.
// =============================================================================

import QtQuick
import Quickshell.Services.Pipewire
import "../../services"
import "../../components"

LiquidCapsule {
    id: root

    signal openRequested()

    paddingH: isVertical ? 6 : 12
    paddingV: isVertical ? 10 : 6
    accentGlowColor: "#2ec4d6"
    tintColor: Qt.rgba(0.12, 0.22, 0.26, 0.28)

    property var defaultSink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: [root.defaultSink]
    }

    readonly property bool isMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    readonly property int volumePercent: (defaultSink && defaultSink.audio && !isNaN(defaultSink.audio.volume))
        ? Math.round(defaultSink.audio.volume * 100)
        : 0

    readonly property string volumeIcon: {
        if (isMuted || volumePercent === 0) return "✕";
        if (volumePercent < 40) return "◁";
        return "◈";
    }

    onClicked: root.openRequested()

    onMiddleClicked: {
        if (defaultSink && defaultSink.audio) {
            defaultSink.audio.muted = !defaultSink.audio.muted;
        }
    }

    onRightClicked: {
        if (defaultSink && defaultSink.audio) {
            defaultSink.audio.muted = !defaultSink.audio.muted;
        }
    }

    onWheelScrolled: wheel => {
        if (defaultSink && defaultSink.audio) {
            var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
            var nextVol = Math.max(0.0, Math.min(1.5, defaultSink.audio.volume + delta));
            defaultSink.audio.volume = nextVol;
        }
    }

    Loader {
        sourceComponent: root.isVertical ? verticalAudio : horizontalAudio
    }

    Component {
        id: horizontalAudio
        Row {
            spacing: 6

            Text {
                text: root.volumeIcon
                color: root.isMuted ? "#f38ba8" : "#2ec4d6"
                font.family: ThemeService.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: root.isMuted ? "Mute" : (root.volumePercent + "%")
                color: ThemeService.textPrimary
                font.family: ThemeService.fontFamily
                font.pixelSize: 12
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    Component {
        id: verticalAudio
        Column {
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.volumeIcon
                color: root.isMuted ? "#f38ba8" : "#2ec4d6"
                font.family: ThemeService.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.volumePercent + "%"
                color: ThemeService.textPrimary
                font.family: ThemeService.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
            }
        }
    }
}
