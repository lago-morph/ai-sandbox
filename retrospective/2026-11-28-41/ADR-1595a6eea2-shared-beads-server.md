# ADR: One shared beads server per host, fast-forward-only sync, halt on anything unexpected

- **ID**: ADR-1595a6eea2
- **Status**: Draft (not yet adopted)
- **Date**: 2026-11-28
- **Source retrospective**: ../2026-11-28-41.md
- **PRs covered**: #28, #31, #37, #38, #41

## Context

The owner works in one place at a time (laptop first, cloud sandboxes only when it's unavailable)
and feared silent sync loss: "there'll be an error and the syncing will stop and I won't know about
it … my sessions using beads will tell me." GitHub beads refs were rejected for local servers
syncing with DoltHub. The review board found that bd itself can defeat a naive design: its
`--shared-server` mode uses `~/.beads/shared-server/` and auto-starts; `bd dolt start` ignores
auto-start settings; `bd dolt pull` auto-merges; `DOLT_CLONE` names its remote `origin`. The pilot
found bd 1.3.4 ignores the server host from a repo's `.beads/.env`.

## Decision

Each host runs one Dolt sql-server on 127.0.1.1:3307 for every onboarded repo, synced every minute
with DoltHub fast-forward only, and stops the server on purpose on divergence, a missing or extra
remote, auth failures, a crash, or 15 minutes of connection failures.

- Data in `~/.local/share/ai-sandbox/data/beads/`; backups only in `data/beads-backups/`.
- 127.0.1.1 so bd 1.3.4 treats the server as external and won't start its own.
- All starts and stops through `ai-sandbox-beads-server`; a halt marker makes it (and the unit)
  refuse to start; only `resume`, on the owner's say, clears it.
- Each sync run lists every database; per database: `dolthub` must be the only remote; commit;
  fetch; count ahead/behind; both > 0 halts; else fast-forward or push.
- Soft (connection) failures halt after 15 minutes and 15 failed runs, with the count reset after a
  >3-minute gap (sleep); anything else halts at once; a crashing sync halts via `OnFailure=`.
- Clients: committed `metadata.json` (server mode, database, project id) and bd's user config
  (`dolt.host`, `dolt.port`, `dolt.auto-start: false`); `.beads/.env` is optional, written only by
  the `beads-onboarding` skill. Deny rules for the bd commands that bypass the halt.

## Alternatives considered

- **GitHub beads refs** (bd's default sync): rejected by the owner.
- **Merging on divergence**: rejected; ff-only so the owner hears about every divergence.
- **Warn instead of halting on a database with no remote**: rejected by the owner: nothing may be
  served that a repo thinks is synced.
- **A server per repo / bd's shared-server mode**: bd-managed, auto-starting, and in bd's own dir.
- **Pull-before-serve at boot**: skipped; the ~1-minute window after boot or wake is accepted.

## Consequences

- A halt stops beads for every repo on the host; that's intended and loud (SessionStart note,
  connection refused).
- Divergence needs a human: backup, then merge / keep one side, then resume.
- bd upgrades with schema migrations must be done in one designated pass
  (`BD_ALLOW_REMOTE_MIGRATE=1 bd migrate schema`) before the first push.
- bd 1.3.4 keeps its `events` audit table local; that history doesn't sync.
- Pilot (`tests/host/beads-pilot.sh`) passed 19/19 on the laptop; long outages, sleep/wake and a VM
  restart are untested for real.

## References

- [`../2026-11-28-41.md`](../2026-11-28-41.md) — the source retrospective.
- `modules/beads/README.md`, `modules/beads/lib/beads_sync.py`, `modules/beads/bin/ai-sandbox-beads-server`.
- PRs #28, #31, #37, #38, #41.
