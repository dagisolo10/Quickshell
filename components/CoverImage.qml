import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

ClippingRectangle {
    property int imageSize
    property string artUrl: ""

    clip: true
    radius: 10
    color: "transparent"
    Layout.preferredWidth: imageSize
    Layout.preferredHeight: imageSize
    Layout.alignment: Qt.AlignVCenter
    visible: artUrl !== "" && coverImage.status !== Image.Error

    Image {
        id: coverImage
        cache: true
        source: artUrl
        asynchronous: true
        anchors.fill: parent
        sourceSize.width: imageSize
        sourceSize.height: imageSize
        fillMode: Image.PreserveAspectCrop
    }
}
