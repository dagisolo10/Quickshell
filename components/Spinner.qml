import QtQuick
import QtQuick.Shapes

Item {
    id: sp
    property real thickness: 2
    property bool running: true
    property color color: "white"

    visible: running
    implicitWidth: 16
    implicitHeight: 16

    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillColor: "transparent"
            strokeWidth: sp.thickness
            capStyle: ShapePath.RoundCap
            strokeColor: Qt.alpha(sp.color, 0.2)

            PathAngleArc {
                startAngle: 0
                sweepAngle: 360
                centerX: sp.width / 2
                centerY: sp.height / 2
                radiusX: sp.width / 2 - sp.thickness
                radiusY: sp.height / 2 - sp.thickness
            }
        }

        ShapePath {
            strokeColor: sp.color
            fillColor: "transparent"
            strokeWidth: sp.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                id: arc
                sweepAngle: 80
                startAngle: -90
                centerX: sp.width / 2
                centerY: sp.height / 2
                radiusX: sp.width / 2 - sp.thickness
                radiusY: sp.height / 2 - sp.thickness
            }
        }
    }

    RotationAnimator on rotation {
        from: 0
        to: 360
        duration: 1000
        loops: Animation.Infinite
        running: sp.running && sp.visible
    }

    SequentialAnimation {
        loops: Animation.Infinite
        running: sp.running && sp.visible

        NumberAnimation {
            to: 250
            from: 40
            target: arc
            duration: 650
            property: "sweepAngle"
            easing.type: Easing.InOutCubic
        }
        NumberAnimation {
            to: 40
            from: 250
            target: arc
            duration: 650
            property: "sweepAngle"
            easing.type: Easing.InOutCubic
        }
    }
}
