#!/usr/bin/env bash
# ~/.config/quickshell/scripts/switch_user.sh
# =============================================================================
# CÓMO FUNCIONA EL CAMBIO DE USUARIO:
# 1. Si se pasa un nombre de usuario como argumento ($1), busca en `loginctl`
#    si ya tiene una sesión gráfica abierta (`class=user`) y salta directo a ella.
# 2. Si no se pasa usuario (flujo normal desde PowerMenu) o no tiene sesión,
#    llama por D-Bus a GDM (`CreateTransientDisplay`) para abrir una pantalla de
#    inicio de sesión temporal sin cerrar ni perder tu sesión actual de Hyprland.
# 3. Como respaldo, intenta `dm-tool switch-to-greeter` (LightDM) o notifica.
# =============================================================================

set -u

TARGET_USER="${1:-}"

# Si se indicó un usuario y ya tiene sesión gráfica activa, cambia directo a ella
if [ -n "$TARGET_USER" ]; then
    EXISTING_SESSION=$(loginctl list-sessions --no-legend | awk -v u="$TARGET_USER" '$3 == u && $5 == "user" {print $1; exit}')
    if [ -n "$EXISTING_SESSION" ]; then
        loginctl activate "$EXISTING_SESSION" && exit 0
    fi
fi

# GDM: crea o muestra la pantalla de selección de usuario (greeter) sin cerrar la sesión actual
if gdbus call --system \
    --dest org.gnome.DisplayManager \
    --object-path /org/gnome/DisplayManager/LocalDisplayFactory \
    --method org.gnome.DisplayManager.LocalDisplayFactory.CreateTransientDisplay >/dev/null 2>&1; then
    exit 0
fi

# Respaldo para LightDM si estuviera instalado
if command -v dm-tool >/dev/null 2>&1; then
    dm-tool switch-to-greeter && exit 0
fi

notify-send -u normal "Cambio de usuario" "No se pudo abrir el selector de usuarios de GDM."
exit 1
