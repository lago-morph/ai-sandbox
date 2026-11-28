# ADR: Agents install and upgrade modules; setup only copies files and checks

- **ID**: ADR-a3b4ac11b0
- **Status**: Draft (not yet adopted)
- **Date**: 2026-11-28
- **Source retrospective**: ../2026-11-28-41.md
- **PRs covered**: #28, #29, #31

## Context

The first modules design (#26) had setup run upgrades through scripted phases: pre-upgrade backup,
side-by-side install, switch, verify, rollback, post-upgrade. The review board (#28) showed what
that really needed: a "blocked" step outcome, per-tool hooks, a fresh-install path, an
in-progress journal for killed upgrades, quiesce/resume of services, irreversible-migration
handling, a setup lock, and tests for all of it. The owner's view: installs and upgrades are rare
and an agent runs setup anyway ("Let's just have instructions to an AI agent for what to do… rather
than encoding all that stuff"), and a setup failure should just say why and what to do.

## Decision

Setup copies a module's files and checks its tools against `versions.toml`, stopping with the
README section to follow, while installing and upgrading tools and anything touching data is done
by an agent following the module README.

- Setup's module part: step `35-modules` copies `modules/<name>/` files (commands, skills, units,
  `claude.md`, `settings.json`) from whichever checkout runs it; after the base steps, each tool is
  checked (`missing`, `upgrade`, `newer-than-pin`, `too-old`, `no-checksum`, `unmanaged`) and any
  result but `ok` stops setup, naming e.g. `modules/beads/README.md#upgrading`.
- A module's own `steps/` do only what's safe to repeat without an agent (config files, units,
  credentials).
- Each module README has Installing, Upgrading, Rolling back, Credentials and Troubleshooting
  sections written for an agent, saying where to stop and ask the owner.
- The normal loop: setup stops → session follows the README or relays to the owner → setup is
  re-run.

## Alternatives considered

- **Scripted upgrade phases with journals and rollback** (#26, review board): rejected as complex
  and fragile for something done a few times a year, and each mechanism needed its own tests.
- **Setup installs tools itself, agent only for upgrades**: rejected for one path for both.
- **Running module scripts straight from the main checkout**: rejected; units would point into a
  checkout or worktree that can change or disappear. Setup copies, like the base install.

## Consequences

- Far less code: the framework is a checker, a copier and a few helpers.
- The quality of installs and upgrades depends on the README and the agent; the README must say
  exactly what to check and where to stop (the beads upgrade order: sync, tag, stop, copy, install,
  migrate, verify locally, only then push).
- Setup often stops on a real host by design; the message must name the doc section.
- Real-host bugs show up at install time (three did: #32, #33, #36), so a host pilot per module matters.

## References

- [`../2026-11-28-41.md`](../2026-11-28-41.md) — the source retrospective.
- `modules/README.md` ("What setup does", "Module docs"), `lib/modules.sh`, `lib/steps/35-modules.sh`.
- PRs #28, #29, #31.
