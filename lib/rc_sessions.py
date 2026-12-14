"""Remote Control sessions on this host, for rc-resume.

Usage: python3 rc_sessions.py GIT_BASEDIR MAX_AGE_DAYS [REPO]

Prints one tab-separated line per session worktree (GIT_BASEDIR/<repo>/.claude/worktrees/
bridge-cse_<x>), newest first: key (cse_<x>), repo, last activity (ISO, UTC), state, title.
Title and last activity come from the session's transcript in ~/.claude/projects. States:
  live     a process is serving it (an rc@ server's child or an rc-resume unit)
  done     its title starts with "done" (how the owner marks finished sessions)
  old      last active more than MAX_AGE_DAYS ago
  cut-off  none of the above: its server went away while it was open. rc-resume --cut-off
           reattaches these.
A worktree with no transcript (never used) is left out. Finished sessions mostly don't appear at
all: their worktrees are removed when they end.
"""
import datetime
import glob
import json
import os
import re
import subprocess
import sys


def served_keys():
    """cse_<x> keys that some running process serves (`--session-id cse_<x>|session_<x>`)."""
    keys = set()
    for p in glob.glob('/proc/[0-9]*/cmdline'):
        try:
            argv = open(p, 'rb').read().decode(errors='replace').split('\0')
        except OSError:
            continue
        for a, b in zip(argv, argv[1:]):
            if a == '--session-id':
                m = re.fullmatch(r'(?:cse_|session_)([A-Za-z0-9]+)', b)
                if m:
                    keys.add('cse_' + m.group(1))
    return keys


def unit_active(key):
    r = subprocess.run(['systemctl', '--user', 'is-active', '-q', 'rc-resume@%s.service' % key],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return r.returncode == 0


def transcript_info(worktree):
    proj = os.path.expanduser('~/.claude/projects/' + re.sub(r'[^A-Za-z0-9]', '-', worktree))
    title, ai_title, last = '', '', ''
    for f in glob.glob(os.path.join(proj, '*.jsonl')):
        with open(f, errors='replace') as fh:
            for line in fh:
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                if not isinstance(d, dict):
                    continue
                if d.get('type') == 'custom-title' and d.get('customTitle'):
                    title = d['customTitle']
                elif d.get('type') == 'ai-title' and d.get('aiTitle'):
                    ai_title = d['aiTitle']
                ts = d.get('timestamp')
                if isinstance(ts, str) and ts > last:
                    last = ts
    return (title or ai_title).replace('\t', ' ').replace('\n', ' '), last


def main():
    base, max_age = sys.argv[1], float(sys.argv[2])
    only = sys.argv[3] if len(sys.argv) > 3 else None
    now = datetime.datetime.now(datetime.timezone.utc)
    served = served_keys()
    rows = []
    for wt in glob.glob(os.path.join(base, only or '*', '.claude', 'worktrees', 'bridge-cse_*')):
        key = os.path.basename(wt)[len('bridge-'):]
        repo = os.path.relpath(wt, base).split(os.sep)[0]
        title, last = transcript_info(wt)
        if not last:
            continue
        try:
            when = datetime.datetime.fromisoformat(last.replace('Z', '+00:00'))
        except ValueError:
            continue
        if key in served or unit_active(key):
            state = 'live'
        elif re.match(r'done\b', title, re.I):
            state = 'done'
        elif (now - when).total_seconds() > max_age * 86400:
            state = 'old'
        else:
            state = 'cut-off'
        rows.append((last, key, repo, state, title))
    for last, key, repo, state, title in sorted(rows, reverse=True):
        print('\t'.join((key, repo, last, state, title)))


if __name__ == '__main__':
    main()
