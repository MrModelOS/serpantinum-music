import QtQuick
import qs.sdk

LauncherProvider {
    function query(text) {
        const q = text.trim().toLowerCase();
        if (!q || !"mrmodel.music player rating like музыка плеер оценка оценки треков лайки дизлайки яндекс музыка".includes(q)) return [];
        return [{id: "player", title: plugin.name, subtitle: plugin.t("ratings", "Track ratings")}];
    }
    function activate(item) {
        plugin.windows.open("player");
        return true;
    }
}
