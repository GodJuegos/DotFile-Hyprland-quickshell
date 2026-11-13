// ~/.config/quickshell/bar/Bar.qml
// =============================================================================
// MÓDULO: Barra Principal (Bar.qml)
// =============================================================================
// DISTRIBUCIÓN:
// - IZQUIERDA: Botón Buscador (Lupa) + Lista de Aplicaciones Abiertas (Taskbar).
// - CENTRO: Hora y Fecha (TimeDateModule).
// - DERECHA: Botón de Audio (AudioButtonModule) + Botón de Apagado (PowerButton).
// =============================================================================
// CÓMO CAMBIAR EL ORDEN O AGREGAR NUEVOS MÓDULOS:
// - Cada grupo (leftGroup, centerGroup, rightGroup) es un `Row` en horizontal.
// - Para cambiar el espacio entre módulos: edita `spacing:` o modifica `barSpacing` en settings.json.
// - Para agregar un nuevo módulo: simplemente pon el nombre del componente (ej. `MyModule {}`)
//   dentro del Row deseado (izq, centro o der) y regístralo en `bar/modules/qmldir`.
// =============================================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services"
import "modules"

Scope {
    id: barScope

    // Modales flotantes (PowerMenu, AudioMenu, ControlCenter, LockScreen y AppLauncher)
    LockScreen {
        id: lockScreenModal
    }

    // Cortina de transición elegante antes de bloquear y cambiar de usuario en GDM
    UserSwitchOverlay {
        id: userSwitchOverlay
        onLockSessionRequested: lockScreenModal.lock()
    }

    // Video de bienvenida al entrar a Hyprland (se ejecuta una vez por sesión)
    WelcomeSplash {
        id: welcomeSplash
    }

    PowerMenu {
        id: powerMenuModal
        onLockRequested: lockScreenModal.lock()
        onSwitchUserRequested: userSwitchOverlay.triggerSwitch("")
    }

    AudioMenu {
        id: audioMenuModal
    }

    ControlCenterMenu {
        id: controlCenterModal
        onOpenPowerMenuRequested: powerMenuModal.open()
    }

    NotificationMenu {
        id: notificationMenuModal
    }

    WindowGroupMenu {
        id: windowGroupModal
    }

    ResizeStringsOverlay {
        id: resizeStringsOverlay
    }

    WallpaperBackground {
        id: wallpaperBg
    }

    WallpaperSelector {
        id: wallpaperSelectorModal
    }

    IpcHandler {
        target: "wallpaper"
        function toggle() {
            if (powerMenuModal.visible) powerMenuModal.close();
            if (audioMenuModal.visible) audioMenuModal.close();
            if (controlCenterModal.visible) controlCenterModal.close();
            if (notificationMenuModal.visible) notificationMenuModal.close();
            wallpaperSelectorModal.toggle();
        }
    }

    IpcHandler {
        target: "resizestrings"
        function setFloating(enabled: string) {
            resizeStringsOverlay.setFloating(enabled);
        }
    }

    NotificationDropToast {
        id: notificationToast
        onOpenHistoryRequested: {
            if (powerMenuModal.visible) powerMenuModal.close();
            if (audioMenuModal.visible) audioMenuModal.close();
            if (controlCenterModal.visible) controlCenterModal.close();
            notificationMenuModal.open();
        }
    }

    AppLauncherModule {
        id: appLauncherModal
    }

    // Handlers IPC para invocación por atajos de teclado
    IpcHandler {
        target: "launcher"
        function toggle() {
            appLauncherModal.toggle();
        }
    }

    IpcHandler {
        target: "powermenu"
        function toggle() {
            if (audioMenuModal.visible) audioMenuModal.close();
            if (controlCenterModal.visible) controlCenterModal.close();
            powerMenuModal.toggle();
        }
    }

    IpcHandler {
        target: "audiomenu"
        function toggle() {
            if (powerMenuModal.visible) powerMenuModal.close();
            if (controlCenterModal.visible) controlCenterModal.close();
            audioMenuModal.toggle();
        }
    }

    IpcHandler {
        target: "controlcenter"
        function toggle() {
            if (powerMenuModal.visible) powerMenuModal.close();
            if (audioMenuModal.visible) audioMenuModal.close();
            controlCenterModal.toggle();
        }
    }

    IpcHandler {
        target: "lockscreen"
        function lock() {
            if (powerMenuModal.visible) powerMenuModal.close();
            if (audioMenuModal.visible) audioMenuModal.close();
            if (controlCenterModal.visible) controlCenterModal.close();
            if (notificationMenuModal.visible) notificationMenuModal.close();
            lockScreenModal.lock();
        }
    }

    IpcHandler {
        target: "welcome"
        function show() {
            if (powerMenuModal.visible) powerMenuModal.close();
            if (audioMenuModal.visible) audioMenuModal.close();
            if (controlCenterModal.visible) controlCenterModal.close();
            if (notificationMenuModal.visible) notificationMenuModal.close();
            welcomeSplash.startWelcome();
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle() {
            if (powerMenuModal.visible) powerMenuModal.close();
            if (audioMenuModal.visible) audioMenuModal.close();
            if (controlCenterModal.visible) controlCenterModal.close();
            notificationMenuModal.toggle();
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: barWindow
            required property var modelData
            screen: modelData

            readonly property string pos: ConfigService.barPosition
            readonly property bool isVertical: pos === "left" || pos === "right"
            readonly property int barThickness: ConfigService.barThickness
            readonly property int barMargin: ConfigService.barMargin
            readonly property int itemSpacing: ConfigService.barSpacing

            color: "transparent"
            WlrLayershell.namespace: "qs-liquid-bar"
            WlrLayershell.layer: WlrLayer.Top
            exclusiveZone: barThickness + barMargin

            anchors {
                top: pos === "top" || isVertical
                bottom: pos === "bottom" || isVertical
                left: pos === "left" || !isVertical
                right: pos === "right" || !isVertical
            }

            margins {
                top: pos === "top" ? barMargin : (isVertical ? barMargin : 0)
                bottom: pos === "bottom" ? barMargin : (isVertical ? barMargin : 0)
                left: pos === "left" ? barMargin : (!isVertical ? barMargin : 0)
                right: pos === "right" ? barMargin : (!isVertical ? barMargin : 0)
            }

            implicitHeight: isVertical ? 0 : barThickness
            implicitWidth: isVertical ? barThickness : 0

            // =========================================================================
            // CONTENEDOR HORIZONTAL (Barra arriba o abajo)
            // =========================================================================
            Item {
                id: horizontalContainer
                anchors.fill: parent
                visible: !barWindow.isVertical

                // 1. EXTREMO IZQUIERDO: Logo Hyprland + Buscador + Ventanas Abiertas (Taskbar)
                Row {
                    id: leftGroup
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: barWindow.itemSpacing

                    // Botón Logo de Hyprland (abre el Centro de Control estilo agua/vidrio)
                    HyprlandLogoModule {
                        isVertical: false
                        activeHighlight: controlCenterModal.visible
                        onOpenRequested: {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            if (audioMenuModal.visible) audioMenuModal.close();
                            controlCenterModal.toggle();
                        }
                    }

                    // Botón Buscador
                    SearchButtonModule {
                        isVertical: false
                        onClickedSearch: appLauncherModal.toggle()
                    }

                    // Lista de aplicaciones abiertas agrupadas (clic der = menú de ventanas)
                    WindowListModule {
                        isVertical: false
                        onOpenGroupMenuRequested: (groupData, globalX) => {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            if (audioMenuModal.visible) audioMenuModal.close();
                            if (controlCenterModal.visible) controlCenterModal.close();
                            if (notificationMenuModal.visible) notificationMenuModal.close();
                            windowGroupModal.openGroup(groupData, globalX);
                        }
                    }
                }

                // 2. CENTRO: Hora y Fecha
                Row {
                    id: centerGroup
                    anchors.centerIn: parent
                    spacing: barWindow.itemSpacing

                    TimeDateModule {
                        visible: ConfigService.showTimeDate
                        isVertical: false
                        activeHighlight: notificationMenuModal.visible
                        onClickedClock: {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            if (audioMenuModal.visible) audioMenuModal.close();
                            if (controlCenterModal.visible) controlCenterModal.close();
                            notificationMenuModal.toggle();
                        }
                    }
                }

                // 3. EXTREMO DERECHO: Botón de Sonido + Botón de Apagado
                // (La bandeja TrayModule se quitó; para volver a mostrarla añade `TrayModule { isVertical: false }` aquí)
                Row {
                    id: rightGroup
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: barWindow.itemSpacing


                    AudioButtonModule {
                        isVertical: false
                        activeHighlight: audioMenuModal.visible
                        onOpenRequested: {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            audioMenuModal.toggle();
                        }
                    }

                    PowerButton {
                        isVertical: false
                        activeHighlight: powerMenuModal.visible
                        onOpenRequested: {
                            if (audioMenuModal.visible) audioMenuModal.close();
                            powerMenuModal.toggle();
                        }
                    }
                }
            }

            // =========================================================================
            // CONTENEDOR VERTICAL (Barra a la izquierda o derecha)
            // =========================================================================
            Item {
                id: verticalContainer
                anchors.fill: parent
                visible: barWindow.isVertical

                // Superior: Logo Hyprland + Buscador + Ventanas abiertas
                Column {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: barWindow.itemSpacing

                    HyprlandLogoModule {
                        isVertical: true
                        activeHighlight: controlCenterModal.visible
                        onOpenRequested: {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            if (audioMenuModal.visible) audioMenuModal.close();
                            controlCenterModal.toggle();
                        }
                    }

                    SearchButtonModule {
                        isVertical: true
                        onClickedSearch: appLauncherModal.toggle()
                    }

                    WindowListModule {
                        isVertical: true
                        onOpenGroupMenuRequested: (groupData, globalX) => {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            if (audioMenuModal.visible) audioMenuModal.close();
                            if (controlCenterModal.visible) controlCenterModal.close();
                            if (notificationMenuModal.visible) notificationMenuModal.close();
                            windowGroupModal.openGroup(groupData, globalX);
                        }
                    }
                }

                // Centro: Reloj vertical
                Column {
                    anchors.centerIn: parent
                    spacing: barWindow.itemSpacing

                    TimeDateModule {
                        visible: ConfigService.showTimeDate
                        isVertical: true
                        activeHighlight: notificationMenuModal.visible
                        onClickedClock: {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            if (audioMenuModal.visible) audioMenuModal.close();
                            if (controlCenterModal.visible) controlCenterModal.close();
                            notificationMenuModal.toggle();
                        }
                    }
                }

                // Inferior: Sonido + Apagado
                Column {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: barWindow.itemSpacing


                    AudioButtonModule {
                        isVertical: true
                        activeHighlight: audioMenuModal.visible
                        onOpenRequested: {
                            if (powerMenuModal.visible) powerMenuModal.close();
                            audioMenuModal.toggle();
                        }
                    }

                    PowerButton {
                        isVertical: true
                        activeHighlight: powerMenuModal.visible
                        onOpenRequested: {
                            if (audioMenuModal.visible) audioMenuModal.close();
                            powerMenuModal.toggle();
                        }
                    }
                }
            }
        }
    }
}
