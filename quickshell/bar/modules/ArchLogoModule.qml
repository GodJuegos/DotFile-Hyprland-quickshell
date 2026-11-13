// ~/.config/quickshell/bar/modules/ArchLogoModule.qml
// Propósito: Botón en el extremo derecho de la barra con el logo de Arch Linux.
// Actualmente informativo / visual; listo para asociarle un dashboard o lanzador.

import QtQuick
import "../../components"
import "../../services"

LiquidCapsule {
    id: root

    property bool isVertical: false
    accentGlowColor: ThemeService.accentCyan

    signal clickedLogo()

    onClicked: root.clickedLogo()

    Row {
        spacing: 6
        anchors.centerIn: parent

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰣇"
            font.family: ThemeService.iconFont
            font.pixelSize: 18
            color: ThemeService.accentCyan
        }
    }
}
