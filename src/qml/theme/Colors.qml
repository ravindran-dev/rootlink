pragma Singleton
import QtQuick

QtObject {
    id: colors

    // Current theme (will be set dynamically)
    property bool isDark: false

    property color background: isDark ? "#0d1016" : "#e7edf7"
    property color surface: isDark ? "#171b23" : "#ffffff"
    property color previewSurface: isDark ? "#202632" : "#ffffff"
    property color sidebarGlass: isDark ? "#151922" : "#f8fafc"
    property color toolbarGlass: isDark ? "#171b23" : "#ffffff"
    property color statusBar: isDark ? "#121722" : "#f4f7fb"
    property color control: isDark ? "#252c38" : "#eef2f7"
    property color controlHover: isDark ? "#303947" : "#e2e8f0"
    property color controlPressed: isDark ? "#3b4655" : "#d7dee9"
    property color panelSubtle: isDark ? "#202735" : "#eef3fb"
    property color tileHover: isDark ? "#232b38" : "#eef4fb"
    property color selection: isDark ? "#1e456d" : "#d7e9ff"
    property color sidebarHover: isDark ? "#263040" : "#e7eef8"
    property color accent: isDark ? "#5ab0ff" : "#2563EB"
    property color accentSoft: isDark ? "#1f3f63" : "#dbeafe"
    property color folderBack: isDark ? "#2e8fd0" : "#2563EB"
    property color folderTab: isDark ? "#5bb7ec" : "#60A5FA"
    property color fileBack: isDark ? "#2d3544" : "#ffffff"
    property color typeImage: isDark ? "#1f7a6d" : "#64c6b8"
    property color typeVideo: isDark ? "#7658ce" : "#a58cff"
    property color typeAudio: isDark ? "#b45b7b" : "#f199b5"
    property color typePdf: isDark ? "#bc4c46" : "#ff7f76"
    property color typeCode: isDark ? "#4b6587" : "#8aa6cc"
    property color typeArchive: isDark ? "#8d6d31" : "#d9b45f"
    property color typeText: isDark ? "#58616d" : "#c9c5bb"
    property color typePresentation: isDark ? "#b95f2f" : "#e67e43"
    property color typeApplication: isDark ? "#3e7a5b" : "#67b983"
    property color typeHidden: isDark ? "#4d5665" : "#a9afb8"
    property color typeTextOnColor: "#ffffff"
    property color textPrimary: isDark ? "#f7f9fc" : "#0f172a"
    property color textMuted: isDark ? "#bac4d3" : "#475569"
    property color textFaint: isDark ? "#8794a7" : "#64748b"
    property color divider: isDark ? "#343c4b" : "#cbd5e1"
    property color hairline: isDark ? "#414b5b" : "#d6dde8"
    property color windowStroke: isDark ? "#303949" : "#ffffff"

    // Compatibility aliases for older components.
    property color foreground: previewSurface
    property color sidebar_bg: sidebarGlass
    property color toolbar_bg: toolbarGlass
    property color border: divider
    property color text_primary: textPrimary
    property color text_secondary: textMuted
    property color hover_bg: tileHover
    property color selected_bg: selection
}
