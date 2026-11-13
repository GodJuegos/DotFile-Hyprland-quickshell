// ~/.config/quickshell/bar/modules/WindowListModule.qml
// =============================================================================
// MÓDULO: Barra de Aplicaciones Agrupadas (WindowListModule.qml)
// =============================================================================
// Propósito: Agrupa las ventanas abiertas del mismo programa (ej. 3 Kitty o
// 2 Vivaldi) en UNA sola tarjeta/cápsula con su contador (`2`, `3`...).
// =============================================================================
// INTERACCIÓN:
//   - Clic izquierdo (1 ventana):
//       * Si está activa  -> Minimiza de forma segura (la mueve a
//         `special:minimized` para que las demás ventanas se recorran, sin
//         colgar apps Electron como Antigravity).
//       * Si está inactiva o minimizada -> La enfoca y restaura.
//   - Clic izquierdo (varias ventanas del mismo programa):
//       * Rota el foco entre las ventanas abiertas de ese programa.
//   - Clic derecho (en cualquier icono):
//       * Abre `WindowGroupMenu.qml` mostrando todas las ventanas recientes de
//         esa app con su título y botones individuales (_, □, ⊡, ✕).
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Desaparece la lista de iconos de aplicaciones abiertas en la barra superior
//   y no podrás restaurar con un clic las ventanas enviadas a `special:minimized`
//   (tendrías que usar `SUPER + SHIFT + N`).
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `WindowListModule 1.0 WindowListModule.qml`.
// 2. `~/.config/quickshell/bar/Bar.qml`: Donde se coloca `WindowListModule { groupMenu: windowGroupMenu }`.
// 3. `~/.config/quickshell/bar/modules/WindowGroupMenu.qml`: Menú que se abre al
//    hacer clic derecho en las cápsulas de este módulo.
// 4. `~/.config/hypr/config/window_controls.lua`: Usa el mismo workspace oculto
//    `special:minimized` y restaura al workspace previo de cada ventana.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../components"
import "../../services"

Row {
    id: root

    property bool isVertical: false
    spacing: 6

    signal openGroupMenuRequested(var groupData, real globalX)

    function getAppIcon(appId) {
        if (!appId) return "";
        const entry = DesktopEntries.heuristicLookup(appId);
        if (entry && entry.icon) {
            const fromEntry = Quickshell.iconPath(entry.icon, true);
            if (fromEntry && fromEntry.length > 0) return fromEntry;
        }
        const direct = Quickshell.iconPath(appId.toLowerCase(), true);
        if (direct && direct.length > 0) return direct;
        return Quickshell.iconPath("application-x-executable", true) || "";
    }

    // Lista agrupada por appId (reactiva ante cambios en ToplevelManager.toplevels)
    readonly property var groupedApps: {
        var list = ToplevelManager.toplevels.values;
        var map = {};
        var order = [];

        for (var i = 0; i < list.length; i++) {
            var w = list[i];
            if (!w || !w.appId || w.appId === "" || w.appId.indexOf("quickshell") !== -1) continue;

            var key = w.appId.toLowerCase().trim();
            if (!map[key]) {
                map[key] = {
                    key: key,
                    displayName: w.appId,
                    iconSource: root.getAppIcon(w.appId),
                    hasActive: false,
                    windows: []
                };
                order.push(map[key]);
            }
            map[key].windows.push(w);
            if (w.activated) {
                map[key].hasActive = true;
            }
        }
        return order;
    }

    Repeater {
        model: root.groupedApps

        delegate: LiquidCapsule {
            id: winCapsule
            required property var modelData

            isVertical: root.isVertical
            paddingH: 7
            paddingV: 7

            activeHighlight: modelData.hasActive
            accentGlowColor: modelData.hasActive ? ThemeService.accentCyan : ThemeService.textSecondary

            onClicked: {
                var wins = modelData.windows;
                if (!wins || wins.length === 0) return;

                if (wins.length === 1) {
                    var w = wins[0];
                    if (w.activated) {
                        // Minimizado seguro por Hyprland sin tocar xdg-toplevel (evita cuelgues de Antigravity)
                        Quickshell.execDetached([
                            "hyprctl",
                            "dispatch",
                            "hl.dsp.window.move({ workspace = 'special:minimized', follow = false })"
                        ]);
                    } else {
                        if (w.minimized) w.minimized = false;
                        w.activate();
                    }
                } else {
                    // Varias ventanas del mismo tipo: rotar entre ellas
                    var activeIdx = -1;
                    for (var i = 0; i < wins.length; i++) {
                        if (wins[i].activated) {
                            activeIdx = i;
                            break;
                        }
                    }
                    var nextIdx = (activeIdx + 1) % wins.length;
                    if (wins[nextIdx].minimized) wins[nextIdx].minimized = false;
                    wins[nextIdx].activate();
                }
            }

            onRightClicked: {
                var pt = winCapsule.mapToItem(null, 0, 0);
                root.openGroupMenuRequested(modelData, pt.x);
            }

            onMiddleClicked: {
                var wins = modelData.windows;
                if (wins && wins.length === 1) {
                    wins[0].close();
                } else {
                    var pt = winCapsule.mapToItem(null, 0, 0);
                    root.openGroupMenuRequested(modelData, pt.x);
                }
            }

            Item {
                width: 24
                height: 24

                Image {
                    id: appIcon
                    anchors.centerIn: parent
                    width: 22
                    height: 22
                    sourceSize.width: 44
                    sourceSize.height: 44
                    fillMode: Image.PreserveAspectFit
                    source: winCapsule.modelData.iconSource
                    smooth: true
                    asynchronous: true

                    Text {
                        anchors.centerIn: parent
                        visible: appIcon.status !== Image.Ready
                        text: (winCapsule.modelData.displayName || "?").charAt(0).toUpperCase()
                        color: ThemeService.accentCyan
                        font.pixelSize: 14
                        font.bold: true
                    }
                }

                // Contador discreto cuando hay 2 o más ventanas agrupadas
                Rectangle {
                    visible: winCapsule.modelData.windows.length > 1
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: -4
                    anchors.bottomMargin: -3
                    width: 14
                    height: 14
                    radius: 7
                    color: ThemeService.accentCyan
                    border.width: 1
                    border.color: "#11141d"

                    Text {
                        anchors.centerIn: parent
                        text: String(winCapsule.modelData.windows.length)
                        color: "#090d14"
                        font.family: ThemeService.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.Black
                    }
                }
            }
        }
    }
}
