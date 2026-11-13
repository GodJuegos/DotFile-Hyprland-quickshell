# Plan de Instalación y Lista de Dependencias (`DotFile-Hyprland-quickshell`)

Este documento sirve como guía técnica para que cualquier IA o desarrollador prepare, empaquete o ejecute un instalador en una máquina nueva (Arch Linux / derivados) aplicando exactamente el mismo entorno **Hyprland (Lua) + Quickshell (Liquid Glass)**.

---

## 1. Archivos que DEBEN subirse al repositorio

Para que el entorno funcione sin errores al clonar e instalar en otra máquina, el repositorio debe incluir:

1. **`hypr/`** (copiado desde `~/.config/hypr/`):
   - `hyprland.lua` (punto de entrada modular)
   - `config/*.lua` (`programs.lua`, `monitors.lua`, `autostart.lua`, `look_and_feel.lua`, `input.lua`, `keybinds.lua`, `rules.lua`, `window_controls.lua`)
2. **`quickshell/`** (copiado desde `~/.config/quickshell/`):
   - `shell.qml`, `settings.json`, `wallpaper_state.json`
   - `bar/` (`Bar.qml`, `TopBar.qml`, `applaucher/`, `modules/*.qml`, `modules/qmldir`)
   - `components/` (`LiquidCapsule.qml`, `LiquidHoldButton.qml`, `WaterFill.qml`, `EnergyBeams.qml`, `qmldir`)
   - `services/` (`ConfigService.qml`, `DateTimeService.qml`, `NotificationService.qml`, `ThemeService.qml`, `WallpaperService.qml`, `qmldir`)
   - `assets/shaders/` (`liquid_glass.frag`, `liquid_beams_clipped.frag`)
   - **`assets/videos/welcome.mp4`** (video de bienvenida al entrar a Hyprland; indispensable para que `WelcomeSplash.qml` no falle)
   - **`scripts/switch_user.sh`** (debe quedar con permiso de ejecución `chmod +x` para el cambio de usuario en GDM)
3. **`wallpapers/`**:
   - Al menos un fondo predeterminado (ej. `wallpapers/fondo4.jpg`) para que el fondo y la paleta adaptativa Matugen inicien sin rutas rotas.
4. **`install.sh`** (ejecutable de instalación).

---

## 2. Dependencias del sistema requeridas (Arch Linux)

### Paquetes oficiales (`pacman`)
- **Video de bienvenida y fondos animados (`QtMultimedia`)**:
  - `qt6-multimedia`
  - `qt6-multimedia-ffmpeg`
  - `ffmpeg` (miniaturas de video y análisis de color en `WallpaperService.qml`)
- **Procesamiento interno de scripts QML**:
  - `python` (usado por `WallpaperService.qml` para paleta Matugen y `SystemMonitorMenu.qml`)
- **Controles de hardware, audio, red y energía**:
  - `playerctl` (controles multimedia MPRIS en `AudioMenu.qml` y `ControlCenterMenu.qml`)
  - `wireplumber` (provee `wpctl` para atajos de volumen en `keybinds.lua`)
  - `brightnessctl` (control de brillo en `keybinds.lua` y `ControlCenterMenu.qml`)
  - `networkmanager` (provee `nmcli` en `ControlCenterMenu.qml`)
  - `bluez-utils` (provee `bluetoothctl` en `ControlCenterMenu.qml` y `AudioMenu.qml`)
  - `power-profiles-daemon` (provee `powerprofilesctl` en `ControlCenterMenu.qml` y `LockScreen.qml`)
- **Capturas de pantalla y utilidades de escritorio**:
  - `grim`, `slurp`, `satty`
  - `kitty` (terminal predeterminada en `programs.lua`)
  - `nemo` (gestor de archivos predeterminado en `programs.lua`)
  - `libnotify` (`notify-send`)
  - `yad`
- **Tipografías e iconos**:
  - `adwaita-fonts` (fuente principal `Adwaita Sans` / `Adwaita Mono` en `ThemeService.qml`)
  - `noto-fonts`, `noto-fonts-emoji`
  - `adwaita-icon-theme`, `adwaita-cursors`
- **Gestor de sesión / bloqueo**:
  - `gdm` (para cambio de usuario mediante `org.gnome.DisplayManager.LocalDisplayFactory.CreateTransientDisplay` en `scripts/switch_user.sh`)
  - `xdg-desktop-portal-hyprland`

### Paquetes AUR (`yay` / `paru`)
- `hyprland-git` (con soporte de configuración Lua `hyprland.lua`)
- `quickshell-git`

---

## 3. Consideraciones críticas para el ejecutable de instalación (`install.sh`)

1. **Cero rutas absolutas con nombre de usuario fijo**:
   - `wallpaper_state.json` debe generarse dinámicamente usando `$HOME` del usuario que instala (ej. `"$HOME/Imágenes/wallaper/fondo4.jpg"`), nunca `/home/hyprdev/...`.
   - Los módulos QML deben leer `Quickshell.env("USER")` (ya aplicado en `TopBar.qml`, `LockScreen.qml`, `WelcomeSplash.qml`, `UserSwitchOverlay.qml`).
2. **Respaldo automático antes de sobrescribir**:
   - Si ya existen `~/.config/hypr` o `~/.config/quickshell`, moverlos a `*.backup-YYYYMMDD-HHMMSS` antes de copiar los nuevos.
3. **Permisos de ejecución**:
   - Aplicar `chmod +x ~/.config/quickshell/scripts/switch_user.sh` tras copiar.
4. **Monitores (`hypr/config/monitors.lua`)**:
   - Verificar que `monitors.lua` tenga una regla genérica o adaptativa si la nueva máquina usa otro nombre de salida (ej. `eDP-1`, `DP-1`, `HDMI-A-1`).
5. **Servicios systemd recomendados en máquina nueva**:
   - Habilitar `NetworkManager`, `bluetooth` (si hay BT), `power-profiles-daemon` y `gdm` (`systemctl enable --now ...`).
6. **Prueba rápida post-instalación**:
   - Iniciar sesión en Hyprland desde GDM -> debe reproducirse `welcome.mp4` con `"Bienvenido"` + usuario.
   - Ejecutar `quickshell ipc call welcome show` para verificar el reproductor manualmente.
