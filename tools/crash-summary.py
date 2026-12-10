#!/usr/bin/env python3
"""Summarize iOS crash reports on the phone.

    python tools/crash-summary.py            # list reports
    python tools/crash-summary.py NAME ...   # summarize reports whose file name starts with NAME
"""
import base64, json, os, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'app'))
import vphoned

DIR = '/var/mobile/Library/Logs/CrashReporter'


def read(path):
    r = vphoned.rpc('files.read', {'path': path})
    d = r.get('data', r.get('content', ''))
    return base64.b64decode(d).decode('utf-8', 'replace') if r.get('encoding', 'base64') == 'base64' else d


def summarize(name):
    text = read(DIR + '/' + name)
    head, _, body = text.partition('\n')
    try:
        j = json.loads(body)
    except ValueError:
        print(name, '(not a JSON report)'); return
    ex, term = j.get('exception', {}), j.get('termination', {})
    print('==', name)
    print('exception:', ex.get('type'), ex.get('signal'), ex.get('subtype', ''), ex.get('codes', ''))
    if term:
        print('termination:', term.get('namespace'), term.get('indicator', ''), '; '.join(term.get('reasons', []))[:300])
    for k in ('asi', 'lastExceptionBacktrace'):
        if k == 'asi' and j.get(k):
            print('info:', json.dumps(j[k])[:500])
    images = j.get('usedImages', [])
    for t in j.get('threads', []):
        if t.get('triggered'):
            print('crashed thread:', t.get('name') or t.get('queue') or '')
            for f in t.get('frames', [])[:14]:
                i = f.get('imageIndex', -1)
                img = images[i].get('name', '?') if isinstance(i, int) and 0 <= i < len(images) else '?'
                print('  %-28s %s' % (img, f.get('symbol', hex(f.get('imageOffset', 0)))))


def main(a):
    names = sorted(e['name'] for e in vphoned.rpc('files.list', {'path': DIR})['entries'] if e['type'] == 'file')
    if not a:
        print('\n'.join(names)); return 0
    for n in names:
        if any(n.startswith(p) for p in a):
            summarize(n)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
