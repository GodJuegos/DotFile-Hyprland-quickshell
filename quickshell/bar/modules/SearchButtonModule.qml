// ~/.config/quickshell/bar/modules/SearchButtonModule.qml
// Propósito: Botón de búsqueda (lupa) con efecto Liquid Glass.
// Abre/cierra el lanzador de aplicaciones al hacer clic.

import QtQuick
import "../../components"
import "../../services"

LiquidCapsule {
    id: root

    accentGlowColor: ThemeService.accentCyan

    signal clickedSearch()

    onClicked: root.clickedSearch()

    Row {
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "🔍"
            font.pixelSize: 13
        }
    }
}
