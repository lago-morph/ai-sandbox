<!-- beads-kit:begin (managed by ai-sandbox-beads-repo-kit; edits here are overwritten, write repo rules below the end marker) -->
## How beads runs here (the same in every repository with this kit)

The task graph is a Dolt database on DoltHub, `@DB@` (`sync.remote` in `.beads/config.yaml`,
`dolt_database` in `.beads/metadata.json`). Every session reaches it in one of two ways, and
`.claude/beads/beads.sh` picks the way at session start. **Never configure bd by hand.**

| | ai-sandbox host | Cloud sandbox (or any other machine) |
|---|---|---|
| How to tell | `ai-sandbox-beads-status` is on PATH | it isn't |
| Server | ai-sandbox's shared server, 127.0.1.1:3307, every repo's database | one this session starts, 127.0.0.1:3307, this repo's only |
| Sync with DoltHub | the host, every minute (`ai-sandbox-beads-status`) | a background `bd sync` every minute, and one before every `git push` |
| Status line | `host-sync ok Ns ago` | `last-sync=<code> Ns ago` |
| When it's broken | the `beads-onboarding` skill (troubleshooting) | `bash .claude/beads/beads.sh setup`, which says why |

The hooks already do everything: SessionStart runs `.claude/beads/beads.sh session-start`, every
prompt shows the status line, and on a cloud sandbox every `git push` runs one `bd sync` first
(an error, merge conflict or stuck working set blocks the push).

**Never run:** `bd init`, `bd bootstrap`, `bd dolt start|stop|killall|push|pull`, `bd sync`,
`bd doctor --fix`, `bd migrate`, `bd compact`, `bd flatten`, `dolt sql-server`, `dolt clone`. Don't
write `.beads/.env` or change `.beads/metadata.json` / `.beads/config.yaml` (bd's own advice,
`bd doctor` and `bd prime` included). Don't kill bd or dolt processes you didn't start. If beads
is unavailable, there is no task graph this session: say so and carry on without it; never
work around it by hand.

**One place at a time.** The owner works either on the ai-sandbox host or in a cloud sandbox,
never both at once. Both sync with the same DoltHub database: if both wrote, the host stops its
server on purpose (it never merges by itself) and the owner sorts it out. Before the owner
switches, the last sync must be newer than the last write (the status line shows it).

**When `beads: UNAVAILABLE` or STOPPED ON PURPOSE:**
- ai-sandbox host: use the `beads-onboarding` skill. Only the owner restarts a stopped server.
- cloud sandbox: run `bash .claude/beads/beads.sh setup`. `no DoltHub key` means the cloud
  environment lacks the `DOLTHUB_CREDS_JWK` variable (or its network policy blocks
  doltremoteapi.dolthub.com): tell the owner. `FOREIGN bd/dolt PROCESSES`: report them; never
  kill them or start a second server.

**Who you are to bd.** The actor is git's `user.name` unless `--actor` is given: `Claude` in a
cloud sandbox, often the owner's name on the host. A bead assigned to someone else needs
`--actor <assignee>` to update or close; leave owner-only beads unassigned.

### Using it

```bash
bd ready                         # unblocked work
bd show <id>                     # details (--json shows text bd hides, like <placeholders>)
bd update <id> --claim           # take it before starting
bd create "title" -t task|bug|feature -p 0-4 [--parent <epic>] -d "description"
bd comments add <id> "note"
bd close <id> --reason "evidence: PR, run, output"
bd dep add <issue> <blocker>     # <issue> depends on <blocker>
```
<!-- beads-kit:end -->
