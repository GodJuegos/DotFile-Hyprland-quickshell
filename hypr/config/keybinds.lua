-- ============================================================================
-- ARCHIVO: config/keybinds.lua
-- DESCRIPCIÓN: Atajos de teclado y controles multimedia.
-- DOCUMENTACIÓN: https://wiki.hypr.land/configuring/core/binds/
--
-- CÓMO AGREGAR UN NUEVO ATAJO:
--   - Para ejecutar un comando:
--     hl.bind(mainMod .. " + TECLA", hl.dsp.exec_cmd("tu_comando"))
--   - Para ejecutar una acción interna de Hyprland:
--     hl.bind(mainMod .. " + TECLA", hl.dsp.window.close())
-- ============================================================================

local programs = require("config.programs")

local mainMod = "SUPER" -- Tecla principal (Tecla Windows / Super)

-- ----------------------------------------------------------------------------
-- 1. APLICACIONES Y CONTROL DE VENTANAS BÁSICO
-- ----------------------------------------------------------------------------
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(programs.terminal))             -- Abrir terminal (Kitty)

hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd(programs.menu))     -- Abrir buscador 
hl.bind(mainMod .. " + C", hl.dsp.window.close())                          -- Cerrar ventana activa
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(programs.fileManager))          -- Abrir gestor de archivos (Nemo)
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(programs.menu))                 -- Abrir/Cerrar AppLauncher de Quickshell
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("quickshell ipc call wallpaper toggle")) -- Selector de fondos con animación de agua
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))     -- Alternar ventana flotante
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())                         -- Modo pseudotiling (dwindle)
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))                   -- Alternar división horizontal/vertical

-- Salir de la sesión de Hyprland
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))

-- ----------------------------------------------------------------------------
-- 2. MOVER EL FOCO ENTRE VENTANAS (SUPER + Flechas)
-- ----------------------------------------------------------------------------
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- ----------------------------------------------------------------------------
-- 3. ESPACIOS DE TRABAJO / WORKSPACES (SUPER + [0-9])
--   - SUPER + Número: Cambia al espacio de trabajo (1 al 10)
--   - SUPER + SHIFT + Número: Mueve la ventana activa a ese espacio de trabajo
-- ----------------------------------------------------------------------------
for i = 1, 10 do
    local key = i % 10 -- El 10 corresponde a la tecla 0
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Espacio de trabajo especial oculto (Scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
-- Nota: SUPER + SHIFT + S se usa más abajo para capturas de pantalla. Si quieres
-- mover ventanas al scratchpad usa SUPER + ALT + S descomentando la siguiente línea:
-- hl.bind(mainMod .. " + ALT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Cambiar entre espacios de trabajo con la rueda del ratón (SUPER + Scroll)
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Mover y redimensionar ventanas arrastrando con el ratón (SUPER + Clic Izquierdo / Derecho)
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- ----------------------------------------------------------------------------
-- 4. TECLAS MULTIMEDIA Y BRILLO DE PANTALLA
-- ----------------------------------------------------------------------------
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

-- Controles de reproducción multimedia (requiere `playerctl`)
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- ----------------------------------------------------------------------------
-- 5. CAPTURAS DE PANTALLA (Grim + Slurp + wl-copy)
-- ----------------------------------------------------------------------------
-- Seleccionar un área de la pantalla y copiarla al portapapeles
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd([[grim -g "$(slurp -b ffffff11 -c ffffffaa -w 2)" - | wl-copy]]))

-- Capturar toda la pantalla y copiarla al portapapeles
hl.bind("PRINT", hl.dsp.exec_cmd([[grim - | wl-copy]]))

