import QtQuick
import QtQuick.Shapes

Item {
    id: bars
    property int strength: 0
    property color color: "white"
    readonly property int level: strength >= 75 ? 4 : strength >= 50 ? 3 : strength >= 25 ? 2 : strength > 0 ? 1 : 0

    property real gap: 2
    property real dotR: 1.5
    property real halfAngle: 48
    property real thickness: 1.8

    readonly property real r1: dotR + gap + thickness / 2
    readonly property real r2: r1 + thickness + gap
    readonly property real r3: r2 + thickness + gap

    readonly property real cx: width / 2
    readonly property real cy: height - dotR

    readonly property color lit: color
    readonly property color dim: Qt.alpha(color, 0.25)

    implicitHeight: Math.ceil(r3 + thickness / 2 + dotR)
    implicitWidth: Math.ceil(2 * (r3 + thickness / 2) * Math.sin(halfAngle * Math.PI / 180))

    function sweepFor(r) {
        return 2 * (halfAngle - (thickness / 2 / r) * 180 / Math.PI);
    }

    Rectangle {
        width: bars.dotR * 2
        height: bars.dotR * 2
        radius: bars.dotR
        x: bars.cx - bars.dotR
        y: bars.cy - bars.dotR
        color: bars.level >= 1 ? bars.lit : bars.dim

        Behavior on color {
            ColorAnimation {
                duration: 200
            }
        }
    }

    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeWidth: bars.thickness
            strokeColor: bars.level >= 2 ? bars.lit : bars.dim
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            Behavior on strokeColor {
                ColorAnimation {
                    duration: 200
                }
            }

            PathAngleArc {
                centerX: bars.cx
                centerY: bars.cy
                radiusX: bars.r1
                radiusY: bars.r1
                startAngle: -90 - bars.sweepFor(bars.r1) / 2
                sweepAngle: bars.sweepFor(bars.r1)
            }
        }

        ShapePath {
            strokeWidth: bars.thickness
            strokeColor: bars.level >= 3 ? bars.lit : bars.dim
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            Behavior on strokeColor {
                ColorAnimation {
                    duration: 200
                }
            }

            PathAngleArc {
                centerX: bars.cx
                centerY: bars.cy
                radiusX: bars.r2
                radiusY: bars.r2
                startAngle: -90 - bars.sweepFor(bars.r2) / 2
                sweepAngle: bars.sweepFor(bars.r2)
            }
        }

        ShapePath {
            strokeWidth: bars.thickness
            strokeColor: bars.level >= 4 ? bars.lit : bars.dim
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            Behavior on strokeColor {
                ColorAnimation {
                    duration: 200
                }
            }

            PathAngleArc {
                centerX: bars.cx
                centerY: bars.cy
                radiusX: bars.r3
                radiusY: bars.r3
                sweepAngle: bars.sweepFor(bars.r3)
                startAngle: -90 - bars.sweepFor(bars.r3) / 2
            }
        }
    }
}
