# The tools module

Shared command-line tools that every repo on the host uses at one version, pinned in
`versions.toml`. Today: **kubectl** (1.37.3). Add a tool with one `[tools.<name>]` entry
(`module = "tools"`) and a line in this doc.

Status: **ran on the laptop host** (WSL2, Ubuntu 26.04.1) on 2026-11-29: kubectl 1.37.3 installed,
the old `/usr/local/bin/kubectl` 1.35.5 removed. Not yet on any other host.

## Troubleshooting

`ai-sandbox-tools-status` prints `kubectl 1.37.3` when all is well. Otherwise:

- **`missing kubectl` / `upgrade kubectl A -> B`**: follow [Installing](#installing) or
  [Upgrading](#upgrading).
- **`another kubectl at /usr/local/bin/kubectl`**: a copy not installed by ai-sandbox is on PATH,
  usually from a repo's own setup script (k8s-platform's `scripts/sandbox-setup.sh` did this). It
  shadows or gets overwritten. Remove it with the owner's OK (`sudo rm /usr/local/bin/kubectl`), and
  tell that repo (a bead) to use the installed one on an ai-sandbox host.
- **`newer-than-pin`**: someone installed a newer version by hand. Stop and ask the owner.

kubectl works against clusters several minor versions away from it; Kubernetes only supports
±1, so if a cluster misbehaves through kubectl, check the skew first.

## What the module installs

- `~/.local/bin/kubectl` → `~/.local/share/ai-sandbox/opt/kubectl/<version>/kubectl` (by an agent,
  below; setup only checks it).
- Step `tools/10-path`: checks that no other copy of a module tool is on PATH.
- `ai-sandbox-tools-status`; the lines in the managed block of `~/.claude/CLAUDE.md`.

## Installing

For an agent, when setup stops with `missing kubectl`:

1. If another kubectl is on PATH (`type -a kubectl`), tell the owner and remove it with their OK.
2. Download `https://dl.k8s.io/release/v<version>/bin/linux/<amd64|arm64>/kubectl` (the `source`
   template in `versions.toml`), check its sha256 against `sha256.<platform>` there, and install it
   as `~/.local/share/ai-sandbox/opt/kubectl/<version>/kubectl` (mode 755).
3. `ln -sfn ~/.local/share/ai-sandbox/opt/kubectl/<version>/kubectl ~/.local/bin/kubectl`; check
   `kubectl version --client` shows the pin.
4. Append to `~/.local/state/ai-sandbox/upgrades.log` (modules/README.md) and run setup again.

## Upgrading

Change the pin and both checksums in `versions.toml` by PR (from `dl.k8s.io/.../kubectl.sha256`).
Then the same as Installing, into a new version directory; keep the old one.

### Rolling back

Point the link back at the previous `opt/kubectl/<version>/` and revert the pin.

## Credentials

None.
