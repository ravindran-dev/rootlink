import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: sidebarItem
    height: 44
    color: mouseArea.containsMouse ? Theme.colors.hover_bg : "transparent"
    radius: Theme.border_radius / 2
    
    property string icon: ""
    property string label: ""
    
    signal clicked()

    Behavior on color {
        ColorAnimation { duration: 150 }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing.medium
        spacing: Theme.spacing.medium

        Image {
            source: sidebarItem.icon.indexOf("/") === -1 ? ("image://fileicon/theme/" + encodeURIComponent(sidebarItem.icon) + "/" + (Qt.application.activeWindow ? Qt.application.activeWindow.iconThemeVersion : 1)) : sidebarItem.icon
            width: 20
            height: 20
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }

        Text {
            text: sidebarItem.label
            font.family: Theme.typography.body
            font.pixelSize: Theme.typography.bodySize
            color: Theme.colors.text_primary
            Layout.fillWidth: true
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        onClicked: sidebarItem.clicked()
    }
}
