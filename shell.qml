import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

import "./components"
import "./modules"

ShellRoot {
    id: shellRoot

    // Estado global del lanzador, compartido entre la barra y el overlay
    property bool launcherOpen: false

    // Atajo global de Hyprland (requiere bind en la config de Hyprland)
    GlobalShortcut {
        appid: "quickshell"
        name: "launcher"
        description: "Alternar lanzador de aplicaciones"
        onPressed: shellRoot.launcherOpen = !shellRoot.launcherOpen
    }

    // Control alternativo por IPC: qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"

        function toggle() {
            shellRoot.launcherOpen = !shellRoot.launcherOpen
        }

        function open() {
            shellRoot.launcherOpen = true
        }

        function close() {
            shellRoot.launcherOpen = false
        }
    }

    // ---------------------------------------------------------------------
    // Barra superior
    // ---------------------------------------------------------------------
    PanelWindow {
        id: bar

        // Posición de la barra
        anchors {
            top: true
            left: true
            right: true
        }

        // Apariencia de la ventana
        implicitHeight: Ui.s(36)
        color: "#171717"

        // Indicadores y reloj
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Ui.s(12)
            anchors.rightMargin: Ui.s(12)

            // Botón de App Launcher (lado izquierdo)
            Rectangle {
                id: launcherButton
                Layout.preferredWidth: Ui.s(30)
                Layout.preferredHeight: Ui.s(28)
                Layout.rightMargin: Ui.s(4)
                radius: Ui.s(2)
                color: launcherPointer.containsMouse || shellRoot.launcherOpen
                    ? "#2E2C28"
                    : "#292929"
                border.width: 1
                border.color: launcherPointer.containsMouse || shellRoot.launcherOpen
                    ? "#A58B65"
                    : "#3A3833"

                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
                Behavior on border.color {
                    ColorAnimation { duration: 120 }
                }

                // Icono de rejilla 2x2 sobrio
                Grid {
                    anchors.centerIn: parent
                    columns: 2
                    spacing: Ui.s(3)

                    Repeater {
                        model: 4

                        Rectangle {
                            width: Ui.s(6)
                            height: Ui.s(6)
                            radius: Ui.s(1)
                            color: launcherPointer.containsMouse || shellRoot.launcherOpen
                                ? "#C8B99F"
                                : "#A58B65"
                        }
                    }
                }

                MouseArea {
                    id: launcherPointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.launcherOpen = !shellRoot.launcherOpen
                }
            }

            FocusedWindow {}

            // Indicadores a la derecha
            Item {
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: Ui.s(10)

                Cpu{}
                Battery{}
                NetworkStatus{}
                Audio{
                    id: audio
                }

                Clock {
                    color: "#C8B99F"
                    font.pixelSize: Ui.s(14)
                }
            }
        }

        // Workspaces centrados en la pantalla
        Row {
            anchors.centerIn: parent
            spacing: Ui.s(6)

            Repeater {
                model: Hyprland.workspaces

                delegate: Workspace {
                    numero: modelData.id
                    activo: modelData.focused

                    alHacerClick: function() {
                        modelData.activate()
                    }
                }
            }
        }

        VolumeOSD{
            volumen: audio.volumen
            silenciado: audio.silenciado
            fuenteAudio: audio
        }

        BrightnessOSD {}
    }

    // Escala automática según la densidad lógica de la pantalla de la barra
    Binding {
        target: Ui
        property: "autoFactor"
        value: {
            var density = bar.screen ? bar.screen.logicalPixelDensity : 0
            return density > 0 ? density / Ui.referenceDensity : 1.0
        }
    }

    // ---------------------------------------------------------------------
    // Overlay del lanzador de aplicaciones
    // ---------------------------------------------------------------------
    PanelWindow {
        id: launcherOverlay

        visible: shellRoot.launcherOpen
        color: "transparent"

        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }

        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: shellRoot.launcherOpen

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: shellRoot.launcherOpen
            ? WlrKeyboardFocus.Exclusive
            : WlrKeyboardFocus.None

        // Fondo atenuado; clic fuera cierra el lanzador
        Rectangle {
            anchors.fill: parent
            color: "#990C0C0B"

            MouseArea {
                anchors.fill: parent
                onClicked: shellRoot.launcherOpen = false
            }
        }

        AppLauncher {
            id: launcher
            anchors.centerIn: parent
            open: shellRoot.launcherOpen
            availableWidth: launcherOverlay.width
            availableHeight: launcherOverlay.height

            onCloseRequested: shellRoot.launcherOpen = false
        }

        onVisibleChanged: {
            if (visible)
                Qt.callLater(launcher.focusSearch)
        }
    }
}
