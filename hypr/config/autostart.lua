-- ============================================================================
-- ARCHIVO: config/autostart.lua
-- DESCRIPCIÓN: Variables de entorno y programas que inician con Hyprland.
-- DOCUMENTACIÓN:
--   - Autostart: https://wiki.hypr.land/configuring/core/autostart/
--   - Variables de entorno: https://wiki.hypr.land/configuring/core/environment-variables/
-- ============================================================================

local programs = require("config.programs")

-- ----------------------------------------------------------------------------
-- 1. VARIABLES DE ENTORNO
-- CÓMO AGREGAR: Usa `hl.env("NOMBRE_VARIABLE", "valor")`
-- ----------------------------------------------------------------------------
hl.env("XCURSOR_SIZE", "24")    -- Tamaño del cursor en aplicaciones XWayland/GTK
hl.env("HYPRCURSOR_SIZE", "24") -- Tamaño del cursor nativo de Hyprland


-- ----------------------------------------------------------------------------
-- 2. INICIO AUTOMÁTICO (AUTOSTART)
-- Se ejecuta una sola vez cuando arranca la sesión de Hyprland.
-- CÓMO AGREGAR: Añade una línea `hl.exec_cmd("comando")` dentro de la función.
-- ----------------------------------------------------------------------------
hl.on("hyprland.start", function()
    -- Inicia el demonio de Quickshell (barra, lanzador de aplicaciones, etc.)
    hl.exec_cmd("quickshell")

    -- Ejemplos adicionales (descomenta quitando los `--` si los necesitas):
    -- hl.exec_cmd(programs.terminal)
    -- hl.exec_cmd("nm-applet")
    -- hl.exec_cmd("hyprpaper")
end)

