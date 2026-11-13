-- ============================================================================
-- ARCHIVO: config/rules.lua
-- DESCRIPCIÓN: Reglas de ventanas, espacios de trabajo, capas y permisos.
-- DOCUMENTACIÓN: https://wiki.hypr.land/configuring/core/rules/
--
-- CÓMO CREAR UNA REGLA DE VENTANA:
-- Ejecuta `hyprctl clients` en terminal para ver el `class` o `title` de una app.
-- Ejemplo para hacer que "pavucontrol" siempre se abra flotante:
-- hl.window_rule({
--     name  = "float-pavucontrol",
--     match = { class = "^(org\\.pulseaudio\\.pavucontrol)$" },
--     float = true,
-- })
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. REGLAS DE VENTANAS PREDETERMINADAS
-- ----------------------------------------------------------------------------

-- Nota: Se desactivó `suppress_event = "maximize"` para que el botón `□`
-- (maximizar/restaurar) de las propias ventanas (Vivaldi, Antigravity, etc.)
-- funcione de forma nativa, respetando la barra superior y regresando al tamaño
-- flotante personalizado al volver a presionarlo.
-- hl.window_rule({
--     name           = "suppress-maximize-events",
--     match          = { class = ".*" },
--     suppress_event = "maximize",
-- })

-- Soluciona problemas al arrastrar elementos fantasma en aplicaciones XWayland
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Regla para hyprland-run
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

hl.layer_rule({
    match = { namespace = "^(quickshell|qs-liquid-bar|qs-powermenu|qs-audiomenu|qs-controlcenter|qs-notifmenu|qs-notif-toast|qs-windowgroup|qs-applauncher)$" },
    blur = true,
    blur_popups = true,
    ignore_alpha = 0.1,
})
-- ----------------------------------------------------------------------------
-- 2. EJEMPLOS OPCIONALES (Smart Gaps / Reglas de Capas / Permisos)
-- Descomenta quitando los `--` si deseas activarlos.
-- ----------------------------------------------------------------------------

-- "Smart gaps": Quita márgenes y bordes cuando solo hay 1 ventana en el espacio de trabajo
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name        = "no-gaps-wtv1",
--     match       = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name        = "no-gaps-f1",
--     match       = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- Regla de capa Wayland (por ejemplo, para desactivar animaciones o aplicar blur a un overlay)
-- hl.layer_rule({
--     name    = "no-anim-overlay",
--     match   = { namespace = "^my-overlay$" },
--     no_anim = true,
-- })

-- Permisos de seguridad (requieren reiniciar Hyprland al modificarse)
-- hl.config({
--     ecosystem = {
--         enforce_permissions = true,
--     },
-- })
-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
-- hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")

