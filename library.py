"""Local ratings. A passive lookup never creates a database or records a play."""
from contextlib import closing
import json
from pathlib import Path
import re
import sqlite3
import sys
import time

PAGE = 40


def connect(directory):
    directory = Path(directory)
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    con = sqlite3.connect(directory / 'ratings.sqlite', timeout=2)
    con.row_factory = sqlite3.Row
    con.execute('CREATE TABLE IF NOT EXISTS ratings (id TEXT PRIMARY KEY, rating TEXT)')
    con.execute('CREATE TABLE IF NOT EXISTS tracks (id TEXT PRIMARY KEY, title TEXT NOT NULL, '
                'artist TEXT NOT NULL, album TEXT NOT NULL, changed INTEGER NOT NULL)')
    return con


def local(directory, key, action, title='', artist='', album=''):
    if not action and not (Path(directory) / 'ratings.sqlite').is_file():
        return ''
    with closing(connect(directory)) as con, con:
        if action:
            con.execute('BEGIN IMMEDIATE')
        row = con.execute('SELECT rating FROM ratings WHERE id=?', (key,)).fetchone()
        current = row[0] if row else ''
        if action:
            current = '' if action == current else action
            if current:
                con.execute('INSERT OR REPLACE INTO ratings VALUES (?,?)', (key, current))
                con.execute('INSERT OR REPLACE INTO tracks VALUES (?,?,?,?,?)',
                            (key, title, artist, album, time.time_ns() // 1_000_000))
            else:
                forget(con, key)
        return current


def forget(con, key):
    con.execute('DELETE FROM ratings WHERE id=?', (key,))
    con.execute('DELETE FROM tracks WHERE id=?', (key,))


def library(directory, request):
    kind = request.get('kind', '')
    if kind not in ('', 'like', 'dislike'):
        raise ValueError('Invalid filter')
    if not (Path(directory) / 'ratings.sqlite').is_file():
        return {'items': [], 'total': 0, 'page': 0, 'pages': 1}
    with closing(connect(directory)) as con, con:
        remove = request.get('remove')
        if remove:
            if not re.fullmatch('[a-f0-9]{64}', remove['id']):
                raise ValueError('Invalid id')
            con.execute('BEGIN IMMEDIATE')
            old = con.execute('SELECT rating, changed FROM ratings JOIN tracks USING(id) WHERE id=?',
                              (remove['id'],)).fetchone()
            if not old or tuple(old) != (remove['rating'], remove['changed']):
                raise ValueError('Rating changed')
            forget(con, remove['id'])
        terms = request.get('query', '').casefold().split()
        con.create_function('matches', 3, lambda *values: all(t in ' '.join(values).casefold() for t in terms))
        where = ' FROM tracks JOIN ratings USING(id) WHERE (? = \'\' OR rating=?) AND matches(title,artist,album)'
        args = (kind, kind)
        total = con.execute('SELECT COUNT(*)' + where, args).fetchone()[0]
        pages = max(1, (total + PAGE - 1) // PAGE)
        page = min(pages - 1, max(0, int(request.get('page', 0))))
        rows = con.execute('SELECT id,title,artist,album,rating,changed' + where +
                           ' ORDER BY changed DESC, id LIMIT ? OFFSET ?', (*args, PAGE, page * PAGE))
        return {'items': [dict(row) for row in rows], 'total': total, 'pages': pages, 'page': page}


if __name__ == '__main__':
    try:
        print(json.dumps(library(sys.argv[1], json.loads(sys.stdin.readline())), ensure_ascii=False))
    except Exception:
        print('{"error":true}')
        sys.exit(1)
