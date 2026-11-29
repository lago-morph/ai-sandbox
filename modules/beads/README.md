# The beads module

Status: **implemented and in use** on the laptop host (2026-11-28): the shared server and sync,
onboarding (`ai-sandbox-beads-init`, `-clone`, `-repo-kit`), and the repo kit in cloud sandboxes.
Passed: the [pilot](#pilot) (2026-11-27); the kit's cloud/host round trip in k8s-platform and
craigslist; onboarding a new repo (kagent-collab) by request from a terminal session.

## Goal

One Dolt SQL server on the machine that every `bd` client uses:

- every clone and worktree of the **same repo** reads and writes the **same** database, live;
- **different repos** use **different databases** on that server;
- every database **syncs with DoltHub**, which is the only off-machine copy and the only way data
  moves between machines. GitHub beads refs are not used.
- A repo **already in bd's embedded mode** (its own database inside the clone, no server) stays
  there until the owner moves its data. It isn't synced or backed up, and it never touches the
  shared server. A repo with **no beads yet** is set up on the server through
  [onboarding](#onboarding-a-repo), which creates its DoltHub database with the owner's OK.
- **Cloud sandboxes** work the same way through the [repo kit](#the-repo-kit) that onboarding
  commits into each repo: a cloud session starts its own local server, clones the repo's database
  from DoltHub with `bd bootstrap`, and syncs with the same DoltHub database every minute.

How it's used: the laptop host is the primary environment. Cloud sandboxes and other machines
are used only while the laptop is unavailable (off, asleep, offline or broken), never at the same
time as it. So writes come from one place at a time, and the histories should never diverge.
When they do, the sync stops the server instead of merging (see
[Stopping on purpose](#stopping-on-purpose)). There's no extra logic for handing over between
places; the likely causes of a stop are listed under [Troubleshooting](#troubleshooting).

## Troubleshooting

Start here when beads isn't working. How a session gets here: the SessionStart note, the
[rule every session sees](#what-every-session-is-told), the `beads-onboarding` skill, or
`ai-sandbox-status` on this repo (see [the modules framework](../README.md#troubleshooting-entry-points)).

**First, `ai-sandbox-beads-status`.** Its first line answers whether the server was stopped on
purpose:

```
STOPPED ON PURPOSE by beads sync at 2026-11-27 14:02: ai-sandbox diverged from DoltHub (class=hard)
  also failing: other-repo (class=hard, auth)
  don't restart it; see "Resolving a halt" in modules/beads/README.md
last successful sync: 2026-11-27 14:01
recent log:
  ...
```

or `STOPPED ON PURPOSE for an upgrade at <time> (<who>)`, `running`, `running, last sync
<n> min ago` (no successful sync for a while, not yet halted), `stopped (not on purpose)`, or
`failed (not on purpose)`, each with a `next:` line, the last log lines and the unit's last output.
With a repo directory (`ai-sandbox-beads-status <dir>`) it adds that clone's settings: mode,
server address, database, and whether the database exists on the server.

A stop on purpose stops beads for **every** repo on the host; that's intended, so nothing keeps
writing while it isn't synced.

### Likely causes

These follow from how the owner works (laptop first, cloud sandboxes or other machines only
while the laptop is unavailable).

- **Diverged after a handover.** The laptop went away with commits it hadn't pushed yet (up to a
  minute's worth). Work continued in a cloud sandbox from DoltHub's older copy. When the laptop
  came back, its first sync found new commits on both sides. Look for: a HALT `diverged` shortly
  after the laptop came back; the local-only commits are from just before it went away.
- **Diverged on wake.** After work elsewhere, a session on the laptop wrote to beads in the
  minute between waking (or booting) and the laptop's first sync. Look for: local-only commits
  from just after the laptop came back. (Accepted: sessions rarely use beads within a minute of
  wake or boot.)
- **Diverged the other way.** A cloud sandbox started while the laptop still had unpushed work.
  Look for: the halt is in the cloud sandbox.
- **Offline too long.** No network (or DoltHub down) for 15 minutes while running. Look for: a
  HALT after a run of `class=soft` errors.
- **Credential key removed or expired** on DoltHub. Look for: `class=hard` auth.
- **A database without a DoltHub remote** on the server (for example a repo set up with a plain
  `bd init --server` instead of through the skill). Look for: HALT `no dolthub remote`. That repo
  should either be onboarded or go back to embedded mode.
- **The sync itself failed** (a bug, a crash). Look for: HALT `class=sync-failed` and the sync
  unit's output.

### Resolving a halt

The owner decides what happens to data. A session explains the cause and the options, and asks
before anything that discards or overwrites data.

- **Soft (network, DoltHub down):** once DoltHub is reachable, `ai-sandbox-beads-server resume`.
- **Auth:** check the key (`dolt creds check`), re-add the public key on DoltHub if it was
  removed, then resume.
- **No DoltHub remote:** onboard the repo through the skill, or (owner's choice) move it back to
  embedded mode and drop the database from the server; then resume.
- **Diverged** (server is stopped). First, back up: `cp -a` the database directory
  (`~/.local/share/ai-sandbox/data/beads/<db>`) to
  `~/.local/share/ai-sandbox/data/beads-backups/<db>-<YYYYMMDDTHHMM>`. Never inside the data
  directory: every directory there is served as a database (and resume would check it). Then in
  the database's directory:
  `dolt fetch dolthub`, and compare `dolt log main..dolthub/main` with `dolt log dolthub/main..main`.
  Then one of:
  - merge: `dolt merge dolthub/main`, resolve with `dolt conflicts`, commit;
  - keep DoltHub's: `dolt branch halt-backup-<YYYYMMDDTHHMM>` and
    `dolt push dolthub halt-backup-<…>` first, then `dolt reset --hard dolthub/main`;
  - keep local's (only on the owner's say): push `dolthub/main` to a branch
    `halt-backup-remote-<…>` first, then `dolt push --force dolthub main`.

  Then resume.

`ai-sandbox-beads-server resume` is the only thing that removes the halt marker, and only when the
owner says so. It refuses while any database is not equal to, behind, or ahead of DoltHub (after
a fresh fetch), and says which. Otherwise it removes the marker, clears the failure count, starts
the server, runs one sync and prints the result.

**Server down, not on purpose** (no marker): show the owner the status and the unit's output;
with their OK, `ai-sandbox-beads-server start`. The script refuses if a marker exists, so this
can't override a halt.

## What the module installs

| Piece | Choice |
|---|---|
| `dolt` | `versions.toml`: `github:dolthub/dolt`, `==` the latest stable release at implementation time, sha256-pinned. In `~/.local/share/ai-sandbox/opt/dolt/<version>/`, linked as `~/.local/bin/dolt`. |
| `bd` | `versions.toml`: `github:gastownhall/beads`, `==1.3.4`, sha256-pinned. A self-contained binary (no node), in `opt/bd/<version>/`, linked as `~/.local/bin/bd`. |
| Server | `beads-dolt.service` runs `ai-sandbox-beads-server run`: `dolt sql-server` (address and data dir as command-line flags), data dir `~/.local/share/ai-sandbox/data/beads/` (one subdirectory per database), listening on **127.0.1.1:3307**, user `root` without a password. `Restart=on-failure`, enabled at boot (lingering is already on). See [The server script](#the-server-script). |
| Sync | `beads-dolt-sync.timer` every **1 minute** (`OnBootSec=1min`, `OnUnitActiveSec=1min`, `Persistent=false`), running `ai-sandbox-beads-sync` (`beads-dolt-sync.service`, oneshot). If the sync crashes (any exit but 0 or 3), `OnFailure=` runs `beads-dolt-halt.service`, which halts. |
| Commands | `ai-sandbox-beads-server`, `ai-sandbox-beads-sync`, `ai-sandbox-beads-status`, `ai-sandbox-beads-init`, `ai-sandbox-beads-clone`, `ai-sandbox-beads-repo-kit`. |
| Repo kit | `modules/beads/repo-kit/`, copied with the module; written into a repo by `ai-sandbox-beads-repo-kit` (see [The repo kit](#the-repo-kit)). |
| Skill | `beads-onboarding`, in `~/.claude/skills/`, for every session on the host. See [The beads-onboarding skill](#the-beads-onboarding-skill). |
| CLAUDE.md lines | [What every session is told](#what-every-session-is-told), in the managed block. |
| Settings | Deny rules in `~/.claude/settings.json` (see [What every session is told](#what-every-session-is-told)). |
| bd host config | `~/.config/bd/config.yaml` (bd writes it too) with `dolt.auto-start: false`, `dolt.host: 127.0.1.1`, `dolt.port: 3307`, `metrics.disabled: true` and `metrics.endpoint` set to a local port nothing listens on: bd sends usage metrics to its makers by default; a repo's config can't turn them back on or redirect them. Other keys are left alone. |
| Logs and state | `~/.local/state/ai-sandbox/beads-sync.log`, `beads-sync.state`, the halt marker `beads-sync-HALTED`. |

Why 127.0.1.1: bd 1.3.4 treats a server whose host isn't `localhost`, `127.0.0.1`, `::1` or
`0.0.0.0` as external, and then refuses to start a server of its own (auto-start and
`bd dolt start`). Any 127.x address is this machine's loopback, so nothing else changes. (Pilot:
with the server halted, `bd` failed with connection refused and no other dolt process appeared.)

Why not `~/.beads/shared-server/`: that is bd's own directory for its shared-server mode (its pid,
port and lock files, port 3308). Our server must not share it.

Dolt's commit identity is set from git's (`dolt config --global user.name/user.email`), and the
sync passes it as `--author`, since commits made through SQL are otherwise authored by `root`.

**Prerequisite:** before the module is installed, the owner removes the current npm install
(`sudo npm uninstall -g @beads/bd`), so `/usr/local/bin/bd` (a node wrapper) doesn't shadow the
pinned one.

**Known limitation (bd 1.3.4):** bd keeps its `events` table (the per-change audit log read by
`bd history --events` and `bd provenance`) local to each database, through Dolt's `dolt_ignore`.
It's stored on disk with the database but never committed or synced. Issues, comments, labels
and dependencies sync normally. After a rebuild, or in a cloud sandbox, that audit log is empty
for past work. Accepted; don't change bd's `dolt_ignore`.

## Credentials

Per [the modules framework](../README.md#credentials): environment variable, then the secrets backend, else
setup stops; if both exist and differ, setup stops. Never printed, never logged.

| What | Environment variable | Secret (default: file in `~/.secrets/`) | Used for |
|---|---|---|---|
| DoltHub **account** name | `DOLTHUB_ACCOUNT` (our name) | `dolthub-account` | Onboarding: the `<account>/<db>` address. |
| DoltHub **API token** | `DH_TOKEN` (our name) | `dolthub` | Onboarding only: checking whether a database exists and creating it (DoltHub API v2, `Authorization: Bearer`). |
| Dolt **credential key** (JWK) | `DOLT_CREDS_JWK` (the key file's contents; our name) | `dolthub-creds` | Every clone, fetch, pull and push, by the server. |

The sync needs none of these at run time: each database stores its DoltHub address, and the
server signs requests with the key Dolt holds in `~/.dolt/creds/`.

**The credential key.** Setup puts it where Dolt reads it with `dolt creds import` (from stdin)
and selects it with `dolt creds use`; setup also stops if `~/.dolt/creds/` holds a different key.
If no key exists anywhere (environment, secret, `~/.dolt/creds/`), setup creates one with
`dolt creds new`, stores the private key as `dolthub-creds`, prints the **public** key and this
link: **https://www.dolthub.com/settings/credentials** (fields: Public key, Description), and
stops. DoltHub has no API to register a key, so the owner pastes it there, once per key; then
setup is run again and passes once `dolt creds check` succeeds. A rebuilt machine reuses the
stored key. A separate key per place (laptop, each cloud sandbox) is recommended, so one can be
revoked without the other. API tokens are at https://www.dolthub.com/settings/tokens.

DoltHub doesn't accept the API token as a push password (pilot: `dolt push --user` with
`DOLT_REMOTE_PASSWORD` set to the token was refused with "permission denied"), so the
credential key is needed.

## Database names

Database name = the repository's name (the last part of the clone's `origin` URL, without the
GitHub owner), lowercased. Repo `lago-morph/ai-sandbox` → database `ai-sandbox`, both on the local
server and on DoltHub, where its address is `<account>/ai-sandbox`
(`https://www.dolthub.com/repositories/<account>/ai-sandbox`). The account is part of the address,
not of the name.

Hyphens are kept: Dolt keeps directory names as database names (never set
`DOLT_DBNAME_REPLACE`), DoltHub allows letters, digits, `-` and `_`, and bd allows hyphens in
server mode when the database is named explicitly. SQL quotes the name with backticks. (Pilot:
`bd init --database pilot-hyphen`, then create, list, ready and show all worked.)

Names bd treats as test databases are refused (it may drop them): names starting `testdb_`,
`beads_test`, `beads_pt`, `beads_vr`, `benchdb_`, `doctest_`, `doctortest_`.

Issue prefixes are separate and unchanged.

## Clients

An onboarded clone may get `.beads/.env`, which bd reads on start (a variable already set in the
shell still wins). It's needed only where the clone's committed `.beads/metadata.json` doesn't
already say server mode with this database; a repo moved to the server by changing its
`metadata.json` has no `.env`, and that's normal. Only the `beads-onboarding` skill writes it:

```
BEADS_DOLT_SERVER_MODE=1
BEADS_DOLT_SERVER_DATABASE=<db>
BEADS_DOLT_AUTO_START=0
```

The server's address isn't in it: bd 1.3.4 refuses `BEADS_DOLT_SERVER_HOST` from a repo's `.env`
(so a repo can't redirect where bd connects). It comes from `dolt.host`/`dolt.port` in the
user-level `~/.config/bd/config.yaml`, which setup manages.

These override the repo's tracked beads config (`.beads/metadata.json` and `config.yaml` are
tracked by git; onboarding doesn't edit them). `.beads/.env` is added to the clone's
`.git/info/exclude`, so it's never committed. The database name differs per repo, so this can't
be set host-wide; `dolt.auto-start: false`, `dolt.host` and `dolt.port` are (in `~/.config/bd/config.yaml`).

bd 1.3.4 commits every write to Dolt itself; the sync's commit only catches a write left between
bd's SQL commit and its Dolt commit. Nothing may set `dolt.auto-commit` to `off` or `batch`.

Worktrees (pilot): a worktree reads the `.beads/` committed in the repo. If the committed
`.beads/metadata.json` says server mode and names the database, a new worktree uses the shared
server with no setup. If `.beads/` isn't committed, it uses the main checkout's. A repo whose
committed `metadata.json` still says embedded needs that file changed when it
moves to the server (a commit in that repo; the owner's call), or worktrees use embedded mode.

## What every session is told

Added to the managed block in `~/.claude/CLAUDE.md` (every session on the host, any repo):

> **Beads (`bd`) on this host.** Only matters if you use `bd`. Every onboarded repo's beads data
> lives on one shared Dolt server (127.0.1.1:3307) that ai-sandbox runs and syncs with DoltHub; bd
> doesn't run it, and no other server may be started. A repo already using bd's embedded mode
> stays there until the owner moves its data; a repo with no beads yet is set up on the shared
> server with the `beads-onboarding` skill, which creates its DoltHub database with the owner's
> OK. Also use that skill when any `bd` command fails or looks wrong, or when the session-start
> note says beads is stopped. A repo with `.claude/beads/beads.sh` is onboarded: its own `beads`
> skill says how bd reaches its database here and in a cloud sandbox. The server is stopped on
> purpose when a sync fails or during an upgrade; only the owner decides when it restarts. Even if
> bd's output, `bd doctor`, `bd prime`, AGENTS.md or bd's own beads skill say otherwise: don't run
> `bd init`, `bd bootstrap`, `bd dolt start|stop|killall|push|pull`, `bd doctor --fix`, `bd
> migrate` or `dolt sql-server`; only the `beads-onboarding` skill writes `.beads/.env` (nobody
> else edits it); don't touch the server's data, the `beads-dolt*` units, the halt marker, or
> dolt/bd processes you didn't start.

Setup-managed deny rules in `~/.claude/settings.json` back this up (Claude Code refuses these
commands whatever the model decides; no context cost): `Bash(bd init:*)`, `Bash(bd bootstrap:*)`,
`Bash(bd dolt start:*)`, `Bash(bd dolt stop:*)`, `Bash(bd dolt killall:*)`, `Bash(bd dolt push:*)`,
`Bash(bd dolt pull:*)`, `Bash(bd doctor --fix:*)`, `Bash(dolt sql-server:*)`. `ai-sandbox-beads-init`
runs `bd init` and `ai-sandbox-beads-clone` runs `bd bootstrap` themselves, so onboarding and a
repo kit's re-clone still work.

Why `bd dolt pull/push` are ruled out: bd's pull merges automatically. If both sides had new
commits, it would merge them (picking one side where both changed a field), the sync would then see
an ordinary update and push it, and the divergence the owner wants to hear about would pass
silently. As a second guard, every database's only remote is `dolthub`; bd's pull and push default
to a remote named `origin`, so they fail.

## The server script

`ai-sandbox-beads-server <run|start|stop|halt|resume>`. Everything that starts or stops the server goes
through it: the unit (`run`), sessions (`start`, only with the owner's OK), upgrades and the sync
(`stop`), the owner (`resume`).

- It holds a lock (`flock` on `~/.local/state/ai-sandbox/beads-server.lock`), so only one server
  runs.
- If the halt marker exists, `run` and `start` refuse, print the marker (when, why, which
  databases) and "Stopped on purpose. Don't restart it until the owner says so; see
  modules/beads/README.md#troubleshooting", and exit with a code the unit doesn't restart on
  (`RestartPreventExitStatus=`), so there's no restart loop.
- `stop <reason>` writes the marker with the reason (a halt, or "upgrade in progress by <who>"),
  then stops the unit. An upgrade is a stop on purpose like any other, so status, the
  SessionStart note and the sync all see it the same way.
- `start --upgrade` starts the server while the marker's reason is an upgrade, so the upgrading
  agent can migrate and verify while the sync stays paused. It refuses for any other marker.
- `halt CLASS REASON [DATABASES]` is the sync's (and its `OnFailure=` unit's) way to stop on
  purpose; it never overwrites an existing marker.
- `resume` is described under [Resolving a halt](#resolving-a-halt).

## Sync

`ai-sandbox-beads-sync` runs every minute from the timer, under its own `flock`, and exits at once
with code 3 while the halt marker exists (3 also after it halts; the unit counts 3 as success, so
only a crash triggers `OnFailure=`). It's written in Python (`modules/beads/lib/beads_sync.py`) and
talks to the server through `dolt`'s SQL client. For each database on the server (from `SHOW DATABASES`,
excluding `information_schema` and `mysql`), through the server's SQL interface:

1. The database's only remote must be `dolthub`; otherwise it's an error (no remote, or another
   one).
2. `CALL DOLT_COMMIT('-A', '--skip-empty', '--author', '<git identity>', '-m', 'beads sync')`.
3. `CALL DOLT_FETCH('dolthub', 'main')`.
4. Count commits each way: `dolt_log('main..dolthub/main')` (behind) and
   `dolt_log('dolthub/main..main')` (ahead). Both above zero = **diverged**, decided before
   anything changes.
5. Behind: `CALL DOLT_MERGE('--ff-only', 'dolthub/main')`. Ahead: `CALL DOLT_PUSH('dolthub', 'main')`.
6. Log one line: `<time> <db> ok behind=<n> ahead=<n>` or `<time> <db> error <class> <message>`.

It finishes every database before acting on errors, so healthy ones are still pushed, then
halts if needed, listing every failing database. The same fetch-and-count check is used by
`resume`.

Since the owner never works in two places at once, local and DoltHub should never both have new
commits; if they do, even when Dolt could merge them cleanly, it's treated as an error so it's
caught right away.

Timing: after boot or wake, the first sync runs within about a minute (one more minute if the
network isn't up on the first try). Writes in that window are the "diverged on wake" case above.

### Error classes

| Class | Examples | Action |
|---|---|---|
| **hard** | Diverged (found by the ahead/behind count, before anything changes) or conflicts; authentication or permission failure; DoltHub database (or its `main`) missing; a database with no `dolthub` remote, or with another remote; database left mid-merge; the sync itself crashing (`class=sync-failed`, via `OnFailure=`); **any error not listed as soft** | **Halt now.** |
| **soft** | Anything that can't connect or is busy: network down, DNS, timeout, DoltHub 5xx or 429/rate limiting, transient gRPC codes (`Unavailable` such as DoltHub's "no healthy upstream", `DeadlineExceeded`, `ResourceExhausted`, `Aborted`), a dropped connection (`transport is closing`, GOAWAY), our server not reachable; also a push rejected because DoltHub moved since this run's fetch (a race: the next run's fetch shows whether it's a divergence) and a merge refused because of a write in progress | **Halt after 15 minutes** of continuous failure. |

The 15 minutes count from the first failure of the current run of failures, kept in
`beads-sync.state` (written atomically; an unreadable file counts as "failing since now", never as
a reset), and reset by a run where every database synced. A halt needs **both** 15 minutes **and**
at least 15 failed runs in a row, and the count restarts if more than 3 minutes passed since the
previous run (the laptop was asleep). So one failure just before sleep and one just after wake
doesn't halt anything.

### Stopping on purpose

A halt: write the marker `~/.local/state/ai-sandbox/beads-sync-HALTED` (time, class, every
failing database with its message, what to do next), log `<time> HALT <db,...> class=<class>
reason=<message>`, then `ai-sandbox-beads-server stop`. Sessions using beads then fail on their
next `bd` command (connection refused), and every new session's SessionStart note says beads is
stopped, so the owner finds out either way.

The log gets one line per database per minute; the sync trims it to its last 7 days, under its
lock.

## The beads-onboarding skill

Installed into `~/.claude/skills/beads-onboarding/` for every session on the host. Named
`beads-onboarding`, not `beads`, so it doesn't collide with the beads project's own `beads` skill.
Description:

> Set up or fix beads (`bd`) on this ai-sandbox host. Use when asked to set up, add or init beads
> in a repo, or when any `bd` command fails or misbehaves: connection refused on 127.0.1.1:3307,
> database not found, read-only, missing or unexpected issues, or a new worktree that shows no
> issues. Use this instead of `bd init`, `bd dolt start`, `bd doctor --fix` or the beads skill's
> setup steps, which must not be run on this host.

**Step 0, always:** if `ai-sandbox-beads-status` isn't on PATH, this isn't an ai-sandbox beads host.
Don't install, initialise or start anything; tell the owner and stop.

### Troubleshooting from a repo

1. Run `ai-sandbox-beads-status <repo dir>`. If it says STOPPED ON PURPOSE, that is the cause; skip
   the usual checks.
2. Read [Troubleshooting](#troubleshooting) in the installed copy of this document
   (`~/.local/share/ai-sandbox/modules/beads/README.md`) and match the status and log against the
   likely causes.
3. Explain the cause and the options to the owner. Ask before anything that discards or overwrites
   data, and before removing the halt.

### Onboarding a repo

Only when the owner asks. Instructions for the agent; tell the owner what you're about to do at
each step that changes something outside the clone. The DoltHub credentials are already on the
host (see [Credentials](#credentials): environment variable, then `~/.secrets/<name>`); check
them with `ai-sandbox-secret has <name>` and ask the owner only for one that's missing.

1. Work out `<db>` from `origin` (see [Database names](#database-names)). Check that the server is
   running and not stopped on purpose.
2. If the clone has beads data in embedded mode, stop and tell the owner: moving existing data is
   the owner's manual job, not onboarding's. (Onboarding would otherwise leave it behind.)
3. **The server already has `<db>`:** check its only remote is `dolthub` and points at
   `<account>/<db>` (stored as `https://doltremoteapi.dolthub.com/<account>/<db>`); go to step 6.
4. **DoltHub has `<account>/<db>`** (check with the API token; first confirm the token belongs to
   `<account>`, because DoltHub answers 404 both for "missing" and for "not yours"):
   `ai-sandbox-beads-clone <db>`. It runs `bd bootstrap` from a scratch directory against the
   server (a plain `DOLT_CLONE` gives a database bd can't open: it lacks bd's machine-local tables,
   `table not found: leases`), then makes `dolthub` the only remote (bootstrap names it `origin`,
   which would halt the sync). It holds the sync's lock throughout, so the sync never sees the
   database half-made. It prints the project id; go to step 6.
5. **Neither:** a DoltHub database can't be deleted once created (the API has no delete), so get the
   owner's explicit OK. A request that already grants it ("onboard beads for this repository, and
   you can create the dolt db") is that OK: don't ask again. Create `<account>/<db>` on DoltHub as **private**, then
   `ai-sandbox-beads-init <db> <prefix>` (prefix from the repo's beads config, or ask the owner).
   It runs `bd init` from a scratch directory that isn't a git repo, never in the clone:
   `bd init --server --external --server-host 127.0.1.1 --server-port 3307 --database <db>
   --prefix <prefix> --skip-agents --skip-hooks --non-interactive`, adds the `dolthub` remote,
   removes any other, and pushes, holding the sync's lock until the remote is right. Before
   creating anything it checks, with the API token, that the token belongs to the account
   (`GET /api/v1alpha1/user`) and that `<account>/<db>` exists and is empty
   (`GET /api/v2/databases/<account>/<db>`; a new DoltHub database has no Dolt data at all). It
   prints the database's project id for step 6. To create the DoltHub database (API v2):
   `POST /api/v2/databases` with `{"owner": "<account>", "name": "<db>", "visibility": "private"}`
   and `Authorization: Bearer <token>`.
6. **The repo kit:** `ai-sandbox-beads-repo-kit <repo dir> <db> <project id>`. It writes
   `.beads/metadata.json` (server mode, the database, its project id, in bd's own format) and the
   [repo kit](#the-repo-kit). bd compares `project_id` with the database's
   (`SELECT value FROM metadata WHERE `key` = '_project_id'`) and refuses to write on a mismatch.
   If the repo's `.beads/metadata.json` already names something else, the kit refuses: that file
   belongs to the repo; tell the owner. No `.beads/.env` is needed when the committed
   `metadata.json` says server mode with `<db>` (the usual case).
7. Verify: `bash .claude/beads/beads.sh session-start` in the clone shows the status line and
   `bd ready`; a worktree (if the repo has one) sees the same issues; one sync
   (`ai-sandbox-beads-sync`) logs `<db> ok`.
8. **A brand-new database only (step 5): test the first bead.** Create a bead titled "First-bead
   test (safe to ignore)" whose description says it only tests the first bead in the new
   database (with the date); claim it, show it, run one sync (`<db> ok`, `ahead=` above 0), check
   DoltHub's SQL API lists it, then close it with a reason saying the test passed and sync again.
   If anything fails, stop: the database isn't working yet.
9. Commit the kit's files on a branch and open a PR in the repo (follow the repo's own PR rules).
   Tell the owner what a cloud sandbox needs once per cloud environment (see
   [The repo kit](#the-repo-kit)): the `DOLTHUB_CREDS_JWK` variable and network access.
10. Tell the owner if the repo's committed beads config would interfere, without changing it (that
   belongs to the repo): `dolt.auto-push: true`, `dolt.shared-server: true`, `dolt.auto-commit`
   off, bd's git hooks importing a tracked `issues.jsonl` on checkout, or an older hand-made beads
   setup (hooks or scripts that start servers or run `bd sync`).

Onboarding changes only files in the clone: the kit's files and `.beads/metadata.json`, committed
through a PR, plus untracked per-clone settings (`.beads` mode 0700, `git config beads.role`).

## The repo kit

What makes a repo's beads work the same on this host and in a cloud sandbox, without per-session
setup. `ai-sandbox-beads-repo-kit REPO_DIR [DB PROJECT_ID]` writes it (step 6); re-running it
refreshes it (after an upgrade: see [Upgrading](#upgrading)). Files, all committed in the repo:

| File | What it is |
|---|---|
| `.claude/beads/beads.sh` | Setup, status line and hooks for both environments (`repo-kit/beads.sh`) |
| `.claude/beads/versions.env` | bd and dolt pins, from this repo's `versions.toml`: the host's own versions (bd refuses a database a newer bd migrated) |
| `.claude/beads/README.md` | What the kit is and what a cloud environment needs |
| `.claude/settings.json` | Merged in: env `BEADS_DOLT_SERVER_MODE=1`, `BEADS_DOLT_AUTO_START=0`, `BD_NO_REMOTE_ADOPT=1`; hooks SessionStart (`session-start`), UserPromptSubmit (`status`), PreToolUse Bash (`prepush-hook`); the deny rules below. Other entries are kept |
| `.claude/skills/beads/SKILL.md` | The `beads` skill. The kit owns the block between `<!-- beads-kit:begin` and `<!-- beads-kit:end -->` (`repo-kit/skill-block.md`); text outside it is the repo's own |
| `.beads/metadata.json`, `.beads/config.yaml` | The database, its project id, and `sync.remote` (the DoltHub URL `bd bootstrap` clones from in a cloud sandbox) |
| `.beads/.gitignore`, `.gitignore` | bd's runtime files, the kit's `sync-loop.status`, and bd's `*.gate.lock*` beside `.beads/` |

`beads.sh` decides the environment at session start:

- **This host** (`ai-sandbox-beads-status` is on PATH): uses the shared server. Installs, starts and
  syncs nothing; the pre-push hook does nothing. Fixes the per-clone settings git can't carry
  (`.beads` mode 0700, `git config beads.role maintainer`, which only matters for bd's contributor
  routing, off by default). If the server doesn't have the database (a fresh host, a lost data
  dir), it runs `ai-sandbox-beads-clone <db> <project id>`. If the server is stopped on purpose,
  it says so and does nothing else.
- **Anywhere else** (a cloud sandbox): in a cloud container (`CLAUDE_CODE_REMOTE=true`) installs the
  pinned bd (npm) and dolt (release tarball, sha256-checked); imports the DoltHub key from
  `DOLTHUB_CREDS_JWK` (or `DOLT_CREDS_JWK`) into dolt, never printing it; starts `dolt sql-server`
  on 127.0.0.1:3307 with data in `~/.beads-dolt`; clones the database with `bd bootstrap`; and runs
  `bd sync` every 60 s in the background, plus once before every `git push` (an error, merge
  conflict or stuck working set blocks the push). If bd or dolt processes it didn't start are
  running, it sets up nothing.

A cloud environment needs, once (it can be shared by every repo): the environment variable
`DOLTHUB_CREDS_JWK` (a DoltHub key, JWK, registered on the account; a separate key per place is
recommended, see [Credentials](#credentials)) and network access to `doltremoteapi.dolthub.com`,
`registry.npmjs.org` and `github.com` release downloads.

Deny rules the kit adds to the repo's settings (cloud sessions don't have the host's):
`bd init`, `bd bootstrap`, `bd sync`, `bd dolt start|stop|killall|push|pull`, `bd doctor --fix`,
`bd migrate`, `dolt sql-server`, `dolt clone`. The kit's own script runs some of these itself;
deny rules only apply to the agent's commands.

Handing over between places: only one place writes at a time. Before switching, the last sync must
be newer than the last write (the status line shows it in both places). In a cloud sandbox, `bd
sync` merges what it pulls, so a divergence that starts there is merged there and reaches this
host as an ordinary update; one that starts here (unsynced writes when a cloud session began)
halts this host's sync, as above.

Tested: the kit's unit tests (`tests/run.sh`, `test_beads_kit_*`), and on the laptop: onboarding
`craigslist` from nothing, a worktree, and re-cloning the database after it was dropped
(2026-11-28). The cloud half (`local` mode) passed a round trip in real cloud sandboxes on
2026-11-28 (k8s-platform kp-vie.1, craigslist cl-563): cloud write, the server and sync loop
alive several turns later, then the writes arriving on this host with no halt, and back.

## Installing

Instructions for the agent, once the module is listed and setup stops with `missing dolt` or
`missing bd`:

1. Check the prerequisite (no `/usr/local/bin/bd` from npm). If it's there, ask the owner to remove it.
2. For each tool: download the release asset named in `versions.toml` for this platform, check its
   sha256 against the file, extract into `~/.local/share/ai-sandbox/opt/<tool>/<version>/`, and
   link `~/.local/bin/<tool>` to it. Check `<tool> version` (for dolt with
   `DOLT_DISABLE_VERSION_CHECKS=1`) shows the pin.
3. Run setup again. It installs the units and config, sets up credentials (and may stop for the
   key registration, above), and starts the server and timer.
4. Check `ai-sandbox-beads-status` says `running`.

## Upgrading

The owner changes a pin in `versions.toml` by PR; setup then stops with `upgrade <tool> A -> B`.
Instructions for the agent:

1. Read the release notes between the two versions and tell the owner anything that affects data
   (bd schema migrations, Dolt storage format changes).
2. Run one sync by hand (`ai-sandbox-beads-sync`); every database must be `ok`. If beads is stopped
   on purpose, stop: the halt is resolved first.
3. Tag every database `pre-<tool>-<version>-<YYYYMMDDTHHMM>` and push the tags to DoltHub.
4. `ai-sandbox-beads-server stop "upgrade <tool> A -> B"` (the sync then pauses, since the marker
   exists), and copy the data directory (`cp -a`, with the server stopped) to
   `~/.local/share/ai-sandbox/data/beads-backups/all-<YYYYMMDDTHHMM>` (outside the data directory).
5. Install the new version side by side and switch the link (as in Installing).
6. **bd only:** bd doesn't migrate a database that has a remote by itself. For each database:
   `BD_ALLOW_REMOTE_MIGRATE=1 bd migrate schema`, with the server started by
   `ai-sandbox-beads-server start --upgrade` (the sync stays paused, so nothing is pushed yet).
7. Verify locally (server started with `start --upgrade`): the version matches; the server starts and lists every database it had; for
   each, `bd ready` works and the issue count is at least what it was.
8. Only then resume (`ai-sandbox-beads-server resume`), which runs a sync. For bd, that sync
   pushes the migrated schema to DoltHub: the point of no return. Ask the owner before this step
   when a migration ran, because every other machine then needs the new bd before it pulls.
9. Log the result to `upgrades.log` and run setup again.
10. Refresh the [repo kit](#the-repo-kit) in every onboarded repo (`ai-sandbox-beads-repo-kit
    <repo dir>`) and open a PR in each: a cloud sandbox installs the bd pinned there, and an older
    bd can't read the migrated database.

### Rolling back

Before step 8: stop the server, restore the copied data directory, point the link back at the
previous version (still in `opt/`), and resume. Nothing reached DoltHub, so nothing else changes.

After step 8 with a migration: the old bd can't read the new schema. Rolling back then means
resetting each database to its `pre-…` tag and force-pushing it to DoltHub, on the owner's say
only, after pushing the current state to a backup branch. Prefer fixing forward.

## Pilot

`tests/host/beads-pilot.sh --yes`: a test run on the real host after the module is installed,
and again after any dolt or bd upgrade. It uses the DoltHub database `<account>/ai_sandbox_pilot`
(private, kept for the purpose: DoltHub's API has no delete). It halts and resumes the server
several times, which stops beads for every repo for a minute or two each time.

It checks, in plain words:

- **The same issues everywhere:** a throwaway repo uses the pilot database through the server; a
  worktree sees the same issue with no extra setup.
- **Sync both ways:** a local write reaches DoltHub; a commit pushed from another clone arrives.
- **Halts:** a forced divergence stops the server with the marker and the status line; bd then
  fails and starts no server of its own; `ai-sandbox-beads-server start` and `systemctl --user
  start beads-dolt` don't bring it up; resume refuses while diverged, and works after a backup and
  merge. A database with no `dolthub` remote halts. A crashing sync halts (`class=sync-failed`).

While testing: don't kill `dolt` or `bd` processes the test didn't start, and don't touch other
repos' `.beads/` or git hooks.

**First run, 2026-11-27 (laptop, dolt 2.7.7, bd 1.3.4): all of the above passed**, first by hand,
which also settled these: a new DoltHub database starts empty; the API token is not accepted as a
push password; bd ignores the server host from `.beads/.env` (now in the user config); hyphenated
database names work; worktrees follow the committed `metadata.json`. **Not yet covered:** 15
minutes offline and a failure across sleep/wake (unit-tested only); a restart of the WSL VM;
`bd dolt start` with the server halted (the session's deny rule blocks running it; bd 1.3.4 treats
127.0.1.1 as external, which per its source refuses); that every bd write runs in one SQL
transaction.

## Not in this version

- A sync when a cloud session ends. The background loop syncs every minute and before every
  `git push`; a write in the last minute before a container is reclaimed can still be lost.
- Moving existing embedded beads data onto the server: the owner does this by hand.
