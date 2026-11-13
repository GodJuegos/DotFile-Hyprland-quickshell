-- ============================================================================
-- ARCHIVO: config/programs.lua
-- DESCRIPCIÓN: Define tus aplicaciones predeterminadas.
-- CÓMO AGREGAR MÁS: Añade una clave a la tabla `programs` (ej. browser = "firefox")
-- y luego úsala en keybinds.lua o autostart.lua como `programs.browser`.
-- ============================================================================

local programs = {
    terminal    = "kitty",                            -- Emulador de terminal
    fileManager = "nemo",                             -- Gestor de archivos
    menu        = "quickshell ipc call launcher toggle", -- Lanzador de aplicaciones (Quickshell)
}

return programs

