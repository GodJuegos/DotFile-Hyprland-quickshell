-- ============================================================================
-- ARCHIVO: config/look_and_feel.lua
-- DESCRIPCIÓN: Apariencia visual (bordes, márgenes, sombras, blur, animaciones y layouts).
-- DOCUMENTACIÓN: https://wiki.hypr.land/configuring/core/config-options/
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. BORDES, MÁRGENES (GAPS) Y DECORACIÓN DE VENTANAS
-- ----------------------------------------------------------------------------
hl.config({
    general = {
        gaps_in     = 2,  -- Espacio entre ventanas (en píxeles)
        gaps_out    = 6, -- Espacio entre las ventanas y el borde del monitor
        border_size = 2,  -- Grosor del borde de las ventanas

        col = {
            -- Color del borde de la ventana activa (degradado a 45 grados)
            active_border   = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
            -- Color del borde de las ventanas inactivas
            inactive_border = "rgba(595959aa)",
        },

        -- Permite redimensionar ventanas arrastrando sus bordes/esquinas con el ratón
        resize_on_border        = true,
        extend_border_grab_area = 15,   -- Margen extra (px) para agarrar fácil esquinas y bordes
        hover_icon_on_border    = true, -- Muestra el cursor de redimensionar al pasar por el borde

        -- Permite screen tearing (útil solo en juegos competitivos; déjalo en false normalmente)
        allow_tearing = false,

        -- Disposición de mosaico predeterminada ("dwindle" o "master")
        layout = "dwindle",
    },

    decoration = {
        rounding       = 10, -- Radio de esquinas redondeadas (0 = cuadradas)
        rounding_power = 2,  -- Suavizado de la curva en las esquinas

        -- Opacidad de ventanas enfocadas e inactivas (1.0 = totalmente opaco, 0.0 = transparente)
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,       -- Activar sombra detrás de las ventanas
            range        = 4,          -- Tamaño de la sombra
            render_power = 3,          -- Caída / difuminado de la sombra
            color        = 0xee1a1a1a, -- Color de la sombra en formato ARGB
        },

        blur = {
            enabled = true,
            size = 10,
            passes = 3,
            noise = 0.02,
            vibrancy = 0.2,
   --       brightness = 1.0,

            -- ------------------------------------------------------------------
            -- VARIANTE DE BLUR "CRISTAL LÍQUIDO" (como el video LIQUID MOTION)
            -- Valores posibles (hyprctl descriptions):
            --   0 = kawase (normal)       1 = frost           2 = ripple (onda al hacer clic)
            --   3 = drops                 4 = water (sigue el puntero, ANIMADO = más GPU)
            --   5 = fluid_jar             6 = prism           7 = heat_shimmer (ANIMADO)
            --   8 = acrylic (lente curva en los bordes, ESTÁTICO = ligero)  9 = aurora  10 = haze
            -- Recomendado: 8 (acrylic) = aspecto de vidrio sin animación constante.
            -- Si quieres "ondas de agua" al hacer clic sobre ventanas transparentes: usa 2.
            -- NOTA: el blur solo se ve en ventanas con transparencia (ej. kitty con
            -- background_opacity 0.85), en ventanas opacas no consume nada extra.
            -- ------------------------------------------------------------------
            variant = 8,
            acrylic = {
                refraction = 18,      -- Desplazamiento de la lente en el borde (px, 0-48)
                bulb       = 40,      -- Ancho del borde curvo de vidrio (px)
                clarity    = 0.82,    -- Cuánto fondo nítido deja pasar (0-1)
                aberration = 0.02,    -- Separación cromática (arcoíris) del borde
                tint       = "rgba(eef5ff14)", -- Tinte del vidrio (el alpha = absorción)
            },
            -- Parámetros usados si eliges variant = 2 (ripple, solo al hacer clic)
            ripple = {
                strength = 24,
                radius   = 380,
                width    = 32,
                duration = 0.55,
            },
        },

        -- ----------------------------------------------------------------------
        -- WOBBLE (ventanas de gelatina/agua al mover o redimensionar)
        -- Solo calcula mientras la ventana se mueve; en reposo consume 0%.
        -- Más "líquido": baja `stiffness` o `damping`, sube `intensity`.
        -- ----------------------------------------------------------------------
        wobble = {
            enabled   = true,
            mesh      = 12,    -- Vértices por borde (más = más suave, más GPU). 8-16 recomendado
            stiffness = 180,   -- Rigidez del resorte (menos = más blando)
            damping   = 11,    -- Amortiguación (menos = rebota más tiempo)
            mass      = 1,
            intensity = 0.35,  -- Fuerza de la deformación (0-2)
        },

        -- Brillo interior cian en la ventana activa (estático, coste mínimo)
        glow = {
            enabled        = true,
            range          = 8,
            render_power   = 3,
            color          = "rgba(33ccff55)",
            color_inactive = "rgba(00000000)",
        },

        -- Desenfoque de movimiento: desactivado para no cargar la GPU
        motion_blur = {
            enabled = false,
        },
    },

    animations = {
        enabled = true, -- Activar o desactivar todas las animaciones globalmente
    },
})

-- ----------------------------------------------------------------------------
-- 2. CURVAS Y ANIMACIONES
-- CÓMO PERSONALIZAR: Define una curva con `hl.curve("nombre", ...)` y úsala
-- en `hl.animation({ leaf = "...", bezier = "nombre", speed = ... })`.
-- ----------------------------------------------------------------------------
hl.curve("easeOutQuint",   { type = "bezier", points = { { 0.23, 1 },    { 0.32, 1 }    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 }    } })
hl.curve("linear",         { type = "bezier", points = { { 0, 0 },       { 1, 1 }       } })
hl.curve("almostLinear",   { type = "bezier", points = { { 0.5, 0.5 },   { 0.75, 1 }    } })
hl.curve("quick",          { type = "bezier", points = { { 0.15, 0 },    { 0.1, 1 }     } })

-- Curva tipo resorte (spring)
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })
-- Resorte "líquido": poca amortiguación = rebote tipo gota de agua al abrir/mover.
-- Más rebote: baja `damping` (ej. 13). Menos rebote: súbelo (ej. 22).
hl.curve("liquid",         { type = "spring", mass = 1, stiffness = 260, damping = 16 })

hl.animation({ leaf = "global",        enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.79, spring = "liquid" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.1,  spring = "liquid",       style = "popin 80%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7,    bezier = "quick" })

-- ----------------------------------------------------------------------------
-- 3. CONFIGURACIÓN DE LAYOUTS Y OPCIONES VARIAS (MISC / LAYERS)
-- ----------------------------------------------------------------------------
hl.config({
    dwindle = {
        preserve_split = true, -- Mantiene la dirección de división al cerrar/mover ventanas
    },
    master = {
        new_status = "master", -- Nuevas ventanas pasan a ser la ventana principal en layout master
    },
    scrolling = {
        fullscreen_on_one_column = true,
    },
    misc = {
        force_default_wallpaper = -1,    -- Pon 0 o 1 para desactivar los fondos de mascota de anime
        disable_hyprland_logo   = false, -- Pon `true` para quitar el logo de Hyprland de fondo
    },
    layers = {
        -- Permite que capas nuevas (como el launcher) aparezcan encima de apps en pantalla completa
        allow_new_top_layers_over_existing_fullscreen = true,
    },
})

