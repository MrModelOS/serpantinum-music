import QtQuick
import QtQuick.Layouts
import qs.sdk

ColumnLayout {
    id: deck
    required property var ctx
    required property var player
    required property bool watching
    required property bool compact
    required property string trackKey
    readonly property real length: player && player.length > 0 ? player.length : 0
    readonly property bool seekable: !!player && player.canSeek && length > 0 && player.positionSupported
    readonly property bool playing: !!player && player.isPlaying
    property real position: 0
    property real start: -1
    property real end: -1
    property real pending: -1
    readonly property string art: String(player?.trackArtUrl || "")
    spacing: ctx.s(compact ? 5 : 10)

    component DeckButton: PluginButton {
        opacity: enabled ? 1 : 0.4
    }

    function clock(seconds) {
        const n = Math.max(0, Math.floor(seconds || 0));
        const h = Math.floor(n / 3600);
        const m = Math.floor(n / 60) % 60;
        return (h ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (n % 60 < 10 ? "0" : "") + (n % 60);
    }
    function clearLoop() { start = -1; end = -1; }
    function reset() {
        clearLoop(); pending = -1; settle.stop(); cooldown.stop();
        position = watching && player && player.positionSupported ? Math.max(0, player.position) : 0;
    }
    function seek(value) {
        if (!watching || !seekable) return;
        position = Math.max(0, Math.min(value, length));
        player.position = position;
    }
    function sample() {
        if (!watching || !player || !player.positionSupported || bar.isDragging || settle.running) return;
        position = Math.max(0, player.position);
        if (playing && end >= 0 && position >= end && !cooldown.running) {
            seek(start);
            cooldown.restart();
        }
    }
    onTrackKeyChanged: reset()
    onPlayerChanged: reset()
    onWatchingChanged: reset()
    onSeekableChanged: if (!seekable) clearLoop()
    Component.onCompleted: reset()
    Timer { id: cooldown; interval: 600 }
    Timer {
        running: deck.watching && !!deck.player && deck.player.positionSupported && deck.length > 0
        interval: deck.end >= 0 ? 160 : 600; repeat: true; onTriggered: deck.sample()
    }
    Timer {
        id: settle; interval: 100
        onTriggered: { if (deck.pending >= 0 && !bar.isDragging) deck.seek(deck.pending); deck.pending = -1; }
    }
    RowLayout {
        Layout.fillWidth: true; Layout.fillHeight: false; spacing: deck.ctx.s(14)
        Rectangle {
            visible: !deck.compact
            Layout.preferredHeight: deck.ctx.s(80); Layout.preferredWidth: height
            color: deck.ctx.theme.surface1; radius: deck.ctx.s(14)
            PluginText { anchors.centerIn: parent; text: "♫"; font.pixelSize: deck.ctx.s(38); color: deck.ctx.theme.mauve }
            Image {
                anchors.fill: parent
                // Never fetch a remote image or pass arbitrary protocols to Qt.
                source: deck.watching && /^file:\/\/\/[^/]/.test(deck.art) ? deck.art : ""
                sourceSize.width: 180; sourceSize.height: 180; asynchronous: true; cache: false
                fillMode: Image.PreserveAspectCrop
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: deck.ctx.s(3)
            PluginText {
                Layout.fillWidth: true; textFormat: Text.PlainText; font.bold: true
                text: deck.player ? (deck.player.trackTitle || deck.ctx.t("noTrack")) : deck.ctx.t(deck.ctx.media ? "noPlayer" : "allowMedia")
                font.pixelSize: deck.ctx.s(deck.compact ? 15 : 19); elide: Text.ElideRight
                horizontalAlignment: deck.compact ? Text.AlignHCenter : Text.AlignLeft
            }
            PluginText {
                Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                text: deck.player ? deck.player.trackArtist || deck.player.identity : deck.ctx.t("start")
                horizontalAlignment: deck.compact ? Text.AlignHCenter : Text.AlignLeft
                color: deck.ctx.theme.subtext1
            }
            PluginText {
                visible: !deck.compact && !!text; Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                text: deck.player?.trackAlbum || ""; color: deck.ctx.theme.subtext0; font.pixelSize: deck.ctx.s(12)
            }
        }
    }
    RowLayout {
        Layout.fillHeight: false
        visible: deck.length > 0 && !!deck.player?.positionSupported
        PluginText { text: deck.clock(bar.isDragging ? bar.effectiveValue : deck.position); font.pixelSize: deck.ctx.s(12) }
        PluginSlider {
            id: bar
            Layout.fillWidth: true; enabled: deck.seekable; from: 0; to: Math.max(1, deck.length)
            keyStep: 5; valueFormatter: v => deck.clock(v)
            property string dragTrack: ""
            onDragStarted: dragTrack = deck.trackKey
            onMoved: val => {
                if (isDragging && dragTrack !== deck.trackKey) return;
                deck.pending = val;
                if (!isDragging) settle.restart();
            }
            onDragFinished: if (deck.pending >= 0) settle.restart()
            Binding { target: bar; property: "value"; value: deck.position; when: !bar.isDragging && deck.pending < 0; restoreMode: Binding.RestoreNone }
        }
        PluginText { text: deck.clock(deck.length); font.pixelSize: deck.ctx.s(12) }
    }
    RowLayout {
        Layout.fillHeight: false; Layout.alignment: Qt.AlignHCenter
        DeckButton { visible: !deck.compact; text: "−10 s"; enabled: deck.seekable; onClicked: deck.seek(deck.position - 10) }
        DeckButton {
            icon: "󰒮"; Accessible.name: deck.ctx.t("prev")
            enabled: !!deck.player?.canGoPrevious; onClicked: deck.player.previous()
        }
        DeckButton {
            icon: deck.playing ? "󰏤" : "󰐊"; Accessible.name: deck.ctx.t(deck.playing ? "pause" : "play")
            enabled: !!deck.player?.canTogglePlaying
            accentColor: deck.ctx.theme.mauve; textColor: deck.ctx.theme.crust; onClicked: deck.player.togglePlaying()
        }
        DeckButton {
            icon: "󰒭"; Accessible.name: deck.ctx.t("next")
            enabled: !!deck.player?.canGoNext; onClicked: deck.player.next()
        }
        DeckButton { visible: !deck.compact; text: "+10 s"; enabled: deck.seekable; onClicked: deck.seek(deck.position + 10) }
    }
    RowLayout {
        Layout.fillHeight: false
        visible: !deck.compact && deck.seekable; Layout.alignment: Qt.AlignHCenter
        PluginText { text: deck.ctx.t("loop"); color: deck.ctx.theme.subtext1 }
        DeckButton { text: deck.start < 0 ? "A" : "A · " + deck.clock(deck.start); onClicked: { deck.start = deck.position; deck.end = -1; } }
        DeckButton {
            enabled: deck.start >= 0 && deck.position >= deck.start + 1
            text: deck.end < 0 ? "B" : "B · " + deck.clock(deck.end)
            onClicked: { deck.end = deck.position; deck.seek(deck.start); }
        }
        DeckButton { text: deck.ctx.t("reset"); enabled: deck.start >= 0; onClicked: deck.clearLoop() }
    }
}
