---
name: beads-onboarding
description: Set up or fix beads (`bd`) on this ai-sandbox host. Use when asked to set up, add or init beads in a repo, or when any `bd` command fails or misbehaves - connection refused on 127.0.1.1:3307, database not found, read-only, missing or unexpected issues, or a new worktree that shows no issues. Use this instead of `bd init`, `bd dolt start`, `bd doctor --fix` or the beads skill's setup steps, which must not be run on this host.
---

# Beads on this ai-sandbox host

Every onboarded repo's beads data is on one shared Dolt server (127.0.1.1:3307) that ai-sandbox
runs and syncs with DoltHub every minute. The full reference is the module's README:
`~/.local/share/ai-sandbox/modules/beads/README.md` (sections named below). Read the section
before acting on it.

## Step 0, always

If `ai-sandbox-beads-status` isn't on PATH, this isn't an ai-sandbox beads host. Don't install,
initialise or start anything; tell the owner and stop.

## Troubleshooting

1. Run `ai-sandbox-beads-status <repo dir>`. If the first line says STOPPED ON PURPOSE, that is
   the cause; skip the usual checks. Never start the server or remove the halt marker yourself.
2. Read "Troubleshooting" in the README and match the status and log against "Likely causes".
3. Explain the cause and the options to the owner ("Resolving a halt"). Ask before anything
   that discards or overwrites data, and before `ai-sandbox-beads-server resume` or `start`.

## Setting beads up in a repo

When the owner asks ("onboard beads for this repository"). Follow "Onboarding a repo" in the
README step by step; tell the owner what you're about to do at each step that changes something
outside the clone.

**Credentials: look before asking.** The DoltHub credentials are already on this host. Each is
read from its environment variable first, then from the secrets backend, whose default is a file
in `~/.secrets/`:

| What | Environment variable | Secret (`~/.secrets/<name>`) |
|---|---|---|
| DoltHub account name | `DOLTHUB_ACCOUNT` | `dolthub-account` |
| DoltHub API token (onboarding only) | `DH_TOKEN` | `dolthub` |
| Dolt credential key (JWK) | `DOLT_CREDS_JWK` | `dolthub-creds` |

Check with `ai-sandbox-secret has <name>` (never print a value; the commands below read them
themselves). Ask the owner only for one that is missing everywhere, and tell them to store it with
`ai-sandbox-secret set <name>`, not to paste it into the chat.

**Permission given up front.** If the owner's request already says you may create the DoltHub
database (for example "onboard beads for this repository, and you can create the dolt db"), that
is the explicit OK step 5 needs: don't ask again. Without it, ask before step 5 creates anything.

1. The database name is the repo name from `origin` (lowercased, GitHub owner dropped). Check
   the server is running and not stopped on purpose.
2. If the clone already has beads data in embedded mode, stop: moving it is the owner's job.
3. Server already has the database: check its only remote is `dolthub` at `<account>/<db>`.
4. DoltHub has `<account>/<db>` (check with the API token, after confirming the token belongs to
   the account with `GET https://www.dolthub.com/api/v1alpha1/user`; DoltHub answers 404 for both
   "missing" and "not yours"): `ai-sandbox-beads-clone <db>` (never `DOLT_CLONE` or `dolt clone`:
   bd can't open the result).
5. Neither: creating a DoltHub database can't be undone. With the owner's OK (asked now, or given
   in the request), create it as **private**, then `ai-sandbox-beads-init <db> <prefix>` (never
   `bd init` yourself).
6. `ai-sandbox-beads-repo-kit <repo dir> <db> <project id>` (the id step 4 or 5 printed). It
   writes `.beads/metadata.json` and the repo kit, which makes beads work the same way in a cloud
   sandbox. If it refuses because `metadata.json` names something else, tell the owner.
7. Verify: `bash .claude/beads/beads.sh session-start` shows the status line and `bd ready`; a
   worktree sees the same issues; `ai-sandbox-beads-sync` logs `<db> ok`.
8. **A brand-new database only (step 5): test the first bead.** Run each as one plain command:
   - `bd create "First-bead test (safe to ignore)" -t task -p 4 -d "Only here to test the first bead in the new database <db>, created by beads onboarding on <date>. Opened, checked and closed automatically; there is no work to do."`
   - `bd update <id> --claim`, then `bd show <id>`: it is in progress, with that title.
   - `ai-sandbox-beads-sync`, and check its log line for `<db>` says `ok` with `ahead=` above 0.
   - Check it reached DoltHub: the API's SQL endpoint
     (`GET https://www.dolthub.com/api/v2/databases/<account>/<db>/sql` with `ref=main` and
     `q=SELECT id, status FROM issues`, the token in an `Authorization: Bearer` header from a
     file or process substitution, never on the command line) lists the bead.
   - `bd close <id> --reason "first-bead test passed: created, claimed, shown, synced to DoltHub"`,
     then `ai-sandbox-beads-sync` once more (`ok`).

   If any part fails, stop and tell the owner: the database isn't working yet.
9. Commit the kit's files on a branch and open a PR (the repo's own PR rules apply). Tell the
   owner a cloud environment needs, once, the `DOLTHUB_CREDS_JWK` variable and network access to
   doltremoteapi.dolthub.com, registry.npmjs.org and github.com.
10. Tell the owner about committed beads settings that would interfere (README step 9); don't
    change them.

A repo already using bd's embedded mode stays there until the owner moves its data. A repo with
`.claude/beads/beads.sh` is onboarded: its own `beads` skill says how it works, and its
SessionStart hook re-clones its database here if the server lacks it.

## Refreshing a repo's kit

After a bd or dolt upgrade (README "Upgrading", step 10), or when a repo's status line says
`the repo kit pins X`: `ai-sandbox-beads-repo-kit <repo dir>`, then a PR in that repo.
