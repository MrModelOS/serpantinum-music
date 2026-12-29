# Music for Serpantinum

To pause your music without pausing a video in the browser, pick your music app in the **Player** menu. The controls in this window will stay with that app. Quick Actions still follows the active MPRIS player.

![Player with a sample track](preview.png)

## Install

```sh
serpantinum plugin install MrModelOS/serpantinum-music
serpantinum plugin window mrmodel.music player toggle
```

You can also search for `mrmodel.music` in the launcher. Playback needs Serpantinum 2.8 and an MPRIS player. For ratings, install Python 3 and `dbus-python` (`python-dbus` on Arch).

## Repeat a passage

Press **A** where you want the loop to start. At least a second later, press **B**. Playback jumps back to A and repeats until you press **Reset**, change tracks or leave the playback view. The loop uses the position reported by the player, so the timing is approximate. Players that can’t seek won’t show the loop controls.

## Where ratings go

By default, **Like** and **Dislike** save a rating on this computer. Click the same button again to clear it. **My ratings** searches by track, artist or album, even when the player is closed. Removing an entry there never changes an online account.

Ratings follow the title, artists and album. Duration is ignored because some browsers change it while buffering. When upgrading from 0.3.0, duplicate entries with the same metadata keep the most recent rating.

The plugin uses `media` for MPRIS and `exec` for two Python helpers. [rating.py](rating.py) checks the selected track over D-Bus. [library.py](library.py) stores the title, artists, album, rating and time for tracks you rate in `ratings.sqlite` in the plugin data folder. It doesn’t keep a listening history. The player displays local cover files only.

## Yandex Music

There are two switches in **Settings → Plugins → Music**. Both are off by default. Local ratings don’t sync when you turn one on.

**API:** For a Yandex track link, the plugin uses `secret-tool` to read an existing `alice-mpris` credential from your keyring. It needs `network` to check your account and ratings at `api.music.yandex.net` while the playback panel is open. Clicking a rating then changes your Yandex library. The plugin doesn’t sign you in or save the token. This is an unofficial integration.

**Desktop shortcuts:** If the `yandexmusic` app doesn’t provide a recognized track link, the plugin can send F or D to its window on Hyprland. Check your app’s key bindings first. The helper uses `hyprctl` and requires exactly one mapped window for the player process. The app handles the keypress and doesn’t report the resulting rating back.

## По-русски

Найди `mrmodel.music` в лаунчере. Если музыка играет одновременно с видео в браузере, выбери нужное приложение в списке **Плеер**. Кнопки **A** и **B** задают начало и конец повтора. В **Моих оценках** можно найти трек по названию, исполнителю или альбому. По умолчанию оценки остаются на компьютере. Оба способа управления Яндекс Музыкой включаются отдельно в настройках плагина.

Based on the media controls in MrModelOS’s local build of [Serpantinum](https://github.com/ilyamiro/serpantinum). [AGPL-3.0-or-later](LICENSE).
