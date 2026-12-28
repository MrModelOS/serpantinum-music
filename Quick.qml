import QtQuick
import qs.sdk

QuickActionTab {
    id: tab
    TrackPanel {
        anchors.fill: parent
        anchors.margins: tab.plugin.s(8)
        ctx: tab.plugin
        watching: tab.active && tab.visible
    }
}
