// ~/.config/quickshell/bar/modules/VideoWallpaperLayer.qml
// =============================================================================
// MÓDULO: Capa de Video para Fondo Animado (VideoWallpaperLayer.qml)
// =============================================================================
// Propósito: Aísla `import QtMultimedia` y `MediaPlayer` en un archivo aparte
// para que `WallpaperBackground.qml` lo cargue mediante `Loader` SOLO cuando el
// fondo actual sea un video animado. Con fondos estáticos ocupa 0 MB en RAM.
//
// OPTIMIZACIONES:
// - Si `WallpaperService.autoPauseVideo` está activo y hay una ventana
//   maximizada/fullscreen (`hasFullscreen`), pausa automáticamente el video.
// - Reproduce la ruta optimizada `WallpaperService.activeVideoSource` (720p30
//   en modo Eco, o el original en modo Normal).
// =============================================================================
// SI QUITO / DESACTIVO ESTE ARCHIVO QUÉ MODIFICA:
// - Los fondos de video (.mp4/.webm/etc.) dejarán de reproducirse (los fondos
//   estáticos seguirán funcionando normalmente).
//
// DÓNDE MÁS CAMBIAR SI LO QUITAS, RENOMBRAS O MODIFICAS:
// 1. `~/.config/quickshell/bar/modules/qmldir`: Línea `VideoWallpaperLayer 1.0 VideoWallpaperLayer.qml`.
// 2. `~/.config/quickshell/bar/modules/WallpaperBackground.qml`: Lo carga en `Loader`.
// 3. `~/.config/quickshell/services/WallpaperService.qml`: Provee `activeVideoSource` y `autoPauseVideo`.
// =============================================================================

import QtQuick
import QtMultimedia
import Quickshell.Hyprland
import "../../services"

Item {
    id: root
    anchors.fill: parent

    readonly property bool shouldPause: WallpaperService.autoPauseVideo
        && Hyprland.focusedWorkspace
        && Hyprland.focusedWorkspace.hasFullscreen

    MediaPlayer {
        id: bgVideoPlayer
        source: WallpaperService.activeVideoSource !== "" ? ("file://" + WallpaperService.activeVideoSource) : ""
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput { muted: true }
        videoOutput: bgVideoOut

        onSourceChanged: {
            if (source !== "" && !root.shouldPause) play();
            else if (source === "") stop();
        }
    }

    onShouldPauseChanged: {
        if (shouldPause) bgVideoPlayer.pause();
        else if (bgVideoPlayer.source !== "") bgVideoPlayer.play();
    }

    VideoOutput {
        id: bgVideoOut
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
}
