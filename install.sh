#!/usr/bin/env bash
# =============================================================================
# Instalador de DotFile-Hyprland-quickshell (Estilo Liquid Glass)
# =============================================================================
# Uso:
#   ./install.sh                -> Instala configs, video de bienvenida y fondo
#   ./install.sh --install-deps -> Instala dependencias en Arch Linux + configs + zram
#   ./install.sh --optimize     -> Configura zram (swap comprimido en RAM) y limpia caché QML
#   ./install.sh --with-aarambh -> También ejecuta install-aarambh.sh (requiere sudo)
#   Se pueden combinar: ./install.sh --install-deps --with-aarambh
# =============================================================================

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
WALLPAPER_DIR="$HOME/Imágenes/wallaper"
BACKUP_SUFFIX="backup-$(date +%Y%m%d-%H%M%S)"

INSTALL_DEPS=false
WITH_AARAMBH=false
OPTIMIZE=false

for arg in "$@"; do
    case "$arg" in
        --install-deps)
            INSTALL_DEPS=true
            OPTIMIZE=true
            ;;
        --optimize) OPTIMIZE=true ;;
        --with-aarambh) WITH_AARAMBH=true ;;
        -h|--help)
            echo "Uso: ./install.sh [--install-deps] [--optimize] [--with-aarambh]"
            exit 0
            ;;
        *)
            echo "Opción desconocida: $arg"
            echo "Uso: ./install.sh [--install-deps] [--optimize] [--with-aarambh]"
            exit 1
            ;;
    esac
done

apply_ram_optimizations() {
    echo "==> Aplicando optimizaciones de RAM y rendimiento..."

    # 1. Limpia caché QML/Quickshell acumulada
    rm -rf "$HOME/.cache/quickshell" "$HOME/.cache/qmlcache" 2>/dev/null || true

    # 2. Configura zram (swap comprimido en RAM con zstd) en Arch/systemd
    if command -v systemctl >/dev/null 2>&1; then
        if ! command -v zram-generator >/dev/null 2>&1 && [[ ! -x /usr/lib/systemd/system-generators/zram-generator ]]; then
            if command -v pacman >/dev/null 2>&1; then
                echo "    - Instalando zram-generator..."
                sudo pacman -S --needed --noconfirm zram-generator
            fi
        fi

        if [[ -x /usr/lib/systemd/system-generators/zram-generator ]] || command -v zram-generator >/dev/null 2>&1; then
            echo "    - Configurando /etc/systemd/zram-generator.conf (zstd, 50% RAM)..."
            sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'ZRAM_EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
ZRAM_EOF

            echo "    - Ajustando sysctl para zram (/etc/sysctl.d/99-zram.conf)..."
            sudo tee /etc/sysctl.d/99-zram.conf >/dev/null <<'SYSCTL_EOF'
vm.swappiness = 180
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
vm.page-cluster = 0
SYSCTL_EOF

            sudo sysctl --system >/dev/null 2>&1 || true
            sudo systemctl daemon-reload
            sudo systemctl start systemd-zram-setup@zram0.service >/dev/null 2>&1 || true
            echo "    - zram activo:"
            swapon --show || true
        fi
    fi
}

echo "==> Instalando DotFile-Hyprland-quickshell para el usuario: $USER"

if $INSTALL_DEPS; then
    echo "==> Verificando/instalando dependencias (Arch Linux)..."
    PKGS=(
        qt6-multimedia
        qt6-multimedia-ffmpeg
        ffmpeg
        python
        playerctl
        wireplumber
        brightnessctl
        networkmanager
        bluez-utils
        power-profiles-daemon
        grim
        slurp
        satty
        kitty
        nemo
        adwaita-fonts
        adwaita-icon-theme
        adwaita-cursors
        noto-fonts
        noto-fonts-emoji
        libnotify
        yad
        xdg-desktop-portal-hyprland
        zram-generator
    )
    if command -v pacman >/dev/null 2>&1; then
        sudo pacman -S --needed --noconfirm "${PKGS[@]}"
    fi
    if command -v yay >/dev/null 2>&1; then
        yay -S --needed --noconfirm hyprland-git quickshell-git || true
    elif command -v paru >/dev/null 2>&1; then
        paru -S --needed --noconfirm hyprland-git quickshell-git || true
    else
        echo "Nota: Asegúrate de tener instalados 'hyprland-git' y 'quickshell-git' desde AUR."
    fi

    # Habilita servicios clave si systemd está disponible
    if command -v systemctl >/dev/null 2>&1; then
        for svc in NetworkManager power-profiles-daemon; do
            if systemctl list-unit-files "${svc}.service" >/dev/null 2>&1; then
                sudo systemctl enable --now "${svc}.service" >/dev/null 2>&1 || true
            fi
        done
    fi
fi

mkdir -p "$CONFIG_DIR" "$WALLPAPER_DIR"

# Respaldo seguro de configuraciones previas
for dir in hypr quickshell; do
    if [[ -e "$CONFIG_DIR/$dir" ]]; then
        echo "==> Respaldando $CONFIG_DIR/$dir -> $CONFIG_DIR/${dir}.${BACKUP_SUFFIX}"
        mv "$CONFIG_DIR/$dir" "$CONFIG_DIR/${dir}.${BACKUP_SUFFIX}"
    fi
done

# Copia de archivos de Hyprland y Quickshell (incluye assets/videos/welcome.mp4)
echo "==> Copiando configuración de Hyprland y Quickshell..."
cp -a "$REPO_DIR/hypr" "$CONFIG_DIR/hypr"
cp -a "$REPO_DIR/quickshell" "$CONFIG_DIR/quickshell"

# Permisos de ejecución para todos los scripts de Quickshell
if [[ -d "$CONFIG_DIR/quickshell/scripts" ]]; then
    chmod +x "$CONFIG_DIR/quickshell/scripts/"*.sh 2>/dev/null || true
fi

# Fondo de pantalla predeterminado para aplicar el mismo estilo Liquid Glass sin errores
if [[ -f "$REPO_DIR/wallpapers/fondo4.jpg" ]]; then
    cp -a "$REPO_DIR/wallpapers/fondo4.jpg" "$WALLPAPER_DIR/fondo4.jpg"
fi

# Genera wallpaper_state.json adaptado al $HOME del usuario actual
cat > "$CONFIG_DIR/quickshell/wallpaper_state.json" <<EOF
{
  "wallpaperDir": "$WALLPAPER_DIR",
  "currentWallpaper": "$WALLPAPER_DIR/fondo4.jpg",
  "currentIsVideo": false
}
EOF

if $OPTIMIZE; then
    apply_ram_optimizations
fi

if $WITH_AARAMBH && [[ -x "$REPO_DIR/install-aarambh.sh" ]]; then
    echo "==> Ejecutando instalador del tema de arranque Aarambh..."
    sudo "$REPO_DIR/install-aarambh.sh"
fi

echo "==> ¡Instalación completada!"
echo "    - Hyprland:  $CONFIG_DIR/hypr"
echo "    - Quickshell:$CONFIG_DIR/quickshell"
if [[ -f "$CONFIG_DIR/quickshell/assets/videos/welcome.mp4" ]]; then
    echo "    - Video:     $CONFIG_DIR/quickshell/assets/videos/welcome.mp4 (OK)"
else
    echo "    - Aviso:     No se encontró welcome.mp4 en assets/videos/"
fi
echo "    - Wallpaper: $WALLPAPER_DIR/fondo4.jpg"

# Si Hyprland está activo, recarga Quickshell para aplicar el estilo al instante
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v quickshell >/dev/null 2>&1; then
    echo "==> Reiniciando Quickshell en la sesión actual..."
    pkill -x quickshell >/dev/null 2>&1 || true
    nohup quickshell >/dev/null 2>&1 &
    echo "    - Puedes probar el video de bienvenida con: quickshell ipc call welcome show"
fi
