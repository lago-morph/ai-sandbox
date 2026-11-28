# ADR: One versions.toml for every module and tool

- **ID**: ADR-1c84464698
- **Status**: Draft (not yet adopted)
- **Date**: 2026-11-28
- **Source retrospective**: ../2026-11-28-41.md
- **PRs covered**: #28, #29, #31

## Context

ai-sandbox hosts several repos that share software (bd, dolt, later Node, kind). The owner wanted
the versions "in one place, so the individual repositories don't have to decide on the versions",
and kept separate from scripts ("I'm not comfortable with having the configurations mixed in with
the shell script"). The first design (#26) put pins in each module's `module.conf`, with a rule
that a tool may be pinned in only one listed module, and pin "kinds" for downloads, apt, npm and
external tools. The review board (#28) found that needed new syntax for each install method and a
`needs` list for unpinned tools. The owner rejected unpinned tools ("We need to pin all the
tools"), asked for an existing convention, and needed `>=` because different distros ship
different versions of tools like jq.

## Decision

Every tool ai-sandbox installs or relies on is listed once in `versions.toml` at the repo root,
pinned exactly (`==`) when ai-sandbox installs it and given a minimum (`>=`) when the distro
provides it, in a subset of Python specifier syntax.

- `[modules.<name>]`: `description`, `requires` (a check only).
- `[tools.<name>]`: `module` (`base` for the base setup), `version`, `source`
  (`github:`, `url:`, `npm:`, `pypi:`, `system`), and for downloads `asset`, `platforms` and
  `sha256.<platform>` (`linux-amd64`, `linux-arm64`). The digest is taken from the release when the
  pin is written, never at install time.
- Specifiers: `==X`, `>=X`, `<X`, comma for "and". Read with `tomli` on every Python version.
- TOML rejects duplicate keys, so "pinned in two modules" can't happen.
- The Claude CLI isn't pinned (it updates itself). Repos' own dependencies are out of scope.

## Alternatives considered

- **Per-module `module.conf`** (#26): rejected by the owner in favour of one central file; also
  needed a cross-module duplicate check and its own parser.
- **mise (`mise.toml` + lockfile)**: widely used (about 36.6k GitHub stars, frequent releases)
  but essentially one maintainer, and it has no `>=`, which distro tools need. Rejected.
- **aqua / asdf**: exact versions only; asdf has no checksum lockfile.
- **npm semver ranges** (`^`, `~`): the owner preferred the better-known Python form.
- **`tomllib` with a `tomli` fallback**: the owner chose `tomli` always, for one code path.

## Consequences

- One place to see and change versions; `./setup.sh --check` and `ai-sandbox-versions` read it.
- Downloads are checksum-verified from a committed digest; adding arm64 is one line per tool.
- Hosts need `python3-tomli` (installed by the packages step on every distro).
- Version changes are PRs; nothing installs "latest" and no timer upgrades anything.
- `requires` has no ordering or cascading semantics; a module that needs them will have to extend this.

## References

- [`../2026-11-28-41.md`](../2026-11-28-41.md) — the source retrospective.
- `modules/README.md` ("versions.toml"), `lib/versions.py`, `versions.toml`.
- PRs #28 (design), #29 (implementation), #31 (dolt and bd pins).
