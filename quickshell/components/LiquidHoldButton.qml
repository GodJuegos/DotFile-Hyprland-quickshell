// ~/.config/quickshell/components/LiquidHoldButton.qml
// =============================================================================
// COMPONENTE REUTILIZABLE (HOOK DE BOTÓN DE AGUA): LiquidHoldButton
// Propósito: Botón con animación de llenado de agua tipo "Scan" (de la imagen 2)
// o de confirmación para Apagar/Reiniciar/Suspender.
// =============================================================================
// CÓMO USARLO EN CUALQUIER PARTE DE TU SHELL:
//   LiquidHoldButton {
//       label: "Scan"                   // (o labelText: "Scan")
//       icon: "󰂰"                       // (o iconText: "󰂰")
//       liquidColor: "#d084ff"          // Color rosa/lila del agua (o waveColor)
//       orientation: "horizontal"       // "horizontal" (tipo Scan) o "vertical"
//       holdDuration: 850               // Tiempo de llenado en ms
//       holdToConfirm: false            // true = mantener presionado, false = clic o mantener llena al 100%
//       onConfirmed: { ... }            // (o onTriggered: { ... }) Acción al llegar al 100%
//   }
// =============================================================================

import QtQuick
import QtQuick.Layouts
import "../services"

Rectangle {
    id: root

    // Propiedades principales + alias compatibles para facilidad de uso
    property string icon: ""
    property alias iconText: root.icon

    property string label: ""
    property alias labelText: root.label

    property string subtitle: ""
    property alias subText: root.subtitle

    property color liquidColor: "#d084ff" // Color rosa/lila por defecto como en la imagen
    property alias waveColor: root.liquidColor
    property color waveBackColor: "#9548cc"

    property color iconColor: liquidColor
    property color textColor: ThemeService.textPrimary
    property string orientation: "horizontal" // "horizontal" o "vertical"
    property int holdDuration: 850
    property alias cornerRadius: root.radius

    // true = debes mantener presionado hasta el 100% (si sueltas antes, el agua regresa y no ejecuta)
    // false = con un solo clic se llena hasta el 100% y ejecuta
    property bool holdToConfirm: true

    signal confirmed()
    signal triggered()

    implicitWidth: 140
    implicitHeight: 44
    radius: 12

    // Fondo oscuro translúcido del botón (igual que las cápsulas satélites de la imagen)
    color: btnMouse.containsMouse ? "#232533" : "#1a1c26"
    border.color: (water.fillLevel > 0.02 || btnMouse.containsMouse)
        ? Qt.rgba(root.liquidColor.r, root.liquidColor.g, root.liquidColor.b, 0.65)
        : Qt.rgba(1.0, 1.0, 1.0, 0.10)
    border.width: 1.2
    clip: true

    scale: btnMouse.pressed ? 0.97 : (btnMouse.containsMouse ? 1.02 : 1.0)
    Behavior on scale {
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    function resetWater() {
        resetAfterConfirm.stop();
        water.stopAndReset();
    }

    // Hook de llenado de agua interno
    WaterFill {
        id: water
        anchors.fill: parent
        cornerRadius: root.radius
        orientation: root.orientation
        waveColor: root.liquidColor
        liquidOpacity: 0.92
        waveAmplitude: 4.5
        animDuration: root.holdDuration

        onFillCompleted: {
            root.confirmed();
            root.triggered();
            resetAfterConfirm.restart();
        }
    }

    Timer {
        id: resetAfterConfirm
        interval: 260
        repeat: false
        onTriggered: {
            water.stopAndReset();
        }
    }

    // Contenido del botón (icono + texto)
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8
        z: 2

        Text {
            visible: root.icon !== ""
            text: root.icon
            font.family: ConfigService.fontFamily
            font.pixelSize: 15
            // Cuando el agua pasa por encima, el icono toma contraste oscuro como en la imagen "Scan"
            color: water.fillLevel > 0.28 ? "#14131d" : root.iconColor
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                text: root.label
                font.family: ConfigService.fontFamily
                font.pixelSize: 12
                font.bold: true
                color: water.fillLevel > 0.45 ? "#14131d" : root.textColor
                elide: Text.ElideRight
                Layout.fillWidth: true
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            Text {
                visible: root.subtitle !== ""
                text: root.subtitle
                font.family: ConfigService.fontFamily
                font.pixelSize: 10
                color: water.fillLevel > 0.45 ? "#252535" : "#9399b2"
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }

    MouseArea {
        id: btnMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onPressed: {
            // Al presionar o mantener presionado, el agua empieza a llenarse inmediatamente con ola
            resetAfterConfirm.stop();
            if (water.fillLevel < 0.06) {
                water.fillLevel = 0.06;
            }
            water.animateTo(1.0, root.holdDuration);
        }

        onReleased: {
            // Si holdToConfirm es true y suelta antes de terminar, vacía el agua sin ejecutar
            if (root.holdToConfirm && water.fillLevel < 0.98) {
                water.stopAndReset();
            }
        }

        onExited: {
            // Si el puntero sale del botón mientras mantiene presionado sin llegar al 100%, regresa el agua
            if (pressed && root.holdToConfirm && water.fillLevel < 0.98) {
                water.stopAndReset();
            }
        }

        onCanceled: {
            if (root.holdToConfirm) {
                water.stopAndReset();
            }
        }
    }
}
