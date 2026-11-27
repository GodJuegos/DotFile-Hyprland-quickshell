#!/usr/bin/env bash
# =============================================================================
# Recuperador de sesión Antigravity + proyectos asociados
# =============================================================================
# Uso:
#   ./restore-session.sh                         -> Busca session-*.zip en esta carpeta
#   ./restore-session.sh ruta/al/session.zip     -> Restaura el zip indicado
#   ./restore-session.sh --clone-projects [zip]  -> También clona los proyectos si faltan
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGY_DIR="${ANTIGRAVITY_HOME:-$HOME/.gemini/antigravity}"
CLONE_PROJECTS=false
ZIP_PATH=""

for arg in "$@"; do
    case "$arg" in
        --clone-projects) CLONE_PROJECTS=true ;;
        -h|--help)
            echo "Uso: ./restore-session.sh [--clone-projects] [ruta/session.zip]"
            exit 0
            ;;
        *)
            ZIP_PATH="$arg"
            ;;
    esac
done

if [[ -z "$ZIP_PATH" ]]; then
    ZIP_PATH="$(find "$SCRIPT_DIR" -maxdepth 1 -name 'session-*.zip' | head -n 1 || true)"
fi

if [[ -z "$ZIP_PATH" || ! -f "$ZIP_PATH" ]]; then
    echo "Error: No se encontró ningún archivo session-*.zip en $SCRIPT_DIR"
    exit 1
fi

echo "==> Restaurando sesión de Antigravity desde: $ZIP_PATH"
echo "==> Destino Antigravity:                   $AGY_DIR"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

python3 - "$ZIP_PATH" "$TMP_DIR" "$AGY_DIR" "$CLONE_PROJECTS" <<'PYEOF'
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import zipfile

zip_path, tmp_dir, agy_dir, clone_flag = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "true"
current_home = os.path.expanduser("~")

with zipfile.ZipFile(zip_path, "r") as zf:
    zf.extractall(tmp_dir)

for sub in ("conversations", "annotations", "chapter_titles", "brain"):
    src = os.path.join(tmp_dir, sub)
    if not os.path.isdir(src):
        continue
    dst = os.path.join(agy_dir, sub)
    os.makedirs(dst, exist_ok=True)
    for root, dirs, files in os.walk(src):
        rel = os.path.relpath(root, src)
        target_root = dst if rel == "." else os.path.join(dst, rel)
        os.makedirs(target_root, exist_ok=True)
        for f in files:
            src_file = os.path.join(root, f)
            dst_file = os.path.join(target_root, f)
            if os.path.exists(dst_file):
                shutil.copy2(dst_file, dst_file + ".bak")
            shutil.copy2(src_file, dst_file)

manifest = {}
manifest_path = os.path.join(tmp_dir, "projects-manifest.json")
if os.path.isfile(manifest_path):
    with open(manifest_path, "r", encoding="utf-8") as mf:
        manifest = json.load(mf)

source_home = manifest.get("source_home", "")

# Registra la sesión en conversation_summaries.db para que aparezca en Antigravity con su proyecto
sum_src = os.path.join(tmp_dir, "summary.db")
sum_dst = os.path.join(agy_dir, "conversation_summaries.db")
if os.path.isfile(sum_src):
    s_in = sqlite3.connect(sum_src)
    row = s_in.execute("SELECT * FROM conversation_summaries LIMIT 1").fetchone()
    if row:
        cols = [d[0] for d in s_in.execute("SELECT * FROM conversation_summaries LIMIT 0").description]
        row_list = list(row)
        if source_home and source_home != current_home:
            for idx, col in enumerate(cols):
                if col in ("workspace_uris", "app_data_dir") and isinstance(row_list[idx], str):
                    row_list[idx] = row_list[idx].replace(source_home, current_home)

        os.makedirs(agy_dir, exist_ok=True)
        s_out = sqlite3.connect(sum_dst)
        has_table = s_out.execute(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='conversation_summaries'"
        ).fetchone()
        if not has_table:
            schema = s_in.execute(
                "SELECT sql FROM sqlite_master WHERE type='table' AND name='conversation_summaries'"
            ).fetchone()
            if schema and schema[0]:
                s_out.execute(schema[0])
        placeholders = ",".join(["?"] * len(row_list))
        s_out.execute(f"INSERT OR REPLACE INTO conversation_summaries VALUES ({placeholders})", row_list)
        s_out.commit()
        s_out.close()
        print("    [OK] Sesión indexada en conversation_summaries.db")
    s_in.close()

if manifest:
    print(f"==> Sesión ID: {manifest.get('session_id', 'desconocida')}")
    for proj in manifest.get("projects", []):
        target_dir = os.path.expanduser(proj.get("path", ""))
        remote = proj.get("git_remote", "")
        if target_dir and os.path.isdir(target_dir):
            print(f"    [OK] Proyecto existente: {target_dir}")
        elif target_dir and remote and clone_flag:
            os.makedirs(os.path.dirname(target_dir), exist_ok=True)
            print(f"    [CLONANDO] {remote} -> {target_dir}")
            subprocess.run(["git", "clone", remote, target_dir], check=False)
        else:
            print(f"    [FALTA] {target_dir} (remote: {remote or 'local'})")
            if remote:
                print(f"            Ejecuta con --clone-projects o: git clone {remote} {target_dir}")
PYEOF

echo "==> ¡Sesión de Antigravity restaurada correctamente!"
echo "    Reinicia Antigravity IDE para ver la conversación y su proyecto."
