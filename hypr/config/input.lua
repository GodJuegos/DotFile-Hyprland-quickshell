-- ============================================================================
-- ARCHIVO: config/input.lua
-- DESCRIPCIÓN: Configuración de teclado, ratón, touchpad y gestos.
-- DOCUMENTACIÓN: https://wiki.hypr.land/configuring/core/config-options/#input
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. TECLADO, RATÓN Y TOUCHPAD
-- CÓMO MODIFICAR:
--   - `kb_layout`: Distribución del teclado ("latam" = Latinoamericano, "es" = Español, "us" = Inglés).
--   - Si usas varios idiomas sepáralos por coma (ej. "latam,us") y define `kb_options = "grp:alt_shift_toggle"`.
-- ----------------------------------------------------------------------------
hl.config({
    input = {
        kb_layout  = "latam", -- Distribución de teclado en español latinoamericano
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 1, -- 1 = Enfocar la ventana automáticamente al pasar el cursor encima

        sensitivity = 0,  -- Velocidad del ratón: de -1.0 a 1.0 (0 = sin modificar)

        touchpad = {
            natural_scroll = false, -- Cambia a `true` para invertir el desplazamiento con dos dedos
        },
    },
})

-- ----------------------------------------------------------------------------
-- 2. GESTOS DEL TOUCHPAD
-- Deslizar con 3 dedos horizontalmente cambia de espacio de trabajo (workspace).
-- ----------------------------------------------------------------------------
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- ----------------------------------------------------------------------------
-- 3. CONFIGURACIÓN POR DISPOSITIVO ESPECÍFICO
-- Ejecuta `hyprctl devices` en terminal para ver el nombre exacto de tu ratón/teclado.
-- ----------------------------------------------------------------------------
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

