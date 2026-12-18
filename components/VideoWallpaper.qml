import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Wayland

// Fondo de pantalla animado con un vídeo local (mp4).
// Crea una superficie por monitor en la capa "background", con un
// reproductor silenciado en bucle infinito y sin foco de teclado.
Variants {
    id: root

    // Ruta del vídeo; se puede sobrescribir desde quien lo use.
    property string videoPath: Quickshell.env("HOME") + "/Imágenes/Wallpapers/Rain_panels_16x9.mp4"
    property bool enabled: true

    model: Quickshell.screens

    delegate: PanelWindow {
        id: wallpaperWindow
        required property var modelData
        screen: modelData

        visible: root.enabled

        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }

        exclusionMode: ExclusionMode.Ignore
        // Transparente para que el fondo estático (awww) se vea hasta que
        // cargue el primer fotograma o si el vídeo falla.
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "quickshell-video-wallpaper"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        VideoOutput {
            id: videoOutput
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
        }

        MediaPlayer {
            id: player
            source: root.videoPath.length > 0 ? "file://" + root.videoPath : ""
            loops: MediaPlayer.Infinite
            videoOutput: videoOutput

            audioOutput: AudioOutput {
                muted: true
                volume: 0
            }

            onMediaStatusChanged: {
                if (mediaStatus === MediaPlayer.InvalidMedia)
                    console.warn("VideoWallpaper: no se pudo cargar", root.videoPath)
            }

            onErrorOccurred: function(error, errorString) {
                if (error !== MediaPlayer.NoError)
                    console.warn("VideoWallpaper:", errorString)
            }
        }

        onVisibleChanged: {
            if (visible)
                player.play()
            else
                player.stop()
        }

        Component.onCompleted: {
            if (visible)
                player.play()
        }
    }
}
