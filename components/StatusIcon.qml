import QtQuick
import Quickshell

Image {
    id: root

    property string icono: ""
    property string tooltip: ""

    source: Qt.resolvedUrl("../assets/icons/" + icono)

    sourceSize.width: Ui.s(20)
    sourceSize.height: Ui.s(20)

    width: Ui.s(20)
    height: Ui.s(20)

    fillMode: Image.PreserveAspectFit

    MouseArea {
        id: hoverArea

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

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

            color: "#1C1C1A"
            border.width: Math.max(1, Ui.s(1))
            border.color: "#5A554D"
            radius: Ui.s(1)

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Ui.s(2)
                color: "#A58B65"
            }

            Text {
                id: tipText

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Ui.s(1)
                text: root.tooltip
                color: "#C8B99F"
                font.family: "monospace"
                font.pixelSize: Ui.s(10)
                font.letterSpacing: Ui.f(0.4)
            }
        }
    }
}
