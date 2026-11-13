-- ============================================================================
-- ARCHIVO: config/window_controls.lua
-- DESCRIPCIÓN: Control seguro de MINIMIZAR / MAXIMIZAR / CERRAR ventanas en
--              Hyprland (compatible con ventanas en mosaico, flotantes y apps
--              Electron/Chromium como Antigravity o Vivaldi sin colgarlas).
--
-- CÓMO FUNCIONA (100% por eventos, sin procesos en segundo plano ni polling):
--   * CERRAR    -> Nativo de Hyprland (`SUPER + C`, botón `✕` o menú de barra).
--   * MAXIMIZAR -> `SUPER + F` o botón `□` del menú de la barra. Respeta la
--                  barra superior (modo 1) y funciona tanto en mosaico como
--                  en ventanas flotantes (al restaurar vuelve a su tamaño).
--   * MINIMIZAR -> Mueve la ventana al workspace oculto `special:minimized`
--                  (sacándola de la pantalla para que las demás ventanas se
--                  recorran automáticamente), guardando su workspace previo.
--                  No fuerza `minimized` por protocolo Wayland para evitar que
--                  apps Electron (Antigravity) se congelen.
--   * RESTAURAR -> Haz clic en el icono de la app en la barra superior (o clic
--                  derecho si tienes varias ventanas abiertas del mismo tipo).
--
-- ATAJOS DE TECLADO (funcionan incluso en apps sin botones como Kitty):
--   SUPER + N         -> Minimizar ventana activa
--   SUPER + SHIFT + N -> Ver / ocultar ventanas minimizadas
--   SUPER + F         -> Maximizar / Restaurar ventana activa (mosaico o flotante)
--   SUPER + V         -> Alternar Flotante / Mosaico (definido en keybinds.lua)
--   SUPER + C         -> Cerrar ventana activa (definido en keybinds.lua)
--
-- SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
-- - Dejan de funcionar los atajos `SUPER + N`, `SUPER + SHIFT + N` y `SUPER + F`.
-- - Al volver al escritorio normal o restaurar desde `special:minimized` con
--   `SUPER + SHIFT + N`, Hyprland ya no recordará automáticamente el workspace
--   previo ni ajustará los botones GTK.
--
-- DÓNDE MÁS CAMBIAR SI LO QUITAS O MODIFICAS:
-- 1. `~/.config/hypr/hyprland.lua`: Línea `require("config.window_controls")`.
-- 2. `~/.config/hypr/config/rules.lua`: Regla `suppress-maximize-events` (evita
--    que apps maximizadas por su cuenta rompan el tiling).
-- 3. `~/.config/quickshell/bar/modules/WindowListModule.qml` y
--    `WindowGroupMenu.qml`: Usan la misma lógica de `special:minimized` al
--    minimizar/restaurar desde la barra superior.
-- ============================================================================

local MIN_WS = "special:minimized"
local prev_workspace = {}

-- Extrae el objeto HL.Window ya sea que el evento pase `win` directo o `{ window = win }`
local function resolve_win(arg)
    if not arg then return nil end
    if type(arg) == "table" and arg.window then
        return arg.window
    end
    return arg
end

-- Mueve una ventana al workspace oculto (minimizar) guardando su workspace previo
local function minimize(arg)
    local win = resolve_win(arg)
    if not win or not win.address then return end
    if win.workspace and win.workspace.name == MIN_WS then return end
    local addr = tostring(win.address)
    if win.workspace and win.workspace.name and win.workspace.name ~= MIN_WS then
        prev_workspace[addr] = win.workspace.name
    end
    hl.dispatch(hl.dsp.window.move({
        workspace = MIN_WS,
        window    = "address:" .. addr,
        follow    = false,
    }))
end

-- Devuelve una ventana minimizada a su workspace previo y la enfoca
local function restore(arg)
    local win = resolve_win(arg)
    if not win or not win.address or not win.workspace then return end
    if win.workspace.name ~= MIN_WS then return end
    local addr = tostring(win.address)
    local target_ws = prev_workspace[addr] or "e+0"
    prev_workspace[addr] = nil
    hl.dispatch(hl.dsp.window.move({
        workspace = target_ws,
        window    = "address:" .. addr,
        follow    = true,
    }))
    hl.dispatch(hl.dsp.focus({ window = "address:" .. addr }))
end

-- Limpia memoria cuando una ventana se cierra
local function cleanup(arg)
    local win = resolve_win(arg)
    if not win or not win.address then return end
    prev_workspace[tostring(win.address)] = nil
end

-- Alterna maximizado respetando la barra superior (funciona en flotante y mosaico)
local function toggle_maximize(arg)
    local win = resolve_win(arg) or hl.get_active_window()
    if not win then return end
    hl.dispatch(hl.dsp.window.fullscreen({ mode = 1, action = "toggle" }))
end

-- Evita que una ventana en modo flotante quede más grande que el monitor o
-- se suba por encima/detrás de la barra superior (`reserved.top`)
local function clamp_floating(arg)
    local win = resolve_win(arg)
    if not win or not win.address or not win.floating then return end
    if win.fullscreen then return end
    local mon = win.monitor
    local at = win.at
    local sz = win.size
    if not mon or not at or not sz then return end

    local addr = tostring(win.address)
    local res = mon.reserved or {}
    local gap = 8

    local min_x = math.floor((mon.x or 0) + (res.left or 0) + gap)
    local min_y = math.floor((mon.y or 0) + (res.top or 58) + gap)
    local max_w = math.floor((mon.width or 1360) - (res.left or 0) - (res.right or 0) - gap * 2)
    local max_h = math.floor((mon.height or 768) - (res.top or 58) - (res.bottom or 0) - gap * 2)
    local max_x = math.floor((mon.x or 0) + (mon.width or 1360) - (res.right or 0) - gap)
    local max_y = math.floor((mon.y or 0) + (mon.height or 768) - (res.bottom or 0) - gap)

    if max_w < 200 or max_h < 150 then return end

    -- 1. Si excede el área útil del monitor (ej. ventana 1680x1050 en monitor 1360x768),
    --    redimensionar primero porque resize desplaza la posición `at`.
    local cur_w = math.floor(sz.x or 0)
    local cur_h = math.floor(sz.y or 0)
    if cur_w > max_w or cur_h > max_h then
        cur_w = math.min(cur_w, max_w)
        cur_h = math.min(cur_h, max_h)
        hl.dispatch(hl.dsp.window.resize({
            exact  = true,
            x      = cur_w,
            y      = cur_h,
            window = "address:" .. addr,
        }))
    end

    -- 2. Re-leer posición actual y asegurar que no invada la barra superior ni salga del monitor
    local cur_at = win.at or at
    local cur_x = math.floor(cur_at.x or min_x)
    local cur_y = math.floor(cur_at.y or min_y)

    local new_x = math.max(min_x, math.min(cur_x, max_x - cur_w))
    local new_y = math.max(min_y, math.min(cur_y, max_y - cur_h))

    if new_x ~= cur_x or new_y ~= cur_y then
        hl.dispatch(hl.dsp.window.move({
            exact  = true,
            x      = new_x,
            y      = new_y,
            window = "address:" .. addr,
        }))
    end
end

-- 1. Intercepta el botón `—` (minimizar) de cualquier ventana (incluyendo
--    navegadores y apps Electron) para ocultarla en `special:minimized`
--    cuando `minimized` es true, y restaurarla si llega `minimized == false`.
hl.on("window.minimize", function(arg)
    if type(arg) == "table" and (arg.minimized == false or arg.minimized == 0) then
        pcall(restore, arg)
    else
        pcall(minimize, arg)
    end
end)

-- Notifica a Quickshell (ResizeStringsOverlay) solo cuando cambia si la
-- ventana enfocada es flotante, evitando trabajo en segundo plano en modo mosaico.
local last_floating_ipc = nil
local function sync_floating_overlay(arg)
    local win = resolve_win(arg) or hl.get_active_window()
    local is_float = (win and win.floating and not win.fullscreen) and true or false
    if is_float ~= last_floating_ipc then
        last_floating_ipc = is_float
        hl.dispatch(hl.dsp.exec_cmd(
            "quickshell ipc call resizestrings setFloating " .. (is_float and "true" or "false")
        ))
    end
end

-- 2. Al activar/enfocar una ventana minimizada (desde la barra o menú) -> restaurar
--    y sincronizar el overlay de hilos para ventanas flotantes
hl.on("window.active", function(win)
    pcall(restore, win)
    pcall(sync_floating_overlay, win)
end)

-- 3. Al pasar a modo flotante o abrir ventana flotante, ajustar para que respete el bar
hl.on("window.update_state", function(win)
    pcall(clamp_floating, win)
    pcall(sync_floating_overlay, win)
end)
hl.on("window.open", function(win)
    pcall(clamp_floating, win)
    pcall(sync_floating_overlay, win)
end)

-- 4. Limpieza al cerrar ventana
hl.on("window.close", function(win)
    pcall(cleanup, win)
end)

-- 5. Atajos de teclado universales (para apps con o sin botones de ventana)
local mainMod = "SUPER"
hl.bind(mainMod .. " + N", function()
    pcall(minimize, hl.get_active_window())
end)
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.workspace.toggle_special("minimized"))
hl.bind(mainMod .. " + F", function()
    pcall(toggle_maximize, hl.get_active_window())
end)
