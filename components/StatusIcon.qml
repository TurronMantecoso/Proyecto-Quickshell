import QtQuick
import Quickshell

Item {
    id: root

    property string icono: ""
    property string tooltip: ""
    property bool clickable: false
    property bool active: false

    signal clicked()

    // Caja uniforme de 28x28 para todos los indicadores de la barra
    readonly property real padding: Ui.s(4)

    implicitWidth: Ui.s(20) + padding * 2
    implicitHeight: Ui.s(20) + padding * 2
    width: implicitWidth
    height: implicitHeight

    transformOrigin: Item.Center
    scale: clickable && hoverArea.pressed ? 0.94 : 1.0

    Behavior on scale {
        NumberAnimation {
            duration: 90
            easing.type: Easing.OutCubic
        }
    }

    // Fondo de botón (solo visible en modo clickable)
    Rectangle {
        id: fondo

        anchors.fill: parent
        radius: Ui.s(2)

        color: root.active
            ? Theme.colHover
            : (root.clickable && hoverArea.containsMouse ? Theme.colHover : "transparent")

        border.width: root.clickable ? Math.max(1, Ui.s(1)) : 0
        border.color: root.active
            ? Theme.colAccent
            : (root.clickable && hoverArea.containsMouse ? Theme.colAccent : "transparent")

        Behavior on color {
            ColorAnimation { duration: 120 }
        }

        Behavior on border.color {
            ColorAnimation { duration: 120 }
        }
    }

    Image {
        anchors.centerIn: parent

        source: root.icono.length > 0
            ? Qt.resolvedUrl("../assets/icons/" + root.icono)
            : ""

        sourceSize.width: Ui.s(20)
        sourceSize.height: Ui.s(20)

        width: Ui.s(20)
        height: Ui.s(20)

        fillMode: Image.PreserveAspectFit

        scale: root.clickable ? 1.0 : (hoverArea.containsMouse ? 1.08 : 1.0)

        Behavior on scale {
            NumberAnimation {
                duration: 120
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: hoverArea

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.clickable ? Qt.LeftButton : Qt.NoButton
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: root.clicked()

        onEntered: {
            if (root.tooltip.length > 0)
                mostrarTimer.restart()
        }

        onExited: {
            mostrarTimer.stop()
            tooltipPopup.visible = false
        }
    }

    Timer {
        id: mostrarTimer

        interval: 280
        repeat: false

        onTriggered: {
            if (hoverArea.containsMouse && root.tooltip.length > 0)
                tooltipPopup.visible = true
        }
    }

    onTooltipChanged: {
        if (tooltipPopup.visible && tooltip.length === 0)
            tooltipPopup.visible = false
    }

    PopupWindow {
        id: tooltipPopup

        visible: false
        color: "transparent"

        anchor.item: root
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.bottom: -Ui.s(10)

        implicitWidth: tip.implicitWidth
        implicitHeight: tip.implicitHeight

        Rectangle {
            id: tip

            anchors.fill: parent
            implicitWidth: tipText.implicitWidth + Ui.s(18)
            implicitHeight: tipText.implicitHeight + Ui.s(10)

            color: Theme.colBackground
            border.width: Math.max(1, Ui.s(1))
            border.color: Theme.colLine
            radius: Ui.s(1)

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Ui.s(2)
                color: Theme.colAccent
            }

            Text {
                id: tipText

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Ui.s(1)
                text: root.tooltip
                color: Theme.colText
                font.family: Ui.fuente
                font.pixelSize: Ui.s(10)
                font.letterSpacing: Ui.f(0.4)
            }
        }
    }
}
