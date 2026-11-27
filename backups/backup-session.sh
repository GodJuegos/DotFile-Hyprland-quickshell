#!/usr/bin/env bash
# =============================================================================
# Generador de backup comprimido (.zip) de sesiones Antigravity + proyectos
# =============================================================================
# Uso:
#   ./backup-session.sh              -> Respalda TODAS las sesiones en zips individuales
#   ./backup-session.sh <SESSION_ID> -> Respalda solo la sesión indicada
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGY_DIR="${ANTIGRAVITY_HOME:-$HOME/.gemini/antigravity}"
TARGET_ID="${1:-all}"

python3 - "$AGY_DIR" "$TARGET_ID" "$SCRIPT_DIR" <<'PYEOF'
import glob
import json
import os
import sqlite3
import sys
import tempfile
import zipfile
from datetime import datetime, timezone

agy_dir, target_id, script_dir = sys.argv[1:4]

if target_id == "all":
    db_files = sorted(glob.glob(os.path.join(agy_dir, "conversations", "*.db")))
    session_ids = [os.path.splitext(os.path.basename(p))[0] for p in db_files]
else:
    session_ids = [target_id]

if not session_ids:
    print("No se encontraron sesiones para respaldar.")
    sys.exit(1)

sum_src = os.path.join(agy_dir, "conversation_summaries.db")
s_conn = sqlite3.connect(f"file:{sum_src}?mode=ro", uri=True) if os.path.isfile(sum_src) else None

for session_id in session_ids:
    out_zip = os.path.join(script_dir, f"session-{session_id}.zip")
    with tempfile.TemporaryDirectory() as tmp:
        # 1. Copia limpia de la base SQLite de la conversación (sin -wal/-shm)
        db_src = os.path.join(agy_dir, "conversations", f"{session_id}.db")
        db_tmp = os.path.join(tmp, f"{session_id}.db")
        if os.path.isfile(db_src):
            src_conn = sqlite3.connect(f"file:{db_src}?mode=ro", uri=True)
            dst_conn = sqlite3.connect(db_tmp)
            with dst_conn:
                src_conn.backup(dst_conn)
            dst_conn.close()
            src_conn.close()

        # 2. Exporta la fila de conversation_summaries.db para que Antigravity liste la sesión y su proyecto
        sum_tmp = os.path.join(tmp, "summary.db")
        workspace_uris = []
        title = ""
        if s_conn is not None:
            row = s_conn.execute(
                "SELECT * FROM conversation_summaries WHERE conversation_id = ?",
                (session_id,),
            ).fetchone()
            if row:
                cols = [d[0] for d in s_conn.execute("SELECT * FROM conversation_summaries LIMIT 0").description]
                col_map = dict(zip(cols, row))
                title = col_map.get("title", "")
                try:
                    workspace_uris = json.loads(col_map.get("workspace_uris") or "[]")
                except Exception:
                    workspace_uris = []

                schema = s_conn.execute(
                    "SELECT sql FROM sqlite_master WHERE type='table' AND name='conversation_summaries'"
                ).fetchone()
                out_s = sqlite3.connect(sum_tmp)
                if schema and schema[0]:
                    out_s.execute(schema[0])
                    placeholders = ",".join(["?"] * len(row))
                    out_s.execute(f"INSERT INTO conversation_summaries VALUES ({placeholders})", row)
                    out_s.commit()
                out_s.close()

        # 3. Manifiesto de proyectos asociados
        projects = []
        for uri in workspace_uris:
            path = uri.replace("file://", "")
            home = os.path.expanduser("~")
            rel_path = "~" + path[len(home):] if path.startswith(home) else path
            projects.append({
                "name": os.path.basename(path.rstrip("/")) or path,
                "path": rel_path,
                "git_remote": (
                    "https://github.com/GodJuegos/DotFile-Hyprland-quickshell.git"
                    if os.path.basename(path.rstrip("/")) in (".config", "DotFile-Hyprland-quickshell")
                    else ""
                ),
            })

        manifest = {
            "session_id": session_id,
            "title": title,
            "created_at": datetime.now(timezone.utc).isoformat(),
            "source_home": os.path.expanduser("~"),
            "workspace_uris": workspace_uris,
            "projects": projects,
        }
        manifest_tmp = os.path.join(tmp, "projects-manifest.json")
        with open(manifest_tmp, "w", encoding="utf-8") as mf:
            json.dump(manifest, mf, indent=2, ensure_ascii=False)

        with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
            if os.path.isfile(db_tmp):
                zf.write(db_tmp, f"conversations/{session_id}.db")
            if os.path.isfile(sum_tmp):
                zf.write(sum_tmp, "summary.db")

            ann_src = os.path.join(agy_dir, "annotations", f"{session_id}.pbtxt")
            if os.path.isfile(ann_src):
                zf.write(ann_src, f"annotations/{session_id}.pbtxt")

            ct_src = os.path.join(agy_dir, "chapter_titles", f"{session_id}.pb")
            if os.path.isfile(ct_src):
                zf.write(ct_src, f"chapter_titles/{session_id}.pb")

            brain_src = os.path.join(agy_dir, "brain", session_id)
            if os.path.isdir(brain_src):
                for root, dirs, files in os.walk(brain_src):
                    # Excluye archivos temporales grandes en scratch/ para mantener el zip apto para Git
                    dirs[:] = [d for d in dirs if d != "scratch"]
                    for f in files:
                        full = os.path.join(root, f)
                        rel = os.path.relpath(full, brain_src)
                        zf.write(full, os.path.join("brain", session_id, rel))

            zf.write(manifest_tmp, "projects-manifest.json")

            restore_sh = os.path.join(script_dir, "restore-session.sh")
            if os.path.isfile(restore_sh):
                zf.write(restore_sh, "restore-session.sh")

    size_mb = os.path.getsize(out_zip) / (1024 * 1024)
    max_part_bytes = 45 * 1024 * 1024  # < 100 MiB límite de GitHub
    if os.path.getsize(out_zip) > max_part_bytes:
        part_num = 1
        with open(out_zip, "rb") as src_f:
            while True:
                chunk = src_f.read(max_part_bytes)
                if not chunk:
                    break
                part_path = f"{out_zip}.part{part_num:03d}"
                with open(part_path, "wb") as pf:
                    pf.write(chunk)
                part_num += 1
        os.remove(out_zip)
        print(f"==> [{size_mb:6.2f} MiB -> {part_num - 1} partes <=45 MiB] {os.path.basename(out_zip)} | {title or '(sin título)'}")
    else:
        print(f"==> [{size_mb:6.2f} MiB] {os.path.basename(out_zip)} | {title or '(sin título)'}")

if s_conn is not None:
    s_conn.close()
PYEOF
