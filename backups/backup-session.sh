#!/usr/bin/env bash
# =============================================================================
# Generador de backup comprimido (.zip) de sesión Antigravity + proyectos
# =============================================================================
# Uso:
#   ./backup-session.sh [SESSION_ID]
#   Por defecto respalda la sesión: 68cbe8b6-e801-42b2-a96d-bc3d299ec712
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
AGY_DIR="${ANTIGRAVITY_HOME:-$HOME/.gemini/antigravity}"
SESSION_ID="${1:-68cbe8b6-e801-42b2-a96d-bc3d299ec712}"
OUT_ZIP="$SCRIPT_DIR/session-${SESSION_ID}.zip"

echo "==> Creando backup de sesión: $SESSION_ID"

python3 - "$AGY_DIR" "$SESSION_ID" "$OUT_ZIP" "$SCRIPT_DIR" "$REPO_DIR" <<'PYEOF'
import json
import os
import sqlite3
import sys
import tempfile
import zipfile
from datetime import datetime, timezone

agy_dir, session_id, out_zip, script_dir, repo_dir = sys.argv[1:6]

with tempfile.TemporaryDirectory() as tmp:
    # 1. Copia limpia de la base SQLite (sin archivos -wal/-shm gigantes)
    db_src = os.path.join(agy_dir, "conversations", f"{session_id}.db")
    db_tmp = os.path.join(tmp, f"{session_id}.db")
    if os.path.isfile(db_src):
        src_conn = sqlite3.connect(f"file:{db_src}?mode=ro", uri=True)
        dst_conn = sqlite3.connect(db_tmp)
        with dst_conn:
            src_conn.backup(dst_conn)
        dst_conn.close()
        src_conn.close()

    # 2. Manifiesto de proyectos asociados
    manifest = {
        "session_id": session_id,
        "created_at": datetime.now(timezone.utc).isoformat(),
        "projects": [
            {
                "name": "config",
                "path": "~/.config",
                "git_remote": ""
            },
            {
                "name": "DotFile-Hyprland-quickshell",
                "path": "~/Proyectos/DotFile-Hyprland-quickshell",
                "git_remote": "https://github.com/GodJuegos/DotFile-Hyprland-quickshell.git"
            }
        ]
    }
    manifest_tmp = os.path.join(tmp, "projects-manifest.json")
    with open(manifest_tmp, "w", encoding="utf-8") as mf:
        json.dump(manifest, mf, indent=2, ensure_ascii=False)

    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        if os.path.isfile(db_tmp):
            zf.write(db_tmp, f"conversations/{session_id}.db")

        ann_src = os.path.join(agy_dir, "annotations", f"{session_id}.pbtxt")
        if os.path.isfile(ann_src):
            zf.write(ann_src, f"annotations/{session_id}.pbtxt")

        brain_src = os.path.join(agy_dir, "brain", session_id)
        if os.path.isdir(brain_src):
            for root, _, files in os.walk(brain_src):
                for f in files:
                    full = os.path.join(root, f)
                    rel = os.path.relpath(full, brain_src)
                    zf.write(full, os.path.join("brain", session_id, rel))

        zf.write(manifest_tmp, "projects-manifest.json")

        restore_sh = os.path.join(script_dir, "restore-session.sh")
        if os.path.isfile(restore_sh):
            zf.write(restore_sh, "restore-session.sh")

size_kb = os.path.getsize(out_zip) / 1024
print(f"==> Backup generado: {out_zip} ({size_kb:.1f} KiB)")
PYEOF
