import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: listItem
    height: 44
    color: selected ? Theme.colors.selected_bg : (mouseArea.containsMouse ? Theme.colors.hover_bg : "transparent")
    
    property var fileInfo
    property bool selected: false
    
    signal clicked(var mouse)
    signal doubleClicked()

    Behavior on color {
        ColorAnimation { duration: Theme.animation_duration / 2 }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing.medium
        spacing: Theme.spacing.medium

        // Icon
        Image {
            source: fileInfo.is_dir ? "image://fileicon/theme/folder/" + (Qt.application.activeWindow ? Qt.application.activeWindow.iconThemeVersion : 1) : (fileInfo.path ? "image://fileicon/file/" + encodeURIComponent(fileInfo.path) + "/" + (Qt.application.activeWindow ? Qt.application.activeWindow.iconThemeVersion : 1) : getFileIcon(fileInfo.icon_name))
            width: 20
            height: 20
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }

        // Name
        Text {
            text: fileInfo.name
            font.family: Theme.typography.body
            font.pixelSize: Theme.typography.bodySize
            color: Theme.colors.text_primary
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        // Modified date
        Text {
            text: formatDate(fileInfo.modified)
            font.pixelSize: 12
            color: Theme.colors.text_secondary
            Layout.preferredWidth: 100
        }

        // Size
        Text {
            text: fileInfo.is_dir ? "—" : formatSize(fileInfo.size)
            font.pixelSize: 12
            color: Theme.colors.text_secondary
            Layout.preferredWidth: 80
            horizontalAlignment: Text.AlignRight
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        onClicked: listItem.clicked(mouse)
        onDoubleClicked: listItem.doubleClicked()
    }

    function getFileIcon(iconName) {
        if (!iconName) return "image://fileicon/theme/text-x-generic/" + (Qt.application.activeWindow ? Qt.application.activeWindow.iconThemeVersion : 1)
        return "image://fileicon/theme/" + encodeURIComponent(iconName) + "/" + (Qt.application.activeWindow ? Qt.application.activeWindow.iconThemeVersion : 1)
    }

    function formatSize(bytes) {
        if (bytes === 0) return "0 B"
        const k = 1024
        const sizes = ["B", "KB", "MB", "GB"]
        const i = Math.floor(Math.log(bytes) / Math.log(k))
        return (bytes / Math.pow(k, i)).toFixed(1) + " " + sizes[i]
    }

    function formatDate(timestamp) {
        const date = new Date(timestamp * 1000)
        return date.toLocaleDateString()
    }
}
