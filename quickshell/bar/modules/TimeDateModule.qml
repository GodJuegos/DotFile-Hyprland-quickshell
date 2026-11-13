// ~/.config/quickshell/bar/modules/TimeDateModule.qml
// =============================================================================
// MÓDULO: Reloj Central + Centro de Notificaciones (TimeDateModule.qml)
// =============================================================================
// Propósito: Cápsula central Liquid Glass que muestra la hora arriba y la fecha
// (día, número y mes) justo debajo de la hora.
// - Al hacer clic: Abre/cierra el historial de notificaciones (`NotificationMenu.qml`).
// - Cuando llega una notificación nueva: Recibe la gota de agua animada con un
//   destello líquido cian y muestra el contador de notificaciones sin leer.
// =============================================================================
// CÓMO PERSONALIZAR COLORES Y TAMAÑOS:
// - `color` de la hora: `ThemeService.textPrimary` (blanco brillante).
// - `color` de los segundos: `ThemeService.accentCyan` (cian líquido).
// - `color` de la fecha (abajo): `ThemeService.textSecondary` (gris azulado).
// =============================================================================

import QtQuick
import "../../components"
import "../../services"

LiquidCapsule {
    id: root
    property bool isVertical: false
    accentGlowColor: ThemeService.accentCyan
    paddingH: isVertical ? 6 : 16
    paddingV: isVertical ? 10 : 3

    signal clickedClock()

    property real splashProgress: 0.0

    onClicked: root.clickedClock()

    Connections {
        target: NotificationService
        function onClockDropletLanded() {
            splashAnim.restart();
        }
    }

    SequentialAnimation {
        id: splashAnim
        NumberAnimation {
            target: root
            property: "splashProgress"
            from: 0.0
            to: 1.0
            duration: 420
            easing.type: Easing.OutCubic
        }
        PropertyAction {
            target: root
            property: "splashProgress"
            value: 0.0
        }
    }

    // Onda líquida cian cuando cae la gota de notificación sobre la hora
    Rectangle {
        anchors.centerIn: clockLoader
        width: clockLoader.width
        height: clockLoader.height
        scale: 0.45 + 0.55 * root.splashProgress
        radius: height * 0.5
        color: "transparent"
        border.width: 2.0
        border.color: ThemeService.accentCyan
        opacity: root.splashProgress > 0.01 ? (1.0 - root.splashProgress) * 0.85 : 0.0
        visible: root.splashProgress > 0.01
    }

    Loader {
        id: clockLoader
        anchors.centerIn: parent
        sourceComponent: root.isVertical ? verticalClock : horizontalClock
    }

    Component {
        id: horizontalClock
        Row {
            spacing: 8

            Column {
                spacing: 0
                anchors.verticalCenter: parent.verticalCenter

                // Fila superior: Hora + Segundos
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 3

                    Text {
                        text: DateTimeService.timeString
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.Black
                        color: ThemeService.textPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: ":" + DateTimeService.seconds
                        font.family: ThemeService.monoFont
                        font.pixelSize: 10
                        font.bold: true
                        color: ThemeService.accentCyan
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Fila inferior: Día y Mes debajo de la hora
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: DateTimeService.dateString
                    font.family: ThemeService.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: ThemeService.textSecondary
                }
            }

            // Gota / Contador de notificaciones nuevas (solo visible si hay notificaciones)
            Rectangle {
                visible: NotificationService.unreadCount > 0 || NotificationService.historyList.length > 0
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                width: badgeRow.implicitWidth + 10
                radius: 10
                color: NotificationService.unreadCount > 0
                    ? Qt.rgba(0.18, 0.77, 0.84, 0.28)
                    : Qt.rgba(1.0, 1.0, 1.0, 0.10)
                border.width: 1
                border.color: NotificationService.unreadCount > 0
                    ? ThemeService.accentCyan
                    : Qt.rgba(1.0, 1.0, 1.0, 0.22)

                Row {
                    id: badgeRow
                    anchors.centerIn: parent
                    spacing: 3

                    Text {
                        text: "💧"
                        font.pixelSize: 9
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: NotificationService.unreadCount > 0
                            ? String(NotificationService.unreadCount)
                            : String(NotificationService.historyList.length)
                        color: NotificationService.unreadCount > 0 ? ThemeService.accentCyan : ThemeService.textSecondary
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Black
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }

    Component {
        id: verticalClock
        Column {
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: DateTimeService.hours
                font.family: ThemeService.fontFamily
                font.pixelSize: 13
                font.weight: Font.Black
                color: ThemeService.textPrimary
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: DateTimeService.minutes
                font.family: ThemeService.fontFamily
                font.pixelSize: 13
                font.weight: Font.Black
                color: ThemeService.accentCyan
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 14
                height: 1
                color: "#40ffffff"
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: DateTimeService.dayNumber
                font.family: ThemeService.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: ThemeService.textSecondary
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: DateTimeService.monthShort
                font.family: ThemeService.fontFamily
                font.pixelSize: 9
                font.bold: true
                color: ThemeService.textMuted
            }
        }
    }
}
