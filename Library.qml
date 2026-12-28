import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.sdk

ColumnLayout {
    id: view
    required property var ctx
    required property bool watching
    readonly property bool allowed: !!ctx && ctx.permissions.has("exec")
    property var result: ({items:[], page:0, pages:1, total:0})
    property string filter: ""
    property string confirming: ""
    property int page: 0
    property bool stale: false
    property bool failed: false
    spacing: ctx.s(9)

    function update() {
        confirming = "";
        stale = true;
        delay.restart();
    }
    function request(remove) {
        if (!allowed || !watching || job.running) return;
        stale = false;
        failed = false;
        job.payload = JSON.stringify({query:search.text, kind:filter, page:page, remove:remove});
        job.running = true;
    }
    onWatchingChanged: update()
    onAllowedChanged: update()
    Component.onCompleted: update()
    Timer { id: delay; interval: 180; onTriggered: view.request(null) }
    Process {
        id: job
        property string payload
        command: ["python3", "-B", view.ctx.path + "/library.py", view.ctx.dataDir]
        stdinEnabled: true
        onStarted: write(payload + "\n")
        stdout: StdioCollector { id: output }
        onExited: code => {
            view.confirming = "";
            if (view.stale) { delay.restart(); return; }
            try {
                const data = JSON.parse(output.text);
                if (code || data.error) throw Error();
                view.result = data;
                view.page = data.page;
                list.positionViewAtBeginning();
            } catch (_) { view.failed = true; }
        }
    }
    RowLayout {
        PluginInput {
            id: search; Layout.fillWidth: true; placeholderText: view.ctx.t("search")
            onTextChanged: { view.page = 0; view.update(); }
        }
        PluginButton { text: view.ctx.t("refresh"); enabled: !job.running; onClicked: view.update() }
    }
    RowLayout {
        Repeater {
            model: ["", "like", "dislike"]
            delegate: PluginButton {
                required property string modelData
                text: view.ctx.t(modelData || "all")
                accentColor: view.filter === modelData ? view.ctx.theme.mauve : view.ctx.theme.surface1
                textColor: view.filter === modelData ? view.ctx.theme.crust : view.ctx.theme.text
                onClicked: { view.filter = modelData; view.page = 0; view.update(); }
            }
        }
        Item { Layout.fillWidth: true }
        PluginText { text: String(view.result.total); color: view.ctx.theme.subtext1 }
    }
    ListView {
        id: list; Layout.fillWidth: true; Layout.fillHeight: true
        clip: true; spacing: view.ctx.s(5); boundsBehavior: Flickable.StopAtBounds
        model: view.allowed && !view.failed ? view.result.items : []
        delegate: PluginCard {
            required property var modelData
            width: list.width; height: view.ctx.s(65)
            RowLayout {
                anchors.fill: parent; anchors.margins: view.ctx.s(9)
                PluginText {
                    text: modelData.rating === "like" ? "♥" : "−"; font.pixelSize: view.ctx.s(18)
                    color: modelData.rating === "like" ? view.ctx.theme.green : view.ctx.theme.red
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 0
                    PluginText { text: modelData.title; Layout.fillWidth: true; font.bold: true; textFormat: Text.PlainText; elide: Text.ElideRight }
                    PluginText {
                        text: [modelData.artist, modelData.album].filter(Boolean).join(" · "); color: view.ctx.theme.subtext0
                        Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: view.ctx.s(12)
                    }
                }
                PluginButton {
                    visible: view.confirming === modelData.id; text: view.ctx.t("cancel"); onClicked: view.confirming = ""
                }
                PluginButton {
                    enabled: !job.running && !view.stale
                    text: view.ctx.t(view.confirming === modelData.id ? "confirm" : "remove")
                    onClicked: {
                        if (view.confirming === modelData.id) view.request({id:modelData.id, rating:modelData.rating, changed:modelData.changed});
                        else view.confirming = modelData.id;
                    }
                }
            }
        }
        PluginText {
            anchors.centerIn: parent; width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
            visible: !list.count; text: view.ctx.t(!view.allowed ? "exec" : view.failed ? "libraryError" : job.running || view.stale ? "checking" : search.text || view.filter ? "noResults" : "empty")
        }
    }
    RowLayout {
        PluginText { Layout.fillWidth: true; text: view.ctx.t("localOnly"); font.pixelSize: view.ctx.s(12); color: view.ctx.theme.subtext0; wrapMode: Text.WordWrap }
        PluginButton { visible: view.result.pages > 1; text: "‹"; enabled: view.page > 0; onClicked: { view.page--; view.update(); } }
        PluginText { visible: view.result.pages > 1; text: (view.page + 1) + " / " + view.result.pages }
        PluginButton { visible: view.result.pages > 1; text: "›"; enabled: view.page + 1 < view.result.pages; onClicked: { view.page++; view.update(); } }
    }
}
