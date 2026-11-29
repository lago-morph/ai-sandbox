# ADR: VERSION names the commit setup last ran from

- **ID**: ADR-408ee0fe4c
- **Status**: Draft (not yet adopted)
- **Date**: 2026-11-29
- **Source retrospective**: ../2026-11-29-51.md
- **PRs covered**: #51

## Context

Step `30-install` wrote `~/.local/share/ai-sandbox/VERSION` (`git describe --always --dirty` of
the checkout) as part of its apply. It ran only when its own files (bin, lib, config, templates,
versions.toml) differed. Changes since then had all gone through the modules step (35-modules,
for beads), so on 2026-11-29 the laptop's VERSION said `73dfec4` while everything installed
matched `988f9d4`.

When asked, the agent called this harmless and suggested leaving it. The owner disagreed: "you
need to be able to see if things are current by looking at a commit hash, not by going through
all of the different install directories and files and comparing their versions. So that is a
bug." (bead `as-1hm`).

## Decision

Every setup run that applies anything writes the checkout's `git describe` to
`~/.local/share/ai-sandbox/VERSION`. Setup reports the host as pending whenever VERSION differs
from the checkout it runs from.

Implemented in `30-install`'s check: it fails with
`VERSION is <have>, this checkout is <want>` when they differ. Apply always rewrites the file.
When the checkout isn't a git repo (`git describe` fails), there is nothing to compare and the
check is skipped.

## Alternatives considered

- **Write VERSION at the end of `setup.sh` whatever ran.** Equivalent in effect. Rejected because
  a run that stops early (e.g. a module waiting for an agent install) would still record the new
  commit as if fully applied. With the check in step 30, the record goes with the files that step
  copies.
- **Record per-module versions instead of one hash.** More precise, but it's exactly the "compare
  all the install directories" the owner wanted to avoid. Module tool versions are already
  reported by `ai-sandbox-versions`.
- **Leave it, and document that VERSION may lag.** Rejected by the owner (above).

## Consequences

- One `cat ~/.local/share/ai-sandbox/VERSION` says which commit the host was last set up from.
- Any new commit in the checkout setup runs from (even docs only) makes `./setup.sh --check`
  report `30-install` pending until setup runs again. Seen at once in #51, where the commit
  recording the first host run required a second setup run. Run setup from main after the merge,
  as CLAUDE.md already says.
- A `-dirty` working tree shows as such, so applying uncommitted changes is visible.

## References

- [`../2026-11-29-51.md`](../2026-11-29-51.md) — the source retrospective.
- `lib/steps/30-install.sh`; test `test_setup_install_step` in `tests/run.sh`.
- PRs: #51. Bead `as-1hm` (closed).
