pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../components"

// Avisos emergentes de notificaciones (toasts), apilados bajo la barra
// en la esquina superior derecha. No roban foco.
PanelWindow {
    id: toastsWindow

    property var entrada: [] // [{ notif, expira, duracion }, ...]
    property bool suprimir: false

    signal cerrarToast(var notif)
    signal descartar(var notif)
    signal abrirCentro()

    readonly property color colBackground: Theme.colBackground
    readonly property color colPanel: Theme.colPanel
    readonly property color colLine: Theme.colLine
    readonly property color colSoftLine: Theme.colSoftLine
    readonly property color colText: Theme.colText
    readonly property color colMuted: Theme.colMuted
    readonly property color colAccent: Theme.colAccent
    readonly property color colDim: Theme.colDim
    readonly property color colWarning: Theme.colWarning

    visible: entrada.length > 0 && !suprimir
    color: "transparent"

    anchors {
        top: true
        right: true
    }
    margins {
        top: Ui.s(46)
        right: Ui.s(12)
    }

    implicitWidth: Ui.s(320)
    implicitHeight: Math.max(1, columna.implicitHeight)

    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notification-toasts"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    ColumnLayout {
        id: columna

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Ui.s(6)

        Repeater {
            model: toastsWindow.entrada

            delegate: Rectangle {
                id: toast

                required property var modelData
                readonly property var notif: modelData.notif

                Layout.fillWidth: true
                Layout.preferredHeight: contenidoToast.implicitHeight + Ui.s(16)

                color: toastsWindow.colBackground
                radius: Ui.s(2)
                border.width: Math.max(1, Ui.s(1))
                border.color: toastsWindow.colLine

                opacity: 0
                scale: 0.97
                transformOrigin: Item.TopRight

                Component.onCompleted: {
                    opacity = 1
                    scale = 1
                }

                Behavior on opacity {
                    NumberAnimation { duration: 140 }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }

                // Acento lateral según urgencia
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Ui.s(2)
                    color: toast.notif.urgency === NotificationUrgency.Critical
                        ? toastsWindow.colWarning
                        : toast.notif.urgency === NotificationUrgency.Low
                            ? toastsWindow.colDim
                            : toastsWindow.colAccent
                }

                ColumnLayout {
                    id: contenidoToast

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: Ui.s(12)
                    anchors.rightMargin: Ui.s(10)
                    anchors.topMargin: Ui.s(9)
                    spacing: Ui.s(3)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Text {
                            Layout.fillWidth: true
                            text: (Ui.unaLinea(toast.notif.appName) || "SISTEMA").toUpperCase()
                            color: toastsWindow.colMuted
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(1.0)
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            wrapMode: Text.NoWrap
                        }

                        // Descartar
                        Rectangle {
                            Layout.preferredWidth: Ui.s(18)
                            Layout.preferredHeight: Ui.s(16)
                            radius: Ui.s(1)
                            color: cerrarPointer.containsMouse
                                ? Theme.colHover
                                : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: 100 }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: cerrarPointer.containsMouse
                                    ? toastsWindow.colText
                                    : toastsWindow.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(12)
                            }

                            MouseArea {
                                id: cerrarPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: toastsWindow.descartar(toast.notif)
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Ui.unaLinea(toast.notif.summary) || "(sin título)"
                        color: toastsWindow.colText
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(0.4)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        wrapMode: Text.NoWrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: Ui.unaLinea(toast.notif.body)
                        color: toastsWindow.colMuted
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        wrapMode: Text.NoWrap
                    }
                }

                // Clic en el aviso: ocultar el toast y abrir el centro
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    z: -1
                    onClicked: {
                        toastsWindow.cerrarToast(toast.notif)
                        toastsWindow.abrirCentro()
                    }
                }
            }
        }
    }
}
