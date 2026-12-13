import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property real size: 13
    property real strength: 1 // 0..1
    required property bool connected
    property color color: connected ? theme.good : theme.fg

    width: size
    height: size * 0.75

    readonly property real cx: width / 2
    readonly property real stroke: size * 0.15
    readonly property real cy: height - size * 0.06
    readonly property int bars: !connected ? 0 : (strength >= 0.66 ? 3 : (strength >= 0.33 ? 2 : 1))

    function tone(level) {
        return theme.withAlpha(root.color, root.bars >= level ? 1 : 0.3);
    }

    Shape {
        anchors.centerIn: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            startX: root.cx
            startY: root.cy
            strokeWidth: -1
            fillColor: root.tone(1)
            strokeColor: "transparent"
            PathAngleArc {
                sweepAngle: 90
                startAngle: -135
                centerX: root.cx
                centerY: root.cy
                moveToStart: false
                radiusX: root.size * 0.22
                radiusY: root.size * 0.22
            }
            PathLine {
                x: root.cx
                y: root.cy
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.tone(2)
            strokeWidth: root.stroke
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                sweepAngle: 84
                startAngle: -132
                centerX: root.cx
                centerY: root.cy
                radiusX: root.size * 0.47
                radiusY: root.size * 0.47
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeWidth: root.stroke
            strokeColor: root.tone(3)
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                sweepAngle: 80
                startAngle: -130
                centerX: root.cx
                centerY: root.cy
                radiusX: root.size * 0.72
                radiusY: root.size * 0.72
            }
        }
    }
}
