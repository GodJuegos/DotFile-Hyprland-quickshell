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

Si también quieres instalar el gestor de arranque Aarambh en el mismo paso:

```bash
./install.sh --install-deps --with-aarambh
```

Para aplicar las optimizaciones de RAM (`zram` comprimido con `zstd`, ajuste `sysctl` y limpieza de caché QML; también se ejecuta automáticamente con `--install-deps`):

```bash
./install.sh --optimize
```

> Si ya tienes Hyprland y Quickshell instalados, puedes ejecutar simplemente `./install.sh`. El script respalda automáticamente cualquier `~/.config/hypr` o `~/.config/quickshell` previo con fecha y hora, copia el video de bienvenida y configura el fondo predeterminado para tu `$HOME`.

### Video de bienvenida incluido

- **Ya viene incluido en el repositorio** en [`quickshell/assets/videos/welcome.mp4`](quickshell/assets/videos/welcome.mp4) y `./install.sh` lo instala automáticamente en `~/.config/quickshell/assets/videos/welcome.mp4` (junto con `qt6-multimedia` y `qt6-multimedia-ffmpeg` si usas `--install-deps`).
- Se reproduce automáticamente la primera vez que entras a Hyprland en cada sesión.
- Si deseas usar otro video propio, solo reemplaza ese archivo:
  ```bash
  cp /ruta/a/tu_video.mp4 ~/.config/quickshell/assets/videos/welcome.mp4
  ```

## Comandos útiles

- Probar el video de bienvenida manualmente:
  ```bash
  quickshell ipc call welcome show
  ```

## Gestor de arranque UEFI: Aarambh (`accordion`) + GRUB como respaldo

El script [`install-aarambh.sh`](install-aarambh.sh) clona [Aarambh](https://github.com/NarkAgni/aarambh), compila localmente e instala el tema **`accordion`** en la partición EFI manteniendo **GRUB intacto en segundo lugar** como respaldo:

```bash
chmod +x install-aarambh.sh
./install-aarambh.sh
```

Si además usas dual-boot con Windows y quieres regenerar GRUB con `os-prober`:

```bash
./install-aarambh.sh --update-grub
```

### Cómo diagnosticar o revertir Aarambh rápidamente

- **Diagnóstico:** `aarambh-debug`
- **Desinstalar Aarambh desde Linux:**
  ```bash
  sudo bash ~/.cache/aarambh/hooks/uninstall.sh
  ```
- **Volver a poner GRUB primero en UEFI:**
  ```bash
  efibootmgr
  sudo efibootmgr -o <ID_GRUB>,<ID_WINDOWS>
  ```
