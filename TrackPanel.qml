import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.sdk

ColumnLayout {
    id: panel
    required property var ctx
    required property bool watching
    property bool compact: true
    property string selectedBus: ""
    readonly property var media: ctx ? ctx.media : null
    readonly property var players: media ? media.players || [] : []
    readonly property int selected: players.findIndex(p => p.dbusName === selectedBus)
    readonly property var player: !media ? null : selected < 0 ? media.active : players[selected]
    readonly property bool canRun: !!ctx && ctx.permissions.has("exec")
    readonly property bool online: !!ctx && ctx.permissions.has("network") && ctx.setting("yandexApi", false)
    readonly property bool desktopKeys: !!ctx && ctx.setting("desktopKeys", false)
    readonly property string trackPath: String(player?.metadata?.["mpris:trackid"] || "")
    readonly property string track: watching && player && player.dbusName && player.trackTitle
        ? JSON.stringify([player.dbusName, player.trackTitle, (player.metadata || {})["xesam:url"] || "", player.trackArtist || "", trackPath]) : ""
    property string rating: ""
    property string mode: ""
    readonly property bool failed: mode === "error" || mode === "missingDbus"
    property int generation: 0
    spacing: ctx.s(compact ? 6 : 12)

    function update() {
        generation++;
        rating = "";
        mode = "";
        debounce.restart();
    }
    onPlayersChanged: if (selectedBus && !players.some(p => p.dbusName === selectedBus)) selectedBus = ""
    onTrackChanged: update()
    onCanRunChanged: update()
    onOnlineChanged: update()
    onDesktopKeysChanged: update()
    Component.onCompleted: update()
    Timer { id: debounce; interval: 300; onTriggered: panel.request("") }

    function request(action) {
        if (!canRun || !track || job.running) return;
        job.batch = generation;
        const info = JSON.parse(track);
        const path = info.pop();
        job.request = JSON.stringify(info.concat([action, online, ctx.dataDir, desktopKeys, path.startsWith("/") ? path : ""]));
        job.running = true;
    }
    Process {
        id: job
        property int batch: -1
        property string request
        command: ["python3", "-B", panel.ctx.path + "/rating.py"]
        stdinEnabled: true
        onStarted: write(request + "\n")
        stdout: StdioCollector { id: result }
        onExited: code => {
            if (batch !== panel.generation) { debounce.restart(); return; }
            try {
                const response = JSON.parse(result.text);
                panel.mode = code === 0 ? response.mode : "error";
                panel.rating = response.value || "";
            } catch (_) { panel.mode = "error"; }
        }
    }
    RowLayout {
        Layout.fillHeight: false
        visible: !panel.compact && panel.players.length > 0
        PluginText { text: panel.ctx.t("source"); color: panel.ctx.theme.subtext1 }
        PluginDropdown {
            Layout.fillWidth: true
            options: [panel.ctx.t("auto")].concat(panel.players.map(p => p.identity || p.dbusName))
            id: sourcePicker
            Binding { target: sourcePicker; property: "currentIndex"; value: panel.selected + 1 }
            onValueChanged: index => panel.selectedBus = panel.players[index - 1]?.dbusName || ""
        }
    }
    Playback {
        Layout.fillHeight: false
        Layout.fillWidth: true; ctx: panel.ctx; player: panel.player; watching: panel.watching
        compact: panel.compact; trackKey: panel.track
    }
    RowLayout {
        Layout.fillHeight: false
        Layout.alignment: Qt.AlignHCenter; visible: !!panel.track && panel.canRun
        Repeater {
            model: ["like", "dislike"]
            delegate: PluginButton {
                required property string modelData
                readonly property bool chosen: panel.rating === modelData
                text: panel.ctx.t(modelData)
                accentColor: chosen ? (modelData === "like" ? panel.ctx.theme.green : panel.ctx.theme.red) : panel.ctx.theme.surface1
                textColor: chosen ? panel.ctx.theme.crust : panel.ctx.theme.text
                enabled: !job.running && ["yandex", "local", "desktop"].includes(panel.mode)
                opacity: enabled ? 1 : 0.4
                onClicked: panel.request(modelData)
            }
        }
        PluginButton { text: panel.ctx.t("retry"); visible: panel.failed; enabled: !job.running; opacity: enabled ? 1 : 0.4; onClicked: panel.request("") }
    }
    PluginText {
        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
        color: panel.failed ? panel.ctx.theme.red : panel.ctx.theme.subtext0
        font.pixelSize: panel.ctx.s(12)
        text: {
            if (!panel.canRun) return panel.ctx.t("exec");
            if (!panel.track) return "";
            if (job.running || !panel.mode) return panel.ctx.t("checking");
            return panel.ctx.t(panel.mode, panel.ctx.t("error"));
        }
    }
    Item { Layout.fillHeight: true }
}
