# DotFile-Hyprland-quickshell (Liquid Glass)

Configuración modular de **Hyprland (Lua)** + **Quickshell (QML)** con estética **Liquid Glass** translúcida, barra adaptativa, menú de energía con efecto agua, pantalla de bloqueo PAM, transición elegante de cambio de usuario en GDM y video de bienvenida al iniciar sesión.

## Características principales

- **Hyprland modular en Lua** (`hypr/hyprland.lua` + `hypr/config/*.lua`).
- **Shell Quickshell Liquid Glass** (`quickshell/`):
  - Barra superior/vertical adaptativa con colores Matugen según el fondo de pantalla.
  - **Video de bienvenida al entrar a Hyprland** (`WelcomeSplash.qml` + `assets/videos/welcome.mp4`): reproduce el video una vez por sesión mostrando `"Bienvenido"` y el nombre del usuario mientras el entorno termina de cargar.
  - **Cambio de usuario elegante** (`UserSwitchOverlay.qml` + `scripts/switch_user.sh`): cortina translúcida, bloqueo automático de la sesión actual (`LockScreen`) y cambio al selector de usuarios de GDM (`CreateTransientDisplay`).
  - Menú de energía con llenado de agua (`PowerMenu.qml`), Centro de Control, Audio, Notificaciones, Lanzador de aplicaciones y Selector de fondos (estáticos y video).

## Instalación rápida

```bash
git clone https://github.com/GodJuegos/DotFile-Hyprland-quickshell.git
cd DotFile-Hyprland-quickshell
chmod +x install.sh
./install.sh --install-deps
```

> Si ya tienes Hyprland y Quickshell instalados, puedes ejecutar simplemente `./install.sh`. El script respalda automáticamente cualquier `~/.config/hypr` o `~/.config/quickshell` previo con fecha y hora, copia el video de bienvenida y configura el fondo predeterminado para tu `$HOME`.

## Comandos útiles

- Probar el video de bienvenida manualmente:
  ```bash
  quickshell ipc call welcome show
  ```
