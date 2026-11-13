// ~/.config/quickshell/services/ThemeService.qml
// =============================================================================
// SERVICIO: ThemeService (Paleta Liquid Glass + Adaptación Matugen)
// =============================================================================
// Propósito: Centraliza la paleta de colores, fuentes e iluminaciones para el
// estilo "iOS Liquid Glass". Se adapta dinámicamente al fondo de pantalla
// actual (estilo Matugen):
//   - Si el fondo es CLARO: oscurece el tinte de cristal y sube la opacidad
//     de la barra para mantener contraste perfecto en textos e iconos.
//   - Si el fondo es OSCURO: devuelve la barra a su cristal ligero translúcido
//     teñido sutilmente con el color dominante del wallpaper.
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Todos los módulos de Quickshell (`Bar.qml`, `LiquidCapsule.qml`, menús y
//   notificaciones) dependen de `ThemeService` para colores y fuentes.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/services/qmldir`: Línea `singleton ThemeService 1.0 ThemeService.qml`.
// 2. `~/.config/quickshell/services/WallpaperService.qml`: Llama a
//    `ThemeService.applyMatugenPalette(...)` al cambiar de fondo de pantalla.
// 3. `~/.config/quickshell/components/LiquidCapsule.qml`: Usa `glassTint`,
//    `adaptiveGlassOpacity` y `accentCyan` para adaptar la barra al fondo.
// =============================================================================

pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    // Fuentes principales (usando fuentes instaladas en tu sistema: Adwaita Sans / Noto Sans)
    readonly property string fontFamily: "Adwaita Sans"
    readonly property string monoFont: "Adwaita Mono"
    readonly property string iconFont: "Noto Sans Symbols 2"

    // Estado adaptativo según el fondo de pantalla (Matugen)
    property bool isLightWallpaper: false
    property real wallpaperLuminance: 0.25
    property real adaptiveGlassOpacity: ConfigService.glassOpacity

    // Colores base para Liquid Glass (dinámicos con transición suave)
    property color glassTint: "#121624"
    property color glassSurface: "#1e2438"
    readonly property color glassRimLight: "#ffffff"
    property color glassRimSubtle: "#8ab4f8"

    // Texto
    readonly property color textPrimary: "#f4f7ff"
    readonly property color textMain: "#f4f7ff"
    readonly property color textSecondary: "#b8c4e0"
    readonly property color textMuted: "#7d8bad"

    // Acentos luminosos estilo iOS / Material (accentCyan se adapta al wallpaper)
    readonly property color accentBlue: "#5ac8fa"
    property color accentCyan: "#64d2ff"
    readonly property color accentPurple: "#bf5af2"
    readonly property color accentGreen: "#30d158"
    readonly property color accentAmber: "#ffd60a"
    readonly property color accentRed: "#ff453a"

    Behavior on adaptiveGlassOpacity {
        NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
    }
    Behavior on glassTint {
        ColorAnimation { duration: 420; easing.type: Easing.OutCubic }
    }
    Behavior on glassSurface {
        ColorAnimation { duration: 420; easing.type: Easing.OutCubic }
    }
    Behavior on accentCyan {
        ColorAnimation { duration: 420; easing.type: Easing.OutCubic }
    }

    function applyMatugenPalette(data) {
        if (!data) return;
        var lum = (data.topLuminance !== undefined) ? Number(data.topLuminance) : 0.25;
        var overall = (data.overallLuminance !== undefined) ? Number(data.overallLuminance) : lum;
        var effectiveLum = Math.max(lum, overall * 0.9);
        root.wallpaperLuminance = effectiveLum;
        root.isLightWallpaper = effectiveLum > 0.48;

        // Si el fondo es claro, oscurecemos la barra progresivamente para que
        // los iconos y el texto blanco sigan teniendo alto contraste.
        if (effectiveLum > 0.48) {
            var boost = Math.min(0.42, (effectiveLum - 0.48) * 0.85);
            root.adaptiveGlassOpacity = Math.min(0.72, ConfigService.glassOpacity + 0.20 + boost);
        } else {
            root.adaptiveGlassOpacity = ConfigService.glassOpacity;
        }

        if (data.tint) root.glassTint = data.tint;
        if (data.surface) root.glassSurface = data.surface;
        if (data.accent) root.accentCyan = data.accent;
        if (data.rim) root.glassRimSubtle = data.rim;
    }
}
