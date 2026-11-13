// ~/.config/quickshell/bar/modules/HyprlandLogoModule.qml
// =============================================================================
// MÓDULO: Botón del Logo de Hyprland (HyprlandLogoModule.qml)
// =============================================================================
// Propósito: Botón en la barra superior con el logotipo de Hyprland dibujado
// vectorialmente en Canvas (sin depender de fuentes externas).
// Al hacer clic abre/cierra el Centro de Control Liquid Glass (`ControlCenterMenu.qml`).
// =============================================================================
// CÓMO CAMBIAR COLORES O TAMAÑO DEL LOGO:
// - `logoColor1` y `logoColor2`: Degradado cian/azul del logo de Hyprland.
// - `width` / `height` del `Canvas`: Tamaño del icono (por defecto 20x20 px).
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Desaparece el icono de Hyprland en el extremo izquierdo de la barra
//   superior, así que no podrás abrir el Centro de Control haciendo clic ahí
//   (solo quedaría disponible vía IPC `quickshell ipc call controlcenter toggle`).
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `HyprlandLogoModule 1.0 HyprlandLogoModule.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Donde se instancia `HyprlandLogoModule`
//    y se conecta su clic con `controlCenterMenu.toggle()`.
// 3. `~/.config/quickshell/bar/modules/ControlCenterMenu.qml`: Panel que abre este botón.
// =============================================================================

import QtQuick
import "../../components"
import "../../services"

LiquidCapsule {
    id: root

    signal openRequested()

    paddingH: isVertical ? 6 : 11
    paddingV: isVertical ? 10 : 6
    accentGlowColor: ThemeService.accentCyan

    property color logoColor1: "#5ac8fa"
    property color logoColor2: "#2ec4d6"

    onClicked: root.openRequested()

    Canvas {
        id: hyprCanvas
        width: 20
        height: 20
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var grad = ctx.createLinearGradient(0, 0, width, height);
            grad.addColorStop(0.0, root.logoColor1.toString());
            grad.addColorStop(1.0, root.logoColor2.toString());
            ctx.fillStyle = grad;

            // Ala izquierda estilizada del logo de Hyprland
            ctx.beginPath();
            ctx.moveTo(4.5, 2.0);
            ctx.quadraticCurveTo(2.0, 9.5, 3.8, 17.5);
            ctx.lineTo(6.8, 15.8);
            ctx.quadraticCurveTo(5.8, 11.2, 8.8, 10.6);
            ctx.lineTo(11.0, 10.2);
            ctx.lineTo(9.2, 7.6);
            ctx.quadraticCurveTo(6.5, 7.8, 7.2, 3.2);
            ctx.closePath();
            ctx.fill();

            // Ala derecha estilizada del logo de Hyprland
            ctx.beginPath();
            ctx.moveTo(15.5, 2.5);
            ctx.quadraticCurveTo(18.0, 10.5, 16.2, 18.0);
            ctx.lineTo(13.2, 16.5);
            ctx.quadraticCurveTo(14.2, 11.8, 11.2, 11.4);
            ctx.lineTo(9.0, 11.0);
            ctx.lineTo(10.8, 8.4);
            ctx.quadraticCurveTo(13.5, 8.6, 12.8, 3.6);
            ctx.closePath();
            ctx.fill();
        }
    }
}
