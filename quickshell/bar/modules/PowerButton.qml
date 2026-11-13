// ~/.config/quickshell/bar/modules/PowerButton.qml
// Propósito: Botón de apagado en el extremo derecho de la barra.
// Al hacer clic abre/cierra el PowerMenu con efecto de agua y rayos.

import QtQuick
import "../../components"
import "../../services"

LiquidCapsule {
    id: root

    accentGlowColor: "#c978ff"

    // Señal emitida al hacer clic para abrir/cerrar el PowerMenu
    signal openRequested()

    onClicked: root.openRequested()

    Row {
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "⏻"
            font.family: ConfigService.fontFamily
            font.pixelSize: 15
            font.weight: Font.Bold
            color: "#e87898"
        }
    }
}
