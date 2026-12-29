import QtQuick
import QtQuick.Layouts
import qs.sdk

PluginWindow {
    id: win
    implicitWidth: Math.min(plugin.s(548), screen ? screen.width - 32 : plugin.s(548))
    implicitHeight: Math.min(plugin.s(490), screen ? screen.height - 64 : plugin.s(490))
    keyboardFocus: true
    visible: true
    property bool library: false
    Shortcut { sequence: "Escape"; onActivated: win.library ? win.library = false : win.close() }
    PluginCard {
        anchors.fill: parent
        baseColor: win.plugin.theme.base
        ColumnLayout {
            anchors.fill: parent; anchors.margins: win.plugin.s(18); spacing: win.plugin.s(12)
            RowLayout {
                Layout.fillHeight: false
                PluginText {
                    text: win.plugin.t(win.library ? "library" : "title"); font.bold: true
                    font.pixelSize: win.plugin.s(18); Layout.fillWidth: true; elide: Text.ElideRight
                }
                PluginButton { text: win.plugin.t(win.library ? "now" : "library"); onClicked: win.library = !win.library }
                PluginButton { text: win.plugin.t("close"); onClicked: win.close() }
            }
            TrackPanel {
                visible: !win.library; ctx: win.plugin; compact: false
                watching: win.visible && !win.library; Layout.fillWidth: true; Layout.fillHeight: true
            }
            Library {
                visible: win.library; ctx: win.plugin; watching: win.visible && win.library
                Layout.fillWidth: true; Layout.fillHeight: true
            }
        }
    }
}
