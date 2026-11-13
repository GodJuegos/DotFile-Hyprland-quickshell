-- ============================================================================
-- ARCHIVO: config/monitors.lua
-- DESCRIPCIÓN: Configuración de pantallas / monitores conectados.
-- DOCUMENTACIÓN: https://wiki.hypr.land/configuring/core/monitors/
--
-- CÓMO CONFIGURAR UNA PANTALLA ESPECÍFICA:
-- Ejecuta `hyprctl monitors` en la terminal para ver el nombre de tu salida
-- (por ejemplo: "eDP-1", "HDMI-A-1", "DP-1") y duplica el bloque `hl.monitor`:
--
-- hl.monitor({
--     output   = "HDMI-A-1",
--     mode     = "1920x1080@144",
--     position = "0x0",
--     scale    = 1,
-- })
-- ============================================================================

hl.monitor({
    output   = "",          -- "" aplica a cualquier monitor que no tenga regla propia
    mode     = "preferred", -- Usa la resolución y tasa de refresco nativa del monitor
    position = "auto",      -- Posiciona el monitor automáticamente
    scale    = "auto",      -- Escala automática según el DPI de la pantalla
})

