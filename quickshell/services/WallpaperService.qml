// ~/.config/quickshell/services/WallpaperService.qml
// =============================================================================
// SERVICIO: WallpaperService (Carpeta Única Configurable + Filtro Estático/Animado + Matugen)
// =============================================================================
// Propósito:
//   1. Escanea UNA carpeta principal configurable (`wallpaperDir`, por defecto
//      `~/Imágenes/Wallpapers`) y separa automáticamente:
//        - `imageWallpapers`: Imágenes estáticas (.jpg, .jpeg, .png, .webp)
//          -> Modo óptimo (sin reproductor de video, 0% CPU).
//        - `videoWallpapers`: Fondos animados (.mp4, .mkv, .webm, .mov, .gif)
//          -> Reproducción fluida en bucle con `QtMultimedia`.
//   2. Permite cambiar `wallpaperDir` en caliente y guarda `wallpaperDir`,
//      `currentWallpaper` y `currentIsVideo` en `wallpaper_state.json`.
//   3. Extrae paleta de color y luminancia estilo Matugen con `ffmpeg` + `python3`
//      tanto de imágenes como del primer frame de videos para adaptar la barra.
//   4. Genera miniaturas en `~/.cache/qs-wall-thumbs/` para los videos del carrusel.
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Dejan de cargarse y cambiarse los fondos estáticos/animados desde Quickshell.
// - `ThemeService.qml` ya no adaptará automáticamente la barra al fondo.
// - `WallpaperBackground.qml` y `WallpaperSelector.qml` fallarán al iniciar.
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/services/qmldir`: `singleton WallpaperService 1.0 WallpaperService.qml`.
// 2. `~/.config/quickshell/bar/modules/WallpaperBackground.qml`: Fondo estático/animado + transición.
// 3. `~/.config/quickshell/bar/modules/WallpaperSelector.qml`: Carrusel con filtro y selector de carpeta.
// 4. `~/.config/quickshell/services/ThemeService.qml`: Paleta adaptativa de la barra.
// =============================================================================

pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/wallpaper_state.json"
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string thumbCacheDir: Quickshell.env("HOME") + "/.cache/qs-wall-thumbs"
    readonly property string videoOptCacheDir: Quickshell.env("HOME") + "/.cache/qs-wall-videos-opt"

    property string wallpaperDir: Quickshell.env("HOME") + "/Imágenes/Wallpapers"
    property string currentWallpaper: "/usr/share/endeavouros/backgrounds/endeavouros-wallpaper.png"
    property bool currentIsVideo: false

    // Opciones avanzadas para videos animados (ahorro de RAM en PCs de 4 GB)
    property string videoQualityMode: "eco"   // "eco" (720p 30fps sin audio) | "normal" (original)
    property bool autoPauseVideo: true        // Pausa el video al maximizar / pantalla completa
    property string optimizedVideoPath: ""
    readonly property string activeVideoSource: !currentIsVideo ? "" : (
        (videoQualityMode === "eco" && optimizedVideoPath !== "") ? optimizedVideoPath : currentWallpaper
    )

    // "images" | "videos"
    property string filterMode: "images"
    property var imageWallpapers: []
    property var videoWallpapers: []
    readonly property var wallpapers: filterMode === "videos" ? videoWallpapers : imageWallpapers

    property var videoThumbs: ({})

    signal transitionRequested(string oldPath, string newPath, bool oldWasVideo)

    Component.onCompleted: {
        refreshWallpapers();
    }

    function isVideoFile(path) {
        if (!path) return false;
        var low = path.toLowerCase();
        return low.endsWith(".mp4") || low.endsWith(".mkv") || low.endsWith(".webm")
            || low.endsWith(".mov") || low.endsWith(".gif");
    }

    function expandPath(p) {
        if (!p) return "";
        var s = p.trim();
        if (s.startsWith("~/")) return root.homeDir + s.substring(1);
        if (s === "~") return root.homeDir;
        return s;
    }

    function setWallpaperDir(newDir) {
        var expanded = expandPath(newDir);
        if (expanded === "") return;
        root.wallpaperDir = expanded;
        saveState();
        refreshWallpapers();
    }

    function setFilterMode(mode) {
        if (mode === "images" || mode === "videos") {
            root.filterMode = mode;
            if (mode === "videos") {
                generateMissingThumbs();
            }
        }
    }

    function refreshWallpapers() {
        if (!scanProc.running) {
            scanProc.running = true;
        }
    }

    function applyWallpaper(path) {
        if (!path || path === "") return;
        var oldPath = root.currentWallpaper;
        var oldVideo = root.currentIsVideo;
        var newIsVid = isVideoFile(path);

        root.currentWallpaper = path;
        root.currentIsVideo = newIsVid;
        root.optimizedVideoPath = "";
        saveState();
        analyzePalette(path);
        if (newIsVid && root.videoQualityMode === "eco") {
            optimizeVideo(path);
        }

        if (oldPath && oldPath !== path) {
            root.transitionRequested(oldPath, path, oldVideo);
        }
    }

    function setVideoQualityMode(mode) {
        if (mode !== "eco" && mode !== "normal") return;
        root.videoQualityMode = mode;
        saveState();
        if (mode === "eco" && root.currentIsVideo) {
            optimizeVideo(root.currentWallpaper);
        }
    }

    function setAutoPauseVideo(enabled) {
        root.autoPauseVideo = Boolean(enabled);
        saveState();
    }

    function optimizeVideo(path) {
        if (!path || !isVideoFile(path)) return;
        videoOptProc.targetPath = path;
        if (videoOptProc.running) videoOptProc.running = false;
        videoOptProc.running = true;
    }

    function saveState() {
        stateFile.setText(JSON.stringify({
            wallpaperDir: root.wallpaperDir,
            currentWallpaper: root.currentWallpaper,
            currentIsVideo: root.currentIsVideo,
            videoQualityMode: root.videoQualityMode,
            autoPauseVideo: root.autoPauseVideo
        }, null, 2) + "\n");
    }

    function analyzePalette(path) {
        if (!path || path === "") return;
        paletteProc.targetPath = path;
        if (paletteProc.running) paletteProc.running = false;
        paletteProc.running = true;
    }

    function generateMissingThumbs() {
        if (root.videoWallpapers.length === 0 || thumbProc.running) return;
        thumbProc.pendingList = root.videoWallpapers.slice();
        thumbProc.running = true;
    }

    // Transcodifica videos pesados a 720p30 sin audio en caché para ahorrar RAM/VRAM
    Process {
        id: videoOptProc
        property string targetPath: ""
        command: [
            "python3", "-c",
            "import os, sys, hashlib, subprocess\n" +
            "src, cache_dir = sys.argv[1], sys.argv[2]\n" +
            "os.makedirs(cache_dir, exist_ok=True)\n" +
            "h = hashlib.md5(src.encode()).hexdigest()\n" +
            "dst = os.path.join(cache_dir, h + '_720p30.mp4')\n" +
            "if not os.path.exists(dst):\n" +
            "  tmp = dst + '.tmp.mp4'\n" +
            "  r = subprocess.run(['ffmpeg', '-v', 'quiet', '-y', '-i', src, '-an', '-vf', 'scale=-2:720,fps=30', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '26', '-movflags', '+faststart', tmp])\n" +
            "  if r.returncode == 0 and os.path.exists(tmp): os.replace(tmp, dst)\n" +
            "  elif os.path.exists(tmp): os.remove(tmp)\n" +
            "if os.path.exists(dst): print(dst)",
            videoOptProc.targetPath,
            root.videoOptCacheDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text.trim();
                if (out !== "" && root.currentWallpaper === videoOptProc.targetPath) {
                    root.optimizedVideoPath = out;
                }
            }
        }
    }

    FileView {
        id: stateFile
        path: root.statePath
        onLoaded: {
            try {
                var obj = JSON.parse(stateFile.text());
                if (obj) {
                    if (obj.wallpaperDir) root.wallpaperDir = obj.wallpaperDir;
                    if (obj.videoQualityMode === "eco" || obj.videoQualityMode === "normal") {
                        root.videoQualityMode = obj.videoQualityMode;
                    }
                    if (obj.autoPauseVideo !== undefined) {
                        root.autoPauseVideo = Boolean(obj.autoPauseVideo);
                    }
                    if (obj.currentWallpaper) {
                        root.currentWallpaper = obj.currentWallpaper;
                        root.currentIsVideo = obj.currentIsVideo !== undefined
                            ? Boolean(obj.currentIsVideo)
                            : root.isVideoFile(obj.currentWallpaper);
                        root.analyzePalette(root.currentWallpaper);
                        if (root.currentIsVideo && root.videoQualityMode === "eco") {
                            root.optimizeVideo(root.currentWallpaper);
                        }
                    }
                }
            } catch (e) {}
            root.refreshWallpapers();
        }
    }

    // Escanea la carpeta configurada separando imágenes y videos
    Process {
        id: scanProc
        command: [
            "python3", "-c",
            "import os, sys, json\n" +
            "d = os.path.expanduser(sys.argv[1])\n" +
            "os.makedirs(d, exist_ok=True)\n" +
            "img_ext = {'.jpg', '.jpeg', '.png', '.webp'}\n" +
            "vid_ext = {'.mp4', '.mkv', '.webm', '.mov', '.gif'}\n" +
            "imgs, vids = [], []\n" +
            "for root_dir, _, files in os.walk(d):\n" +
            "  for f in sorted(files):\n" +
            "    ext = os.path.splitext(f)[1].lower()\n" +
            "    full = os.path.join(root_dir, f)\n" +
            "    if ext in img_ext: imgs.append(full)\n" +
            "    elif ext in vid_ext: vids.append(full)\n" +
            "if len(imgs) == 0:\n" +
            "  sys_bg = '/usr/share/endeavouros/backgrounds'\n" +
            "  if os.path.isdir(sys_bg):\n" +
            "    for f in sorted(os.listdir(sys_bg)):\n" +
            "      if os.path.splitext(f)[1].lower() in img_ext:\n" +
            "        imgs.append(os.path.join(sys_bg, f))\n" +
            "print(json.dumps({'images': imgs, 'videos': vids}))",
            root.wallpaperDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = JSON.parse(this.text.trim());
                    root.imageWallpapers = res.images || [];
                    root.videoWallpapers = res.videos || [];
                    if (root.filterMode === "videos") {
                        root.generateMissingThumbs();
                    }
                } catch (e) {}
            }
        }
    }

    // Genera miniaturas JPG en caché para los videos del carrusel
    Process {
        id: thumbProc
        property var pendingList: []
        command: [
            "python3", "-c",
            "import os, sys, hashlib, subprocess, json\n" +
            "cache_dir = sys.argv[1]\n" +
            "os.makedirs(cache_dir, exist_ok=True)\n" +
            "out = {}\n" +
            "for vp in sys.argv[2:]:\n" +
            "  h = hashlib.md5(vp.encode()).hexdigest()\n" +
            "  tp = os.path.join(cache_dir, h + '.jpg')\n" +
            "  if not os.path.exists(tp):\n" +
            "    subprocess.run(['ffmpeg', '-v', 'quiet', '-y', '-i', vp, '-vframes', '1', '-vf', 'scale=520:-1', tp])\n" +
            "  if os.path.exists(tp): out[vp] = tp\n" +
            "print(json.dumps(out))",
            root.thumbCacheDir
        ].concat(thumbProc.pendingList)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var map = JSON.parse(this.text.trim());
                    var merged = Object.assign({}, root.videoThumbs, map);
                    root.videoThumbs = merged;
                } catch (e) {}
            }
        }
    }

    // Extractor rápido estilo Matugen (funciona tanto con imágenes como con el primer frame de videos)
    Process {
        id: paletteProc
        property string targetPath: ""
        command: [
            "python3", "-c",
            "import sys, subprocess, colorsys, json\n" +
            "p = sys.argv[1]\n" +
            "cmd = ['ffmpeg', '-v', 'quiet', '-i', p, '-vframes', '1', '-vf', 'scale=24:16', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-']\n" +
            "raw = subprocess.check_output(cmd)\n" +
            "W, H = 24, 16\n" +
            "def lum(r,g,b): return (0.2126*r + 0.7152*g + 0.0722*b)/255.0\n" +
            "top_lums, all_lums = [], []\n" +
            "best_score, best_rgb = -1.0, (100, 210, 255)\n" +
            "avg_r = avg_g = avg_b = 0\n" +
            "for y in range(H):\n" +
            "  for x in range(W):\n" +
            "    idx = (y*W + x)*3\n" +
            "    r, g, b = raw[idx], raw[idx+1], raw[idx+2]\n" +
            "    avg_r += r; avg_g += g; avg_b += b\n" +
            "    l = lum(r,g,b)\n" +
            "    all_lums.append(l)\n" +
            "    if y < 3: top_lums.append(l)\n" +
            "    h, s, v = colorsys.rgb_to_hsv(r/255.0, g/255.0, b/255.0)\n" +
            "    score = s * (1.0 - abs(v - 0.65))\n" +
            "    if score > best_score and s > 0.20:\n" +
            "      best_score = score; best_rgb = (r, g, b)\n" +
            "n = W * H\n" +
            "ar, ag, ab = avg_r/n/255.0, avg_g/n/255.0, avg_b/n/255.0\n" +
            "ah, as_, av = colorsys.rgb_to_hsv(ar, ag, ab)\n" +
            "tr, tg, tb = colorsys.hsv_to_rgb(ah, min(0.55, as_*0.85), 0.13)\n" +
            "sr, sg, sb = colorsys.hsv_to_rgb(ah, min(0.50, as_*0.75), 0.20)\n" +
            "bh, bs, bv = colorsys.rgb_to_hsv(best_rgb[0]/255.0, best_rgb[1]/255.0, best_rgb[2]/255.0)\n" +
            "cr, cg, cb = colorsys.hsv_to_rgb(bh, max(0.55, bs), max(0.85, bv))\n" +
            "def hx(r,g,b): return '#%02x%02x%02x' % (int(r*255), int(g*255), int(b*255))\n" +
            "print(json.dumps({\n" +
            "  'topLuminance': sum(top_lums)/max(1,len(top_lums)),\n" +
            "  'overallLuminance': sum(all_lums)/max(1,len(all_lums)),\n" +
            "  'tint': hx(tr,tg,tb),\n" +
            "  'surface': hx(sr,sg,sb),\n" +
            "  'accent': hx(cr,cg,cb),\n" +
            "  'rim': hx(cr,cg,cb)\n" +
            "}))",
            paletteProc.targetPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text.trim());
                    ThemeService.applyMatugenPalette(data);
                } catch (e) {}
            }
        }
    }
}
