import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Rectangle {
    id: sidebar
    width: 300
    color: Theme.colors.sidebar_bg
    
    signal navigateTo(string path)
    signal collapsed(bool collapsed)

    property bool isCollapsed: false
    // Use system icon names where possible for consistency with the desktop theme
    property var favorites: [
        { name: "Desktop", path: "~/Desktop", icon: "user-desktop" },
        { name: "Documents", path: "~/Documents", icon: "folder-documents" },
        { name: "Downloads", path: "~/Downloads", icon: "folder-download" },
        { name: "Pictures", path: "~/Pictures", icon: "folder-pictures" },
    ]

    // Smooth collapse animation
    Behavior on width {
        NumberAnimation {
            duration: Theme.animation_duration
            easing.type: Easing.InOutCubic
        }
    }

    // Left border (subtle shadow)
    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: Theme.colors.border
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 0
        spacing: 0

        // Header with collapse button
        Rectangle {
            Layout.fillWidth: true
            height: 60
            color: Theme.colors.sidebar_bg
            
            RowLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacing.medium
                spacing: Theme.spacing.small

                Text {
                    text: "Rootlink"
                    visible: !sidebar.isCollapsed
                    font.family: Theme.typography.heading
                    font.pixelSize: 16
                    font.weight: Font.SemiBold
                    color: Theme.colors.text_primary
                    Layout.fillWidth: true
                }

                // Collapse button
                Button {
                    width: 32
                    height: 32
                    background: Rectangle {
                        color: hovered ? Theme.colors.hover_bg : "transparent"
                        radius: Theme.border_radius / 2
                    }
                    contentItem: Text {
                        text: sidebar.isCollapsed ? "→" : "←"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 14
                        color: Theme.colors.text_primary
                    }
                    onClicked: {
                        sidebar.isCollapsed = !sidebar.isCollapsed
                        sidebar.collapsed(sidebar.isCollapsed)
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.colors.border
        }

        // Scrollable sidebar content
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            ColumnLayout {
                width: sidebar.width
                spacing: Theme.spacing.small

                // Favorites Section
                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    color: "transparent"
                    
                    Text {
                        visible: !sidebar.isCollapsed
                        text: "FAVORITES"
                        x: Theme.spacing.medium
                        y: Theme.spacing.small
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Theme.colors.text_secondary
                        letter_spacing: 0.5
                    }
                }

                Repeater {
                    model: sidebar.favorites
                    delegate: SidebarItem {
                        Layout.fillWidth: true
                        icon: modelData.icon
                        label: modelData.name
                        collapsed: sidebar.isCollapsed
                        onClicked: sidebar.navigateTo(modelData.path)
                    }
                }

                // Divider
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.colors.border
                    Layout.topMargin: Theme.spacing.medium
                    Layout.bottomMargin: Theme.spacing.medium
                }

                // Places Section
                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    color: "transparent"
                    
                    Text {
                        visible: !sidebar.isCollapsed
                        text: "PLACES"
                        x: Theme.spacing.medium
                        y: Theme.spacing.small
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Theme.colors.text_secondary
                    }
                }

                SidebarItem {
                    Layout.fillWidth: true
                    icon: "user-home"
                    label: "Home"
                    collapsed: sidebar.isCollapsed
                    onClicked: sidebar.navigateTo("~/")
                }

                SidebarItem {
                    Layout.fillWidth: true
                    icon: "document-open-recent"
                    label: "Recent"
                    collapsed: sidebar.isCollapsed
                    onClicked: sidebar.navigateTo("/recent")
                }

                SidebarItem {
                    Layout.fillWidth: true
                    icon: "edit-find"
                    label: "Search"
                    collapsed: sidebar.isCollapsed
                    onClicked: sidebar.navigateTo("/search")
                }

                // Divider
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.colors.border
                    Layout.topMargin: Theme.spacing.medium
                    Layout.bottomMargin: Theme.spacing.medium
                    visible: !sidebar.isCollapsed
                }

                // Devices Section
                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    color: "transparent"
                    visible: !sidebar.isCollapsed
                    
                    Text {
                        text: "DEVICES"
                        x: Theme.spacing.medium
                        y: Theme.spacing.small
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Theme.colors.text_secondary
                    }
                }

                // Mounted drives (would be populated from Rust backend)
                SidebarItem {
                    Layout.fillWidth: true
                    icon: "drive-harddisk"
                    label: "System"
                    collapsed: sidebar.isCollapsed
                    onClicked: sidebar.navigateTo("/")
                }

                Item {
                    Layout.fillHeight: true
                }
            }
        }
    }

    function toggleHidden() {
        sidebar.isCollapsed = !sidebar.isCollapsed
    }
}
