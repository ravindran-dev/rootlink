import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Qt.labs.folderlistmodel
import "theme"

ApplicationWindow {
    id: root

    Keys.onPressed: {
        // Keyboard range selection handlers
        if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_A) {
            // Select all
            const arr = []
            for (let i = 0; i < visibleModel.count; i++) arr.push(visibleModel.get(i).path)
            selectedPaths = arr
            root.lastSelectedIndex = arr.length ? 0 : -1
            event.accepted = true
            return
        }

        if (event.modifiers & Qt.ShiftModifier) {
            let idx = root.lastSelectedIndex
            if (idx < 0) idx = 0
            if (event.key === Qt.Key_Down) {
                const ni = Math.min(visibleModel.count - 1, idx + 1)
                selectRange(idx, ni)
                root.lastSelectedIndex = ni
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Up) {
                const ni = Math.max(0, idx - 1)
                selectRange(ni, idx)
                root.lastSelectedIndex = ni
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Home) {
                selectRange(0, idx)
                root.lastSelectedIndex = 0
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_End) {
                const ni = visibleModel.count - 1
                selectRange(idx, ni)
                root.lastSelectedIndex = ni
                event.accepted = true
                return
            }
        }
    }

    width: 1400
    height: 850
    minimumWidth: 940
    minimumHeight: 620
    visible: true
    title: "Rootlink"
    color: "transparent"

    property string currentPath: initialPath || homePath || "/"
    property string viewMode: "grid"
    property var selectedPaths: []
    property var backStack: []
    property var forwardStack: []
    property string searchText: ""
    property int lastSelectedIndex: -1
    property real iconScale: 1.0
    property var contextFile: ({})
    property var clipboardPaths: []
    property string clipboardMode: ""
    property bool infoPanelVisible: false
    property var infoPanelFile: ({})
    property int visibleCount: visibleModel.count
    property int iconThemeVersion: 1
    property bool followSystemTheme: true
    readonly property bool darkMode: Theme.colors.isDark
    readonly property int fileGridMargin: Math.max(32, Math.min(52, Math.round(width * 0.032)))

    Component.onCompleted: {
        applySystemTheme()
        systemInfo.storagePath = currentPath
        systemInfo.refresh()
    }

    onCurrentPathChanged: {
        systemInfo.storagePath = currentPath
        systemInfo.refresh()
    }

    function applySystemTheme() {
        if (followSystemTheme) {
            Theme.colors.isDark = systemInfo.isDarkSystem
        }
    }

    function themeIcon(name) {
        return "image://fileicon/theme/" + encodeURIComponent(name) + "/" + root.iconThemeVersion
    }

    function fileIconSource(path) {
        return "image://fileicon/file/" + encodeURIComponent(path) + "/" + root.iconThemeVersion
    }

    function fileUrl(path) {
        return "file://" + path
    }

    function displayPath(path) {
        if (homePath && path.indexOf(homePath) === 0) {
            const suffix = path.slice(homePath.length)
            return "~" + (suffix.length ? suffix : "")
        }
        return path
    }

    function navigate(path, pushHistory) {
        if (!path || path === currentPath) {
            return
        }
        if (pushHistory !== false) {
            backStack = backStack.concat([currentPath])
            forwardStack = []
        }
        selectedPaths = []
        currentPath = path
        folderModel.folder = fileUrl(path)
        refreshVisibleModel()
    }

    function goBack() {
        if (!backStack.length) {
            return
        }
        const previousPath = backStack[backStack.length - 1]
        backStack = backStack.slice(0, backStack.length - 1)
        forwardStack = forwardStack.concat([currentPath])
        navigate(previousPath, false)
    }

    function goForward() {
        if (!forwardStack.length) {
            return
        }
        const nextPath = forwardStack[forwardStack.length - 1]
        forwardStack = forwardStack.slice(0, forwardStack.length - 1)
        backStack = backStack.concat([currentPath])
        navigate(nextPath, false)
    }

    function toggleSelection(path, modifiers, idx) {
        if (modifiers & Qt.ShiftModifier) {
            if (root.lastSelectedIndex < 0) {
                selectedPaths = [path]
                root.lastSelectedIndex = idx
                return
            }
            const start = Math.min(root.lastSelectedIndex, idx)
            const end = Math.max(root.lastSelectedIndex, idx)
            const range = []
            for (let i = start; i <= end; i++) {
                range.push(visibleModel.get(i).path)
            }
            selectedPaths = range
        } else if (modifiers & Qt.ControlModifier) {
            const index = selectedPaths.indexOf(path)
            if (index >= 0) {
                selectedPaths.splice(index, 1)
                selectedPaths = selectedPaths.slice()
            } else {
                selectedPaths = selectedPaths.concat([path])
            }
            root.lastSelectedIndex = idx
        } else {
            selectedPaths = [path]
            root.lastSelectedIndex = idx
        }
    }

    function activate(path, isDir) {
        if (isDir) {
            navigate(path)
        } else {
        Qt.openUrlExternally(fileUrl(path))
        }
    }

    function refreshVisibleModel() {
        if (!visibleModel) {
            return
        }
        visibleModel.clear()
        const query = searchText.trim().toLowerCase()
        for (let i = 0; i < folderModel.count; i++) {
            const fileName = folderModel.get(i, "fileName")
            if (query.length && fileName.toLowerCase().indexOf(query) < 0) {
                continue
            }
            visibleModel.append({
                name: fileName,
                path: folderModel.get(i, "filePath"),
                isDir: folderModel.get(i, "fileIsDir"),
                size: folderModel.get(i, "fileSize"),
                modified: folderModel.get(i, "fileModified")
            })
        }
    }

    // Selection helpers
    function selectRange(start, end) {
        const s = Math.max(0, Math.min(start, end))
        const e = Math.min(visibleModel.count - 1, Math.max(start, end))
        const range = []
        for (let i = s; i <= e; i++) {
            range.push(visibleModel.get(i).path)
        }
        selectedPaths = range
    }

    function fittedGridCellWidth(availableWidth, targetWidth) {
        const usableWidth = Math.max(1, availableWidth)
        const columns = Math.max(1, Math.floor(usableWidth / targetWidth))
        return Math.floor(usableWidth / columns)
    }

    function openContextMenu(file, mouse) {
        contextFile = file
        if (selectedPaths.indexOf(file.path) < 0) {
            selectedPaths = [file.path]
        }
        fileContextMenu.popup()
    }

    function openFolderContextMenu(mouse) {
        contextFile = ({})
        selectedPaths = []
        fileContextMenu.popup()
    }

    function showInfoPanel(fileInfo) {
        infoPanelFile = fileInfo
        infoPanelVisible = true
    }

    function hideInfoPanel() {
        infoPanelVisible = false
    }

    function terminalPathFor(fileInfo) {
        if (fileInfo && fileInfo.path) {
            return fileInfo.path
        }
        return currentPath
    }

    function fileNameFromPath(path) {
        const slash = path.lastIndexOf("/")
        return slash >= 0 ? path.slice(slash + 1) : path
    }

    function clipboardSourcePaths() {
        if (selectedPaths.length) {
            return selectedPaths.slice()
        }
        if (contextFile.path) {
            return [contextFile.path]
        }
        return []
    }

    function hasClipboardSource() {
        return selectedPaths.length > 0 || !!contextFile.path
    }

    function copySelected() {
        const paths = clipboardSourcePaths()
        if (!paths.length) {
            return
        }
        clipboardPaths = paths
        clipboardMode = "copy"
        fileOps.copyToClipboard(paths, false)
    }

    function cutSelected() {
        const paths = clipboardSourcePaths()
        if (!paths.length) {
            return
        }
        clipboardPaths = paths
        clipboardMode = "cut"
        fileOps.copyToClipboard(paths, true)
    }

    function pasteClipboard() {
        const systemPaths = fileOps.clipboardFilePaths()
        const pathsToPaste = systemPaths.length ? systemPaths : clipboardPaths
        const modeToPaste = systemPaths.length ? fileOps.clipboardMode() : clipboardMode
        if (!pathsToPaste.length || !modeToPaste) {
            return
        }

        let pastedPaths = []
        let completed = true
        for (let i = 0; i < pathsToPaste.length; i++) {
            const sourcePath = pathsToPaste[i]
            const targetPath = fileOps.uniquePath(currentPath, fileNameFromPath(sourcePath))
            if (!targetPath) {
                completed = false
                continue
            }

            const didPaste = modeToPaste === "cut"
                ? fileOps.moveItem(sourcePath, targetPath)
                : fileOps.copyItem(sourcePath, targetPath)
            completed = completed && didPaste
            if (didPaste) {
                pastedPaths.push(targetPath)
            }
        }

        if (modeToPaste === "cut" && completed) {
            clipboardPaths = []
            clipboardMode = ""
        }
        selectedPaths = pastedPaths
        reloadCurrentFolder()
    }

    function hasPasteSource() {
        return !!currentPath && (clipboardPaths.length > 0 || fileOps.hasClipboardFiles())
    }

    function copyPathToClipboard(path) {
        clipboardHelper.text = path
        clipboardHelper.selectAll()
        clipboardHelper.copy()
    }

    function reloadCurrentFolder() {
        folderModel.folder = ""
        folderModel.folder = fileUrl(currentPath)
        refreshVisibleModel()
    }

    FolderListModel {
        id: folderModel
        folder: root.fileUrl(root.currentPath)
        showDirs: true
        showFiles: true
        showDotAndDotDot: false
        showHidden: false
        sortField: FolderListModel.Name
        onCountChanged: root.refreshVisibleModel()
        onFolderChanged: root.refreshVisibleModel()
        Component.onCompleted: root.refreshVisibleModel()
    }

    ListModel {
        id: visibleModel
    }

    TextInput {
        id: clipboardHelper
        visible: false
    }

    onSearchTextChanged: refreshVisibleModel()

    Connections {
        target: iconThemeWatcher
        onThemeChanged: function(newTheme) {
            // bump version to force image provider reloads in QML
            iconThemeVersion = iconThemeVersion + 1
            // clear cached thumbnails and refresh visible items
            refreshVisibleModel()
        }
    }

    Connections {
        target: systemInfo
        function onSystemThemeChanged() {
            root.applySystemTheme()
        }
    }

    component ThemeIcon: Image {
        property string name
        source: root.themeIcon(name)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
    }

    component StyledMenuItem: MenuItem {
        id: menuItem
        property string iconName: "application-x-executable"
        property string shortcutText: ""

        implicitWidth: 236
        implicitHeight: 36
        opacity: enabled ? 1.0 : 0.46

        contentItem: RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: 7
                color: menuItem.highlighted && menuItem.enabled ? Theme.colors.accentSoft : Theme.colors.control
                border.width: 1
                border.color: Theme.colors.hairline

                ThemeIcon {
                    anchors.centerIn: parent
                    name: menuItem.iconName
                    width: 16
                    height: 16
                }
            }

            Text {
                Layout.fillWidth: true
                text: menuItem.text
                color: Theme.colors.textPrimary
                font.pixelSize: 13
                font.weight: menuItem.highlighted && menuItem.enabled ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            Text {
                visible: menuItem.shortcutText.length > 0
                text: menuItem.shortcutText
                color: Theme.colors.textFaint
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
        }

        background: Rectangle {
            x: 6
            y: 2
            width: parent.width - 12
            height: parent.height - 4
            radius: 9
            color: menuItem.highlighted && menuItem.enabled ? Theme.colors.controlHover : "transparent"
        }
    }

    component StyledMenuSeparator: MenuSeparator {
        topPadding: 5
        bottomPadding: 5
        contentItem: Rectangle {
            implicitHeight: 1
            implicitWidth: 1
            color: Theme.colors.divider
        }
    }

    Menu {
        id: fileContextMenu
        width: 236

        margins: 8
        padding: 8

        background: Rectangle {
            implicitWidth: 236
            radius: 14
            color: Theme.colors.previewSurface
            border.width: 1
            border.color: Theme.colors.hairline

            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowBlur: 0.54
                shadowOpacity: root.darkMode ? 0.38 : 0.16
                shadowVerticalOffset: 12
            }
        }

        StyledMenuItem {
            text: "Open"
            iconName: "document-open"
            enabled: !!root.contextFile.path
            onTriggered: root.activate(root.contextFile.path, root.contextFile.isDir)
        }
        StyledMenuItem {
            text: "Open with Default App"
            iconName: "application-x-executable"
            enabled: !!root.contextFile.path && !root.contextFile.isDir
            onTriggered: Qt.openUrlExternally(root.fileUrl(root.contextFile.path))
        }
        StyledMenuSeparator {}
        StyledMenuItem {
            text: "Copy"
            iconName: "edit-copy"
            shortcutText: "Ctrl+C"
            enabled: root.hasClipboardSource()
            onTriggered: root.copySelected()
        }
        StyledMenuItem {
            text: "Paste"
            iconName: "edit-paste"
            shortcutText: "Ctrl+V"
            enabled: root.hasPasteSource()
            onTriggered: root.pasteClipboard()
        }
        StyledMenuItem {
            text: "Cut"
            iconName: "edit-cut"
            shortcutText: "Ctrl+X"
            enabled: root.hasClipboardSource()
            onTriggered: root.cutSelected()
        }
        StyledMenuSeparator {}
        StyledMenuItem {
            text: "Copy Path"
            iconName: "edit-copy-path"
            enabled: !!root.contextFile.path
            onTriggered: root.copyPathToClipboard(root.contextFile.path)
        }
        StyledMenuItem {
            text: "Show Parent Folder"
            iconName: "go-up"
            enabled: !!root.contextFile.path
            onTriggered: {
                const slash = root.contextFile.path.lastIndexOf("/")
                if (slash > 0) {
                    root.navigate(root.contextFile.path.slice(0, slash))
                }
            }
        }
        StyledMenuSeparator {}
        StyledMenuItem {
            text: "Rename"
            iconName: "edit-rename"
            enabled: !!root.contextFile.path
            onTriggered: renamePopup.openFor(root.contextFile)
        }
        StyledMenuItem {
            text: "Move to Trash"
            iconName: "user-trash"
            enabled: !!root.contextFile.path
            onTriggered: {
                if (fileOps.moveToTrash(root.contextFile.path)) {
                    root.selectedPaths = []
                    root.reloadCurrentFolder()
                }
            }
        }
        StyledMenuItem {
            text: "New Folder Here"
            iconName: "folder-new"
            enabled: !!root.currentPath
            onTriggered: newFolderPopup.open()
        }
        StyledMenuSeparator {}
        StyledMenuItem {
            text: "Get Info"
            iconName: "dialog-information"
            enabled: !!root.contextFile.path
            onTriggered: root.showInfoPanel(root.contextFile)
        }
    }

    Popup {
        id: renamePopup
        modal: true
        focus: true
        width: 360
        height: 142
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        property var file: ({})

        function openFor(fileInfo) {
            file = fileInfo
            renameField.text = fileInfo.name
            open()
            renameField.forceActiveFocus()
            renameField.selectAll()
        }

        background: Rectangle {
            radius: 18
            color: Theme.colors.previewSurface
            border.width: 1
            border.color: Theme.colors.hairline
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Text {
                text: "Rename"
                color: Theme.colors.textPrimary
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            TextField {
                id: renameField
                Layout.fillWidth: true
                selectByMouse: true
                color: Theme.colors.textPrimary
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                Button { text: "Cancel"; onClicked: renamePopup.close() }
                Button {
                    text: "Done"
                    onClicked: {
                        if (fileOps.renameItem(renamePopup.file.path, renameField.text)) {
                            root.selectedPaths = []
                            root.reloadCurrentFolder()
                        }
                        renamePopup.close()
                    }
                }
            }
        }
    }

    Popup {
        id: newFolderPopup
        modal: true
        focus: true
        width: 360
        height: 142
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        onOpened: {
            newFolderField.text = "Untitled Folder"
            newFolderField.forceActiveFocus()
            newFolderField.selectAll()
        }

        background: Rectangle {
            radius: 18
            color: Theme.colors.previewSurface
            border.width: 1
            border.color: Theme.colors.hairline
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Text {
                text: "New Folder"
                color: Theme.colors.textPrimary
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            TextField {
                id: newFolderField
                Layout.fillWidth: true
                selectByMouse: true
                color: Theme.colors.textPrimary
                onAccepted: createButton.clicked()
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                Button { text: "Cancel"; onClicked: newFolderPopup.close() }
                Button {
                    id: createButton
                    text: "Create"
                    onClicked: {
                        if (fileOps.createFolder(root.currentPath, newFolderField.text)) {
                            root.reloadCurrentFolder()
                        }
                        newFolderPopup.close()
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.darkMode ? "#101216" : "#edf3ff" }
            GradientStop { position: 1.0; color: root.darkMode ? "#171a21" : "#dfe6f2" }
        }
    }

    Rectangle {
        id: windowChrome
        anchors.fill: parent
        anchors.margins: 30
        radius: Theme.radius.window
        color: Theme.colors.surface
        clip: true
        border.width: 1
        border.color: Theme.colors.windowStroke

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowBlur: 0.9
            shadowOpacity: root.darkMode ? 0.46 : 0.22
            shadowVerticalOffset: 26
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                id: sidebar
                Layout.fillHeight: true
                Layout.preferredWidth: 300
                color: Theme.colors.sidebarGlass

                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: Theme.colors.divider
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 28

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        Rectangle {
                            width: 50
                            height: 50
                            radius: 14
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#3B82F6" }
                                GradientStop { position: 1.0; color: "#0B62CF" }
                            }
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                shadowEnabled: true
                                shadowBlur: 0.38
                                shadowOpacity: 0.18
                                shadowVerticalOffset: 8
                            }

                            ThemeIcon {
                                anchors.centerIn: parent
                                name: "system-file-manager,folder"
                                width: 30
                                height: 30
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: "Rootlink"
                                color: Theme.colors.textPrimary
                                font.family: Theme.typography.heading
                                font.pixelSize: 18
                                font.weight: Font.Bold
                            }
                            Text {
                                text: "WAYLAND FINDER"
                                color: Theme.colors.textMuted
                                font.family: Theme.typography.monospace
                                font.pixelSize: 10
                                font.letterSpacing: 3
                            }
                        }
                    }

                    SidebarSection {
                        title: "Favorites"
                        entries: [
                            { label: "Applications", iconName: "applications-other", path: "/usr/share/applications" },
                            { label: "Downloads", iconName: "folder-download", path: homePath + "/Downloads" },
                            { label: "Desktop", iconName: "user-desktop,folder-desktop", path: homePath + "/Desktop" },
                            { label: "Documents", iconName: "folder-documents", path: homePath + "/Documents" }
                        ]
                    }

                    SidebarSection {
                        title: "Locations"
                        entries: [
                            { label: "Home", iconName: "user-home,folder-home", path: homePath },
                            { label: "System", iconName: "drive-harddisk-root,computer", path: "/" },
                            { label: "Mounted Drives", iconName: "drive-removable-media,drive-harddisk", path: "/run/media/" + userName },
                            { label: "Trash", iconName: "user-trash", path: homePath + "/.local/share/Trash/files" }
                        ]
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 104
                        radius: 16
                        color: Theme.colors.panelSubtle
                        border.width: 1
                        border.color: Theme.colors.hairline
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowBlur: 0.22
                            shadowOpacity: root.darkMode ? 0.18 : 0.06
                            shadowVerticalOffset: 8
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: 19
                                color: Theme.colors.surface
                                border.width: 1
                                border.color: Theme.colors.hairline

                                ThemeIcon {
                                    anchors.centerIn: parent
                                    name: "drive-harddisk"
                                    width: 22
                                    height: 22
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    Layout.fillWidth: true
                                    text: "System Storage"
                                    color: Theme.colors.textPrimary
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: formatStorageSummary()
                                    color: Theme.colors.textMuted
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 6
                                    radius: 3
                                    color: Theme.colors.controlPressed
                                    clip: true

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: parent.width * Math.min(1, Math.max(0, systemInfo.usagePercent / 100))
                                        radius: 3
                                        color: systemInfo.usagePercent >= 90 ? Theme.colors.typePdf : Theme.colors.accent

                                        Behavior on width {
                                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: Math.round(systemInfo.usagePercent) + "% used"
                                    color: Theme.colors.textFaint
                                    font.family: Theme.typography.monospace
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Rectangle {
                    id: toolbar
                    Layout.fillWidth: true
                    Layout.preferredHeight: 80
                    color: Theme.colors.surface

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.colors.divider
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 24
                        anchors.rightMargin: 24
                        anchors.topMargin: 16
                        anchors.bottomMargin: 16
                        height: 48
                        spacing: 12

                        NavPill {
                            Layout.preferredWidth: 82
                            Layout.preferredHeight: 48
                        }

                        Rectangle {
                            Layout.preferredWidth: 180
                            Layout.preferredHeight: 48
                            radius: 14
                            color: Theme.colors.control
                            border.width: 1
                            border.color: Theme.colors.hairline
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                shadowEnabled: true
                                shadowBlur: 0.2
                                shadowOpacity: 0.06
                                shadowVerticalOffset: 4
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 12
                                spacing: 8

                                ThemeIcon {
                                    name: "user-home,folder-home"
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                }

                                Text {
                                    text: "/"
                                    color: Theme.colors.textFaint
                                    font.pixelSize: 16
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: currentFolderName(root.currentPath)
                                    elide: Text.ElideRight
                                    color: Theme.colors.textPrimary
                                    font.family: Theme.typography.heading
                                    font.pixelSize: 17
                                    font.weight: Font.Medium
                                }

                                Text {
                                    text: "/"
                                    color: Theme.colors.textFaint
                                    font.pixelSize: 16
                                }

                                Text {
                                    text: "~"
                                    color: Theme.colors.textMuted
                                    font.pixelSize: 13
                                }
                            }
                        }

                        SearchField {
                            Layout.fillWidth: true
                            Layout.maximumWidth: 360
                            Layout.preferredHeight: 48
                            onQueryChanged: root.searchText = query
                        }

                        ViewSwitch {
                            Layout.preferredWidth: 132
                            Layout.preferredHeight: 42
                            currentMode: root.viewMode
                            onModeSelected: mode => root.viewMode = mode
                        }

                        ThemeToggle {
                            Layout.preferredWidth: 48
                            Layout.preferredHeight: 48
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.colors.surface

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animation_duration_short }
                    }

                    MouseArea {
                        id: rubberArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton
                        property bool dragging: false
                        property real startX: 0
                        property real startY: 0

                        onPressed: {
                            dragging = true
                            startX = mouse.x
                            startY = mouse.y
                            rubberRect.x = startX
                            rubberRect.y = startY
                            rubberRect.width = 0
                            rubberRect.height = 0
                            rubberRect.visible = true
                        }

                        onPositionChanged: {
                            if (!dragging) return
                            const x = Math.min(startX, mouse.x)
                            const y = Math.min(startY, mouse.y)
                            const w = Math.abs(mouse.x - startX)
                            const h = Math.abs(mouse.y - startY)
                            rubberRect.x = x
                            rubberRect.y = y
                            rubberRect.width = w
                            rubberRect.height = h

                            // live selection: check delegates
                            const sel = []
                            function checkChildren(container) {
                                if (!container) return
                                for (let i = 0; i < container.children.length; i++) {
                                    const child = container.children[i]
                                    if (!child || !child.x || !child.y) continue
                                    const pt = child.mapToItem(rubberArea, 0, 0)
                                    const crect = Qt.rect(pt.x, pt.y, child.width, child.height)
                                    const rrect = Qt.rect(rubberRect.x, rubberRect.y, rubberRect.width, rubberRect.height)
                                    if (crect.intersects(rrect)) {
                                        if (child.path && sel.indexOf(child.path) === -1) sel.push(child.path)
                                    }
                                }
                            }
                            checkChildren(gridView.contentItem)
                            checkChildren(previewGridView.contentItem)
                            checkChildren(listView.contentItem)
                            selectedPaths = sel
                        }

                        onReleased: {
                            dragging = false
                            rubberRect.visible = false
                        }
                    }

                    Rectangle {
                        id: rubberRect
                        visible: false
                        color: Theme.colors.accent + "33"
                        border.color: Theme.colors.accent
                        border.width: 1
                        z: 100
                    }

                    GridView {
                        id: gridView
                        anchors.fill: parent
                        anchors.leftMargin: root.fileGridMargin
                        anchors.rightMargin: root.fileGridMargin
                        anchors.topMargin: root.searchText.length ? 74 : 34
                        anchors.bottomMargin: 34
                        visible: root.viewMode === "grid"
                        clip: true
                        model: visibleModel
                        property real targetCellWidth: 150 * root.iconScale
                        cellWidth: root.fittedGridCellWidth(width, targetCellWidth)
                        cellHeight: 164 * root.iconScale

                        add: Transition {
                            NumberAnimation { properties: "opacity,scale"; from: 0.84; to: 1; duration: 170; easing.type: Easing.OutCubic }
                        }

                        delegate: FileTile {
                            width: gridView.cellWidth
                            height: gridView.cellHeight
                            name: model.name
                            path: model.path
                            isDir: model.isDir
                            size: model.size
                            modified: model.modified
                            previewMode: false
                            selected: root.selectedPaths.indexOf(model.path) >= 0
                            onClicked: mouse => root.toggleSelection(model.path, mouse.modifiers, index)
                            onDoubleClicked: root.activate(model.path, model.isDir)
                            onContextRequested: mouse => root.openContextMenu({ name: model.name, path: model.path, isDir: model.isDir, size: model.size, modified: model.modified }, mouse)
                        }
                    }

                    GridView {
                        id: previewGridView
                        anchors.fill: parent
                        anchors.leftMargin: root.fileGridMargin
                        anchors.rightMargin: root.fileGridMargin
                        anchors.topMargin: root.searchText.length ? 74 : 34
                        anchors.bottomMargin: 34
                        visible: root.viewMode === "preview"
                        clip: true
                        model: visibleModel
                        property real targetCellWidth: 174 * root.iconScale
                        cellWidth: root.fittedGridCellWidth(width, targetCellWidth)
                        cellHeight: 188 * root.iconScale

                        delegate: FileTile {
                            width: previewGridView.cellWidth
                            height: previewGridView.cellHeight
                            name: model.name
                            path: model.path
                            isDir: model.isDir
                            size: model.size
                            modified: model.modified
                            previewMode: true
                            selected: root.selectedPaths.indexOf(model.path) >= 0
                            onClicked: mouse => root.toggleSelection(model.path, mouse.modifiers, index)
                            onDoubleClicked: root.activate(model.path, model.isDir)
                            onContextRequested: mouse => root.openContextMenu({ name: model.name, path: model.path, isDir: model.isDir, size: model.size, modified: model.modified }, mouse)
                        }
                    }

                    ListView {
                        id: listView
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        anchors.topMargin: root.searchText.length ? 68 : 18
                        anchors.bottomMargin: 18
                        visible: root.viewMode === "list"
                        clip: true
                        model: visibleModel
                        spacing: 4

                        delegate: FileRow {
                            width: listView.width
                            name: model.name
                            path: model.path
                            isDir: model.isDir
                            size: model.size
                            modified: model.modified
                            selected: root.selectedPaths.indexOf(model.path) >= 0
                            onClicked: mouse => root.toggleSelection(model.path, mouse.modifiers, index)
                            onDoubleClicked: root.activate(model.path, model.isDir)
                            onContextRequested: mouse => root.openContextMenu({ name: model.name, path: model.path, isDir: model.isDir, size: model.size, modified: model.modified }, mouse)
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 26
                        anchors.rightMargin: 26
                        anchors.topMargin: 18
                        height: 38
                        radius: 19
                        visible: root.searchText.length > 0
                        color: Theme.colors.control
                        border.width: 1
                        border.color: Theme.colors.hairline

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 12
                            spacing: 8

                            ThemeIcon {
                                name: "edit-find,system-search"
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Searching this folder for \"" + root.searchText + "\""
                                color: Theme.colors.textPrimary
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Text {
                                text: visibleModel.count + " matches"
                                color: Theme.colors.textMuted
                                font.pixelSize: 12
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 80, 420)
                        spacing: 10
                        visible: visibleModel.count === 0
                        z: 5

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 62
                            Layout.preferredHeight: 56
                            radius: 16
                            color: Theme.colors.control
                            border.width: 1
                            border.color: Theme.colors.hairline

                            ThemeIcon {
                                anchors.centerIn: parent
                                name: root.searchText.length ? "edit-find,system-search" : "folder"
                                width: 34
                                height: 34
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.searchText.length ? "No matching files" : "This folder is empty"
                            color: Theme.colors.textPrimary
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.searchText.length ? "Try a different search in this folder." : root.displayPath(root.currentPath)
                            color: Theme.colors.textMuted
                            font.pixelSize: 12
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                        }
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    color: Theme.colors.statusBar

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        spacing: 16

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Text {
                                text: root.selectedPaths.length ? root.selectedPaths.length + " selected" : visibleModel.count + (root.searchText.length ? " matches" : " items visible")
                                color: Theme.colors.textMuted
                                font.family: Theme.typography.monospace
                                font.pixelSize: 11
                            }

                            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: Theme.colors.divider }

                            Text {
                                text: formatSize(systemInfo.availableBytes) + " free"
                                color: Theme.colors.textMuted
                                font.family: Theme.typography.monospace
                                font.pixelSize: 11
                            }
                        }

                        RowLayout {
                            Layout.preferredWidth: 210
                            spacing: 10
                            visible: root.viewMode !== "list"

                            ThemeIcon {
                                name: "zoom-out,list-remove"
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                            }

                            Slider {
                                Layout.fillWidth: true
                                from: 0.82
                                to: 1.35
                                value: root.iconScale
                                onValueChanged: root.iconScale = value
                            }

                            ThemeIcon {
                                name: "zoom-in,list-add"
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            layoutDirection: Qt.RightToLeft
                            spacing: 12

                            RowLayout {
                                spacing: 6
                                ThemeIcon {
                                    name: "preferences-system,settings"
                                    Layout.preferredWidth: 15
                                    Layout.preferredHeight: 15
                                }
                                Text {
                                    text: "Settings"
                                    color: Theme.colors.textPrimary
                                    font.family: Theme.typography.monospace
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: Theme.colors.divider }

                            RowLayout {
                                spacing: 6
                                ThemeIcon {
                                    name: "utilities-terminal,terminal"
                                    Layout.preferredWidth: 15
                                    Layout.preferredHeight: 15
                                }
                                Text {
                                    text: "Terminal"
                                    color: Theme.colors.textPrimary
                                    font.family: Theme.typography.monospace
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: inspector
                Layout.fillHeight: true
                Layout.preferredWidth: root.infoPanelVisible ? 300 : 0
                Layout.leftMargin: root.infoPanelVisible ? 12 : 0
                visible: root.infoPanelVisible
                clip: true
                radius: 24
                color: Theme.colors.previewSurface
                border.width: 1
                border.color: Theme.colors.hairline

                layer.enabled: root.infoPanelVisible
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowBlur: 0.34
                    shadowOpacity: root.darkMode ? 0.30 : 0.12
                    shadowHorizontalOffset: -8
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 18

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            Layout.fillWidth: true
                            text: "Get Info"
                            color: Theme.colors.textPrimary
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        Button {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            padding: 0
                            text: ""
                            background: Rectangle {
                                radius: 12
                                color: parent.down ? Theme.colors.controlHover : (parent.hovered ? Theme.colors.control : "transparent")
                                border.width: parent.hovered ? 1 : 0
                                border.color: Theme.colors.hairline
                            }
                            contentItem: Text {
                                text: ""
                            }
                            ThemeIcon {
                                anchors.centerIn: parent
                                name: "window-close,dialog-close"
                                width: 16
                                height: 16
                            }
                            onClicked: root.hideInfoPanel()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 190
                        radius: 20
                        clip: true
                        color: "#07111a"

                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#07111a" }
                            GradientStop { position: 0.58; color: "#0f2530" }
                            GradientStop { position: 1.0; color: "#02070b" }
                        }

                        layer.enabled: true
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowBlur: 0.28
                            shadowOpacity: 0.16
                            shadowVerticalOffset: 8
                        }

                        Rectangle {
                            width: parent.width * 0.62
                            height: parent.height * 0.42
                            anchors.centerIn: parent
                            radius: 8
                            color: "#1a2a31"
                            border.width: 1
                            border.color: "#ffffff44"
                            rotation: -1

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 8
                                radius: 6
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#415866" }
                                    GradientStop { position: 0.35; color: "#ecfdff" }
                                    GradientStop { position: 0.58; color: "#91b8c9" }
                                    GradientStop { position: 1.0; color: "#0b1c24" }
                                }
                                opacity: 0.82
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 34
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#00ffffff" }
                                GradientStop { position: 1.0; color: "#48aeefff" }
                            }
                            opacity: 0.32
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: root.infoPanelFile.name || "Item"
                            color: Theme.colors.textPrimary
                            font.pixelSize: 19
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.displayPath(root.infoPanelFile.path || root.currentPath)
                            color: Theme.colors.textMuted
                            font.pixelSize: 13
                            elide: Text.ElideMiddle
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 18
                        columnSpacing: 14

                        Text { text: "Kind"; color: Theme.colors.textFaint; font.family: Theme.typography.monospace; font.pixelSize: 11 }
                        Text { Layout.fillWidth: true; text: root.infoPanelFile.isDir ? "Folder" : extensionLabel(root.infoPanelFile.name || "") + " file"; color: Theme.colors.textPrimary; font.pixelSize: 15; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight }
                        Text { text: "Size"; color: Theme.colors.textFaint; font.family: Theme.typography.monospace; font.pixelSize: 11 }
                        Text { Layout.fillWidth: true; text: root.infoPanelFile.isDir ? "--" : formatSize(root.infoPanelFile.size || 0); color: Theme.colors.textPrimary; font.pixelSize: 15; horizontalAlignment: Text.AlignRight }
                        Text { text: "Modified"; color: Theme.colors.textFaint; font.family: Theme.typography.monospace; font.pixelSize: 11 }
                        Text { Layout.fillWidth: true; text: formatDate(root.infoPanelFile.modified); color: Theme.colors.textPrimary; font.pixelSize: 15; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight }
                    }

                    Item { Layout.fillHeight: true }

                    Button {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 50
                        text: "Open in Terminal"
                        background: Rectangle {
                            radius: 14
                            color: parent.down ? "#1D4ED8" : (parent.hovered ? "#1D5FDB" : Theme.colors.accent)
                        }
                        contentItem: Text {
                            text: parent.text
                            color: "white"
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        scale: hovered ? 1.015 : 1
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        onClicked: fileOps.openTerminalAt(root.terminalPathFor(root.infoPanelFile))
                    }
                }
            }
        }
    }

    component SidebarSection: ColumnLayout {
        property string title
        property var entries: []
        spacing: 6
        Layout.fillWidth: true

        Text {
            text: title.toUpperCase()
            color: Theme.colors.textFaint
            font.pixelSize: 10
            font.weight: Font.DemiBold
            font.family: Theme.typography.monospace
            font.letterSpacing: 3
            leftPadding: 18
            bottomPadding: 4
        }

        Repeater {
            model: entries
            delegate: Rectangle {
                id: sidebarNavItem
                Layout.fillWidth: true
                height: 44
                radius: 14
                readonly property bool active: root.currentPath === modelData.path
                color: active ? Theme.colors.accent : (mouseArea.containsMouse ? Theme.colors.sidebarHover : "transparent")
                scale: mouseArea.pressed ? 0.985 : 1

                Behavior on color {
                    ColorAnimation { duration: 180; easing.type: Easing.InOutCubic }
                }
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                layer.enabled: active
                layer.effect: MultiEffect {
                    shadowEnabled: sidebarNavItem.active
                    shadowBlur: 0.36
                    shadowOpacity: 0.24
                    shadowVerticalOffset: 8
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 12

                    ThemeIcon {
                        name: modelData.iconName || "folder"
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.label
                        color: sidebarNavItem.active ? "white" : Theme.colors.textPrimary
                        font.pixelSize: 15
                        font.weight: sidebarNavItem.active ? Font.Bold : Font.Normal
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (String(modelData.path).indexOf("network://") === 0) {
                            Qt.openUrlExternally(modelData.path)
                        } else {
                            root.navigate(modelData.path)
                        }
                    }
                }
            }
        }
    }

    component CapsuleButton: Button {
        id: capsuleButton
        property string iconName: text
        implicitWidth: 42
        implicitHeight: 38
        padding: 0
        opacity: enabled ? 1 : 0.42

        Behavior on opacity {
            NumberAnimation { duration: 130 }
        }

        background: Rectangle {
            radius: 19
            color: capsuleButton.down ? Theme.colors.controlPressed : (capsuleButton.hovered ? Theme.colors.controlHover : Theme.colors.control)
            border.width: 1
            border.color: Theme.colors.hairline
        }

        contentItem: ThemeIcon {
            name: capsuleButton.iconName
            opacity: capsuleButton.enabled ? 1 : 0.45
        }
    }

    component TrafficLight: Rectangle {
        property color dotColor: "#ff5f57"
        width: 12
        height: 12
        radius: 6
        color: dotColor
        border.width: 1
        border.color: Theme.colors.hairline
        opacity: 0.92
    }

    component NavPill: Rectangle {
        radius: height / 2
        color: Theme.colors.control
        border.width: 1
        border.color: Theme.colors.hairline

        RowLayout {
            anchors.fill: parent
            anchors.margins: 3
            spacing: 2

            Button {
                Layout.fillWidth: true
                Layout.fillHeight: true
                enabled: root.backStack.length > 0
                padding: 0
                background: Rectangle {
                    radius: 18
                    color: parent.down ? Theme.colors.controlPressed : (parent.hovered ? Theme.colors.controlHover : "transparent")
                }
                contentItem: ThemeIcon {
                    name: "go-previous,go-previous-symbolic"
                    opacity: parent.enabled ? 1 : 0.42
                }
                onClicked: root.goBack()
            }

            Button {
                Layout.fillWidth: true
                Layout.fillHeight: true
                enabled: root.forwardStack.length > 0
                padding: 0
                background: Rectangle {
                    radius: 18
                    color: parent.down ? Theme.colors.controlPressed : (parent.hovered ? Theme.colors.controlHover : "transparent")
                }
                contentItem: ThemeIcon {
                    name: "go-next,go-next-symbolic"
                    opacity: parent.enabled ? 1 : 0.42
                }
                onClicked: root.goForward()
            }
        }
    }

    component SearchField: Rectangle {
        id: searchField
        signal queryChanged(string query)
        radius: height / 2
        color: Theme.colors.control
        border.width: 1
        border.color: searchInput.activeFocus ? Theme.colors.accent : Theme.colors.hairline

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12
            spacing: 8

            ThemeIcon {
                name: "edit-find,system-search"
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
            }

            TextField {
                id: searchInput
                Layout.fillWidth: true
                placeholderText: "Search"
                placeholderTextColor: Theme.colors.textFaint
                color: Theme.colors.textPrimary
                font.pixelSize: 13
                selectByMouse: true
                background: Item {}
                onTextChanged: searchField.queryChanged(text)
            }

            Button {
                visible: searchInput.text.length > 0
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                padding: 0
                background: Rectangle {
                    radius: 12
                    color: parent.hovered ? Theme.colors.controlHover : "transparent"
                }
                contentItem: ThemeIcon {
                    name: "edit-clear,window-close"
                }
                onClicked: searchInput.text = ""
            }
        }
    }

    component ThemeToggle: Button {
        id: themeToggle
        padding: 0
        hoverEnabled: true

        background: Rectangle {
            radius: height / 2
            color: themeToggle.down ? Theme.colors.controlPressed : (themeToggle.hovered ? Theme.colors.controlHover : Theme.colors.control)
            border.width: 1
            border.color: Theme.colors.hairline
        }

        contentItem: ThemeIcon {
            name: Theme.colors.isDark ? "weather-clear,display-brightness" : "weather-clear-night,preferences-desktop-theme"
        }

        ToolTip.visible: hovered
        ToolTip.text: root.followSystemTheme ? "Using system theme" : (Theme.colors.isDark ? "Light mode" : "Dark mode")

        onClicked: {
            root.followSystemTheme = false
            Theme.colors.isDark = !Theme.colors.isDark
        }
    }

    component ViewSwitch: Rectangle {
        id: viewSwitch
        property string currentMode: "grid"
        signal modeSelected(string mode)
        Layout.preferredWidth: 132
        Layout.preferredHeight: 42
        radius: 21
        color: Theme.colors.control
        border.width: 1
        border.color: Theme.colors.hairline

        RowLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 4

            ModeButton {
                iconName: "view-grid,view-list-icons"
                mode: "grid"
                selected: viewSwitch.currentMode === mode
                onSelectedMode: mode => viewSwitch.modeSelected(mode)
            }
            ModeButton {
                iconName: "view-list-details,view-list"
                mode: "list"
                selected: viewSwitch.currentMode === mode
                onSelectedMode: mode => viewSwitch.modeSelected(mode)
            }
            ModeButton {
                iconName: "view-preview,view-file-columns"
                mode: "preview"
                selected: viewSwitch.currentMode === mode
                onSelectedMode: mode => viewSwitch.modeSelected(mode)
            }
        }
    }

    component ModeButton: Rectangle {
        property string iconName
        property string mode
        property bool selected: false
        signal selectedMode(string mode)
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 17
        color: selected ? Theme.colors.accent : "transparent"

        ThemeIcon {
            anchors.centerIn: parent
            name: iconName
            width: 18
            height: 18
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: selectedMode(mode)
        }
    }

    component FileTile: Rectangle {
        id: tile
        property string name
        property string path
        property bool isDir
        property int size
        property date modified
        property bool previewMode: false
        property bool selected: false
        signal clicked(var mouse)
        signal doubleClicked()
        signal contextRequested(var mouse)

        radius: 18
        color: selected ? Theme.colors.selection : (tileMouse.containsMouse ? Theme.colors.tileHover : "transparent")
        border.width: selected ? 1 : 0
        border.color: selected ? "#2563EB33" : "transparent"
        scale: tileMouse.containsMouse ? 1.03 : 1.0

        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.InOutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 80 * root.iconScale
                Layout.preferredHeight: 80 * root.iconScale
                radius: isDir ? 0 : 18
                color: isDir ? "transparent" : iconBackColor(name, false)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: isDir ? "transparent" : Qt.lighter(iconBackColor(name, false), 1.18) }
                    GradientStop { position: 1.0; color: isDir ? "transparent" : iconBackColor(name, false) }
                }
                border.width: isDir ? 0 : 1
                border.color: Theme.colors.hairline
                clip: true
                layer.enabled: !isDir
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowBlur: 0.38
                    shadowOpacity: root.darkMode ? 0.24 : 0.16
                    shadowVerticalOffset: 8
                }

                Image {
                    anchors.fill: parent
                    anchors.margins: 2
                    visible: tile.previewMode && isImageFile(name) && !isDir
                    source: root.fileUrl(path)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }

                Rectangle {
                    visible: false
                    x: 14
                    y: 18
                    width: 28
                    height: 9
                    radius: 4
                    color: "#bfdbfe"
                    opacity: 0.96
                }

                Rectangle {
                    visible: !isDir && !(tile.previewMode && isImageFile(name))
                    anchors.right: parent.right
                    anchors.top: parent.top
                    width: 18
                    height: 18
                    radius: 4
                    color: Qt.lighter(iconBackColor(name, false), 1.22)
                    opacity: 0.7
                }

                Image {
                    anchors.centerIn: parent
                    visible: !(tile.previewMode && isImageFile(name) && !isDir)
                    source: root.fileIconSource(path)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    width: parent.width * (isDir ? 0.92 : 0.7)
                    height: parent.height * (isDir ? 0.92 : 0.7)
                }

                Rectangle {
                    visible: !isDir
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    width: Math.max(32, badgeText.implicitWidth + 14)
                    height: 18
                    radius: 9
                    color: "#33000000"

                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: fileBadge(name)
                        color: "white"
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: name
                color: Theme.colors.textPrimary
                font.pixelSize: 14
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: {
                if (mouse.button === Qt.RightButton) {
                    tile.contextRequested(mouse)
                } else {
                    tile.clicked(mouse)
                }
            }
            onDoubleClicked: tile.doubleClicked()
        }
    }

    component FileRow: Rectangle {
        id: row
        property string name
        property string path
        property bool isDir
        property int size
        property date modified
        property bool selected: false
        property bool compact: false
        signal clicked(var mouse)
        signal doubleClicked()
        signal contextRequested(var mouse)

        height: compact ? 42 : 48
        radius: 14
        color: selected ? Theme.colors.selection : (rowMouse.containsMouse ? Theme.colors.tileHover : "transparent")

        Behavior on color { ColorAnimation { duration: 120 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 14
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 26
                radius: isDir ? 0 : 8
                color: isDir ? "transparent" : iconBackColor(name, false)
                border.width: isDir ? 0 : 1
                border.color: Theme.colors.hairline

                Image {
                    anchors.centerIn: parent
                    source: root.fileIconSource(path)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    width: isDir ? 24 : 18
                    height: isDir ? 24 : 18
                }
            }

            Text {
                Layout.fillWidth: true
                text: name
                color: Theme.colors.textPrimary
                font.pixelSize: 13
                elide: Text.ElideRight
            }

            Text {
                visible: !compact
                Layout.preferredWidth: 110
                text: isDir ? "Folder" : formatSize(size)
                color: Theme.colors.textMuted
                font.pixelSize: 12
                horizontalAlignment: Text.AlignRight
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: {
                if (mouse.button === Qt.RightButton) {
                    row.contextRequested(mouse)
                } else {
                    row.clicked(mouse)
                }
            }
            onDoubleClicked: row.doubleClicked()
        }
    }

    function extensionLabel(name) {
        const dot = name.lastIndexOf(".")
        if (dot < 0 || dot === name.length - 1) {
            return "FILE"
        }
        return name.slice(dot + 1, dot + 5).toUpperCase()
    }

    function currentFolderName(path) {
        if (!path || path === "/") {
            return "System"
        }
        const parts = path.split("/").filter(Boolean)
        if (!parts.length) {
            return "System"
        }
        if (homePath && path === homePath) {
            return "Home"
        }
        return parts[parts.length - 1]
    }

    function extension(name) {
        const dot = name.lastIndexOf(".")
        return dot >= 0 ? name.slice(dot + 1).toLowerCase() : ""
    }

    function isDotFile(name) {
        return name.length > 1 && name.charAt(0) === "."
    }

    function isImageFile(name) {
        const ext = extension(name)
        return ["png", "jpg", "jpeg", "webp", "gif", "svg", "heic"].indexOf(ext) >= 0
    }

    function fileBadge(name) {
        const ext = extension(name)
        if (isDotFile(name)) return "HID"
        if (["desktop", "appimage", "app", "bin", "exe"].indexOf(ext) >= 0) return "APP"
        if (["ppt", "pptx", "pps", "ppsx", "odp", "key"].indexOf(ext) >= 0) return "PPT"
        if (!ext) return "FILE"
        if (ext.length > 4) return ext.slice(0, 4).toUpperCase()
        return ext.toUpperCase()
    }

    function iconBackColor(name, isDir) {
        if (isDir) return Theme.colors.folderBack
        const ext = extension(name)
        if (isDotFile(name)) return Theme.colors.typeHidden
        if (["desktop", "appimage", "app", "bin", "exe"].indexOf(ext) >= 0) return Theme.colors.typeApplication
        if (["ppt", "pptx", "pps", "ppsx", "odp", "key"].indexOf(ext) >= 0) return Theme.colors.typePresentation
        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "heic"].indexOf(ext) >= 0) return Theme.colors.typeImage
        if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(ext) >= 0) return Theme.colors.typeVideo
        if (["mp3", "flac", "wav", "ogg", "m4a"].indexOf(ext) >= 0) return Theme.colors.typeAudio
        if (ext === "pdf") return Theme.colors.typePdf
        if (["rs", "cpp", "c", "h", "hpp", "qml", "js", "ts", "py", "go", "lua", "sh", "json", "toml", "yaml", "yml"].indexOf(ext) >= 0) return Theme.colors.typeCode
        if (["zip", "tar", "gz", "xz", "7z", "rar"].indexOf(ext) >= 0) return Theme.colors.typeArchive
        if (["md", "txt", "rst"].indexOf(ext) >= 0) return Theme.colors.typeText
        return Theme.colors.fileBack
    }

    function formatSize(bytes) {
        if (!bytes) {
            return "0 B"
        }
        const units = ["B", "KB", "MB", "GB", "TB"]
        const index = Math.min(Math.floor(Math.log(bytes) / Math.log(1024)), units.length - 1)
        return (bytes / Math.pow(1024, index)).toFixed(index === 0 ? 0 : 1) + " " + units[index]
    }

    function formatStorageSummary() {
        if (!systemInfo.totalBytes) {
            return "Storage unavailable"
        }
        return formatSize(systemInfo.availableBytes) + " free of " + formatSize(systemInfo.totalBytes)
    }

    function formatDate(value) {
        if (!value) {
            return "--"
        }

        let date = value instanceof Date ? value : new Date(value)
        if (isNaN(date.getTime()) && typeof value === "number") {
            date = new Date(value * 1000)
        }
        if (isNaN(date.getTime())) {
            return "--"
        }

        return date.toLocaleString(Qt.locale(), Locale.ShortFormat)
    }

    Shortcut { sequence: StandardKey.Back; onActivated: root.goBack() }
    Shortcut { sequence: "Alt+Left"; onActivated: root.goBack() }
    Shortcut { sequence: "Alt+Right"; onActivated: root.goForward() }
    Shortcut { sequence: "Ctrl+1"; onActivated: root.viewMode = "grid" }
    Shortcut { sequence: "Ctrl+2"; onActivated: root.viewMode = "list" }
    Shortcut { sequence: "Ctrl+3"; onActivated: root.viewMode = "preview" }
    Shortcut { sequence: "Ctrl+C"; onActivated: root.copySelected() }
    Shortcut { sequence: "Ctrl+V"; onActivated: root.pasteClipboard() }
    Shortcut { sequence: "Ctrl+X"; onActivated: root.cutSelected() }
    Shortcut { sequence: "Escape"; onActivated: root.selectedPaths = [] }
    Shortcut { sequence: "Return"; onActivated: if (root.selectedPaths.length) root.activate(root.selectedPaths[0], false) }
}
