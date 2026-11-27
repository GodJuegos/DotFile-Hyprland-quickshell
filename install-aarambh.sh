#!/usr/bin/env bash
# =============================================================================
# Instalador automatizado de Aarambh (UEFI Boot Manager) con tema "accordion"
# =============================================================================
# Repositorio oficial de Aarambh: https://github.com/NarkAgni/aarambh
# Mantiene GRUB intacto como respaldo en segundo lugar del BootOrder UEFI.
#
# Uso:
#   ./install-aarambh.sh                 -> Valida UEFI, compila e instala Aarambh (accordion)
#   ./install-aarambh.sh --update-grub   -> También habilita os-prober y regenera grub.cfg
#   AARAMBH_THEME=accordion ./install-aarambh.sh
# =============================================================================

set -euo pipefail

AARAMBH_REPO="https://github.com/NarkAgni/aarambh.git"
AARAMBH_DIR="${AARAMBH_CACHE_DIR:-$HOME/.cache/aarambh}"
THEME="${AARAMBH_THEME:-accordion}"
UPDATE_GRUB=false
NON_INTERACTIVE=false
ESP_MOUNT=""

for arg in "$@"; do
    case "$arg" in
        --update-grub) UPDATE_GRUB=true ;;
        --yes|-y) NON_INTERACTIVE=true ;;
        --help|-h)
            echo "Uso: $0 [--update-grub] [--yes]"
            exit 0
            ;;
        *)
            echo "Opción desconocida: $arg" >&2
            exit 1
            ;;
    esac
done

on_error() {
    local exit_code=$?
    local line_no=$1
    echo "" >&2
    echo "ERROR: Falló install-aarambh.sh en la línea $line_no (código $exit_code)." >&2
    echo "       No se eliminó GRUB; tu arranque de respaldo sigue intacto." >&2
    exit "$exit_code"
}
trap 'on_error $LINENO' ERR

echo "==> [1/6] Validando requisitos del sistema (x86_64 + UEFI 64-bit)..."

ARCH="$(uname -m)"
if [[ "$ARCH" != "x86_64" ]]; then
    echo "ERROR: Arquitectura '$ARCH' no soportada. Se requiere x86_64." >&2
    exit 1
fi

if [[ ! -d /sys/firmware/efi ]]; then
    echo "ERROR: El sistema arrancó en Legacy BIOS (no existe /sys/firmware/efi)." >&2
    echo "       Abortando para no dañar tu instalación actual de GRUB." >&2
    exit 1
fi

if [[ -f /sys/firmware/efi/fw_platform_size ]]; then
    FW_SIZE="$(cat /sys/firmware/efi/fw_platform_size)"
    if [[ "$FW_SIZE" != "64" ]]; then
        echo "ERROR: Firmware UEFI de ${FW_SIZE} bits detectado. Se requiere UEFI de 64 bits." >&2
        exit 1
    fi
fi

# Solicitar y validar sudo al inicio
sudo -v

detect_esp() {
    for mnt in /boot/efi /efi /boot; do
        if findmnt -rn "$mnt" >/dev/null 2>&1; then
            local fstype
            fstype="$(findmnt -rn -o FSTYPE "$mnt" || true)"
            if [[ "$fstype" == "vfat" || -d "$mnt/EFI" ]]; then
                ESP_MOUNT="$mnt"
                return 0
            fi
        fi
    done
    return 1
}

if ! detect_esp; then
    echo "WARN: No se detectó partición EFI montada en /boot/efi, /efi o /boot. Intentando 'sudo mount -a'..."
    sudo mount -a || true
    if ! detect_esp; then
        echo "ERROR: No hay partición EFI (ESP) montada en /boot/efi, /efi ni /boot." >&2
        echo "Particiones vfat/EFI detectadas en el sistema:" >&2
        lsblk -f | grep -iE "vfat|efi|NAME" >&2 || true
        echo "Móntala (ej. sudo mount /dev/nvme0n1p1 /boot/efi) y vuelve a ejecutar." >&2
        exit 1
    fi
fi

AVAIL_MB="$(df -BM --output=avail "$ESP_MOUNT" | tail -n 1 | tr -dc '0-9')"
if [[ -n "$AVAIL_MB" && "$AVAIL_MB" -lt 10 ]]; then
    echo "ERROR: Espacio insuficiente en $ESP_MOUNT (${AVAIL_MB} MB libres, mínimo recomendado 10 MB)." >&2
    exit 1
fi
echo "    - Partición EFI detectada: $ESP_MOUNT (${AVAIL_MB:-?} MB libres)"

# Comprobar Secure Boot
SB_ACTIVE=false
if command -v mokutil >/dev/null 2>&1; then
    if mokutil --sb-state 2>/dev/null | grep -qi "SecureBoot enabled"; then
        SB_ACTIVE=true
    fi
elif ls /sys/firmware/efi/efivars/SecureBoot-* >/dev/null 2>&1; then
    SB_VAL="$(od -An -tx1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-* 2>/dev/null | tr -d ' \n' || true)"
    if [[ "$SB_VAL" == "01" ]]; then
        SB_ACTIVE=true
    fi
fi

if $SB_ACTIVE; then
    if ! find "$ESP_MOUNT/EFI" -maxdepth 3 -iname "shim*.efi" 2>/dev/null | grep -q .; then
        echo "ADVERTENCIA: Secure Boot está ACTIVO y no se encontró shim*.efi en $ESP_MOUNT/EFI." >&2
        echo "             Aarambh sin firma puede ser bloqueado por Secure Boot al cambiar BootOrder." >&2
        if ! $NON_INTERACTIVE; then
            read -r -p "¿Deseas continuar de todas formas? [y/N]: " ans
            if [[ ! "$ans" =~ ^[YySs]$ ]]; then
                echo "Cancelado por el usuario. GRUB sigue intacto."
                exit 1
            fi
        fi
    fi
fi

echo "==> [2/6] Instalando dependencias de compilación..."
if command -v pacman >/dev/null 2>&1; then
    PKGS=(gnu-efi gcc make efibootmgr git curl)
    if $UPDATE_GRUB; then
        PKGS+=(os-prober)
    fi
    sudo pacman -S --needed --noconfirm "${PKGS[@]}"
elif command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update
    sudo apt-get install -y gnu-efi build-essential efibootmgr git curl
elif command -v dnf >/dev/null 2>&1; then
    sudo dnf install -y gnu-efi-devel gcc make efibootmgr git curl
else
    echo "ERROR: Gestor de paquetes no soportado automáticamente. Instala: gnu-efi gcc make efibootmgr git curl" >&2
    exit 1
fi

echo "==> [3/6] Clonando/actualizando Aarambh en $AARAMBH_DIR..."
mkdir -p "$(dirname "$AARAMBH_DIR")"
if [[ -d "$AARAMBH_DIR/.git" ]]; then
    git -C "$AARAMBH_DIR" pull --ff-only || {
        echo "WARN: No se pudo hacer fast-forward; reclonando en limpio..."
        rm -rf "$AARAMBH_DIR"
        git clone --depth 1 "$AARAMBH_REPO" "$AARAMBH_DIR"
    }
else
    rm -rf "$AARAMBH_DIR"
    git clone --depth 1 "$AARAMBH_REPO" "$AARAMBH_DIR"
fi

echo "==> [4/6] Compilando Aarambh (sin tocar $ESP_MOUNT todavía)..."
cd "$AARAMBH_DIR"
make clean >/dev/null 2>&1 || true
if ! make; then
    echo "" >&2
    echo "ERROR: Falló la compilación de Aarambh." >&2
    echo "  - Si indica 'crt0-efi-x86_64.o' o 'elf_x86_64_efi.lds not found': verifica el paquete 'gnu-efi'." >&2
    echo "  - Si indica error de 'stb_image.h'/'stb_truetype.h': verifica conexión a internet o 'third_party/stb/'." >&2
    exit 1
fi

echo "==> [5/6] Instalando Aarambh con el tema '$THEME' (GRUB queda como respaldo)..."
sudo make install THEME="$THEME"

sync_windows_efi() {
    local target_efi="$ESP_MOUNT/EFI/Microsoft/Boot/bootmgfw.efi"
    local conf_file="$ESP_MOUNT/EFI/aarambh/aarambh.conf"
    local esp_source
    esp_source="$(findmnt -rn -o SOURCE "$ESP_MOUNT" || true)"

    if sudo test -f "$target_efi"; then
        return 0
    fi

    echo "==> Buscando Windows Boot Manager en otras particiones EFI..."
    while IFS= read -r part; do
        [[ -z "$part" || "$part" == "$esp_source" ]] && continue

        local existing_mnt=""
        local tmp_mnt=""
        local src_mnt=""
        existing_mnt="$(findmnt -rn -S "$part" -o TARGET 2>/dev/null | head -n1 || true)"

        if [[ -n "$existing_mnt" ]]; then
            src_mnt="$existing_mnt"
        else
            tmp_mnt="$(mktemp -d)"
            if sudo mount -o ro "$part" "$tmp_mnt" 2>/dev/null; then
                src_mnt="$tmp_mnt"
            else
                rmdir "$tmp_mnt" 2>/dev/null || true
                continue
            fi
        fi

        if sudo test -f "$src_mnt/EFI/Microsoft/Boot/bootmgfw.efi"; then
            echo "    - Encontrado en $part; copiando EFI/Microsoft a $ESP_MOUNT/EFI/..."
            sudo cp -r "$src_mnt/EFI/Microsoft" "$ESP_MOUNT/EFI/"
            if [[ -n "$tmp_mnt" ]]; then
                sudo umount "$tmp_mnt" 2>/dev/null || true
                rmdir "$tmp_mnt" 2>/dev/null || true
            fi

            if sudo test -f "$conf_file" && ! sudo grep -q "bootmgfw.efi" "$conf_file"; then
                sudo python3 - "$conf_file" <<'PYEOF'
import sys
p = sys.argv[1]
txt = open(p).read()
win = "entry Windows   | \\EFI\\Microsoft\\Boot\\bootmgfw.efi | logos/windows.png | backgrounds/windows.jpg | windows | #0078d4\n"
if "entry Firmware" in txt:
    txt = txt.replace("entry Firmware", win + "entry Firmware", 1)
else:
    txt += "\n" + win
open(p, "w").write(txt)
PYEOF
                echo "    - Entrada 'Windows' agregada a $conf_file"
            fi
            return 0
        fi

        if [[ -n "$tmp_mnt" ]]; then
            sudo umount "$tmp_mnt" 2>/dev/null || true
            rmdir "$tmp_mnt" 2>/dev/null || true
        fi
    done < <(lsblk -rnpo NAME,FSTYPE | awk '$2 == "vfat" {print $1}')
}

sync_windows_efi

if $UPDATE_GRUB && [[ -f /etc/default/grub ]]; then
    echo "==> Actualizando configuración de respaldo de GRUB (os-prober)..."
    if grep -q "^#\?GRUB_DISABLE_OS_PROBER=" /etc/default/grub; then
        sudo sed -i 's/^#\?GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=false/' /etc/default/grub
    else
        echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub >/dev/null
    fi
    if command -v grub-mkconfig >/dev/null 2>&1 && [[ -d /boot/grub ]]; then
        sudo grub-mkconfig -o /boot/grub/grub.cfg
    fi
fi

echo "==> [6/6] Verificando instalación post-instalación..."
if [[ ! -f "$ESP_MOUNT/EFI/aarambh/aarambh.efi" ]]; then
    echo "ERROR: No se encontró $ESP_MOUNT/EFI/aarambh/aarambh.efi tras instalar." >&2
    exit 1
fi
echo "    - Binario EFI OK: $ESP_MOUNT/EFI/aarambh/aarambh.efi"

if command -v aarambh >/dev/null 2>&1; then
    echo "    - CLI instalada OK: $(command -v aarambh)"
else
    echo "WARN: El comando 'aarambh' no apareció en PATH." >&2
fi

if command -v efibootmgr >/dev/null 2>&1; then
    EFI_OUT="$(efibootmgr)"
    echo "$EFI_OUT" | grep -E "^BootOrder:|Aarambh|grub|endeavouros" || true
    FIRST_BOOT="$(echo "$EFI_OUT" | awk -F': ' '/^BootOrder:/ {print $2}' | cut -d',' -f1 | tr -d ' ')"
    AARAMBH_ID="$(echo "$EFI_OUT" | awk '/Aarambh/ {gsub(/Boot|\*/, "", $1); print $1; exit}')"
    if [[ -n "$AARAMBH_ID" && "$FIRST_BOOT" == "$AARAMBH_ID" ]]; then
        echo "    - BootOrder OK: Aarambh (Boot$AARAMBH_ID) está primero y GRUB se mantiene como respaldo."
    else
        echo "WARN: Verifica 'efibootmgr' manualmente para confirmar que Aarambh esté primero en BootOrder." >&2
    fi
fi

echo ""
echo "==> ¡Aarambh ($THEME) instalado correctamente!"
echo "    Para diagnosticar: aarambh-debug"
echo "    Para revertir:     sudo bash $AARAMBH_DIR/hooks/uninstall.sh"
