import QtQuick
import QtQuick.Layouts
import qs.plugins
import qs.modules.components
import qs.config

ColumnLayout {
    spacing: 15
    InfoCard {
        title: "Position"
        description: "Hold right click and drag your mouse to position the widget."
        containerColor: Appearance.m3colors.m3primaryContainer
        contentColor: Appearance.syntaxHighlightingTheme
    }
}

