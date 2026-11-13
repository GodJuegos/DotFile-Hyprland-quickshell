-- ============================================================================
-- ARCHIVO PRINCIPAL: hyprland.lua
-- DESCRIPCIÓN: Punto de entrada de Hyprland. Importa de forma modular todos
--              los archivos ubicados dentro de la carpeta `config/`.
--
-- CÓMO FUNCIONA:
-- Cada `require("config.nombre_archivo")` carga el archivo `~/.config/hypr/config/nombre_archivo.lua`.
-- Si creas un archivo nuevo (por ejemplo `config/mis_reglas.lua`), solo agrega
-- aquí abajo: `require("config.mis_reglas")`
-- ============================================================================

-- 1. Aplicaciones predeterminadas (terminal, gestor de archivos, menú Quickshell)
require("config.programs")

-- 2. Pantallas y monitores
require("config.monitors")

-- 3. Variables de entorno y programas de inicio automático (Autostart)
require("config.autostart")

-- 4. Apariencia visual, bordes, desenfoque (blur), animaciones y layouts
require("config.look_and_feel")

-- 5. Teclado (latam), ratón, touchpad y gestos
require("config.input")

-- 6. Atajos de teclado (Keybindings), multimedia y capturas de pantalla
require("config.keybinds")

-- 7. Reglas de ventanas, espacios de trabajo y permisos
require("config.rules")

-- 8. Botones de ventana funcionales: minimizar / maximizar / cerrar
require("config.window_controls")
