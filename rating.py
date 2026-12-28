"""One request from the music popup. Read the selected player before acting."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import urlencode, urlsplit
from urllib.request import Request, build_opener, HTTPRedirectHandler

import dbus
from library import local

MPRIS = "org.mpris.MediaPlayer2."
KINDS = {"like": "likes", "dislike": "dislikes"}


def yandex_id(url):
    parts = urlsplit(url)
    if parts.scheme != "https" or parts.hostname not in (
        "music.yandex.ru", "music.yandex.com", "music.yandex.kz", "music.yandex.by"
    ):
        return None
    match = re.fullmatch(r"/(?:album/[0-9]+/)?track/([0-9]+)/?", parts.path)
    return match[1] if match else None


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def yandex(track_id, action, check_track=None):
    client = build_opener(NoRedirect())
    token = subprocess.check_output(["secret-tool", "lookup", "service", "alice-mpris"],
                                    timeout=8, stderr=subprocess.DEVNULL).decode().strip()
    if not token:
        raise ValueError('Missing credentials')

    def api(path, data=None):
        req = Request("https://api.music.yandex.net/" + path, data=data,
                      headers={"Authorization": "OAuth " + token})
        with client.open(req, timeout=6) as response:
            return json.load(response)["result"]

    uid = int(api("account/status")["account"]["uid"])
    for kind, collection in KINDS.items():
        tracks = api(f"users/{uid}/{collection}/tracks")["library"]["tracks"]
        if any(str(t["id"]) == track_id for t in tracks):
            current = kind
            break
    else:
        current = ""
    if not action:
        return current
    if check_track:
        check_track()
    operation = "remove" if current == action else "add-multiple"
    result = api(f"users/{uid}/{KINDS[action]}/tracks/{operation}",
                 urlencode({"track-ids": track_id}).encode())
    if not isinstance(result, dict) or "revision" not in result:
        raise ValueError("Unconfirmed rating")
    return "" if current == action else action


def desktop(pid, action):
    # Only send native shortcuts to the selected Yandex Music process.
    windows = json.loads(subprocess.check_output(["hyprctl", "-j", "clients"], timeout=3))
    addresses = [w["address"] for w in windows if w["pid"] == pid and w["mapped"]]
    if len(addresses) != 1 or not re.fullmatch("0x[0-9a-fA-F]+", addresses[0]):
        raise ValueError("No unique music window")
    key = "f" if action == "like" else "d"
    target = "address:" + addresses[0]
    for args in [["sendshortcut", f", {key}, {target}"],
                 [f'hl.dsp.send_shortcut({{ mods = "", key = "{key}", window = "{target}" }})']]:
        result = subprocess.run(["hyprctl", "dispatch", *args], capture_output=True, timeout=3)
        if result.returncode == 0 and result.stdout.strip() == b"ok":
            return
        if result.returncode == 0 and not result.stdout.strip():
            return
    raise ValueError("Shortcut unavailable")


def rate(bus_name, title, url, artist, action, online, directory, desktop_keys, track_path=''):
    if not title or not bus_name.startswith(MPRIS) or (action and action not in KINDS):
        raise ValueError("Invalid request")
    bus = dbus.SessionBus()
    owner = bus.get_name_owner(bus_name)
    obj = bus.get_object(owner, "/org/mpris/MediaPlayer2", introspect=False)
    def check_track():
        if owner != bus.get_name_owner(bus_name):
            raise ValueError('Player changed')
        data = dbus.Interface(obj, dbus.PROPERTIES_IFACE).Get(MPRIS + 'Player', 'Metadata')
        if title != data.get('xesam:title') or url != data.get('xesam:url', ''):
            raise ValueError('Track changed')
        if track_path and track_path != str(data.get('mpris:trackid', '')):
            raise ValueError('Track changed')
        artists = list(data.get('xesam:artist', []))
        if artist and len(artists) == 1 and artist != artists[0]:
            raise ValueError('Artist changed')
        return data

    metadata = check_track()
    artists = list(metadata.get('xesam:artist', []))
    track_id = yandex_id(url)
    if track_id and online is True:
        return "yandex", yandex(track_id, action, check_track)
    if not track_id and desktop_keys is True:
        daemon = bus.get_object("org.freedesktop.DBus", "/org/freedesktop/DBus", introspect=False)
        pid = int(dbus.Interface(daemon, "org.freedesktop.DBus").GetConnectionUnixProcessID(owner))
        if Path(f"/proc/{pid}/exe").resolve().name == "yandexmusic":
            if action:
                check_track()
                desktop(pid, action)
            return "desktop", ""
    key = hashlib.sha256(json.dumps([title, artists, metadata.get("xesam:album"),
                                    metadata.get("mpris:length")]).encode()).hexdigest()
    return "local", local(directory, key, action, title, ', '.join(artists) or artist,
                          metadata.get('xesam:album') or '')


if __name__ == "__main__":
    try:
        mode, value = rate(*json.loads(sys.stdin.readline()))
        print(json.dumps(dict(mode=mode, value=value)))
    except Exception:
        print('{"mode":"error","value":""}')
