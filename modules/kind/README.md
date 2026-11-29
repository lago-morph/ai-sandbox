# The kind module

[kind](https://kind.sigs.k8s.io) runs Kubernetes clusters as Docker containers. The module installs
kind at one pinned version, pins the node image every cluster uses (Kubernetes 1.37.0, by
digest), raises the inotify limit kind needs, and gives every session the `kind` skill. **It
creates no clusters**: each repo creates and deletes its own, named `<repo>-<name>`.

Requires the `docker` and `tools` (kubectl) modules. Why it works this way: [ADR 0001](../../docs/adr/0001-shared-kubernetes-toolchain.md).

Status: **ran on the laptop host** (WSL2, Ubuntu 26.04.1) on 2026-11-29 from PR #51's branch:
setup installed it, replaced the hand-made inotify file, and a test cluster
(`ai-sandbox-smoke`, the pinned image) came up Ready on v1.37.0 and was deleted. Not yet on any
other host.

## Troubleshooting

`ai-sandbox-kind-status` prints `kind 0.33.0, clusters: ...` when all is well. Otherwise:

- **`missing kind` / `upgrade kind`**: [Installing](#installing) / [Upgrading](#upgrading).
- **`another kind at ...`**: a kind not installed by ai-sandbox is on PATH. Remove it with the
  owner's OK, and tell the repo that installed it to use this one.
- **`fs.inotify.max_user_instances is N`**: run setup (step `kind/20-inotify`). Pods failing with
  "too many open files" is the symptom.
- **`Docker doesn't answer`**: see the docker module's Troubleshooting.
- **A cluster nobody owns up to**: its prefix names the repo. See its age with
  `docker ps -a --filter label=io.x-k8s.kind.cluster`. Ask the owner before deleting it.
- **A cluster that won't start**: `kind export logs --name <cluster> /tmp/kind-logs`, and check it
  was created with `ai-sandbox-kind-image` (another node image may not work with this kind).

## What the module installs

- `~/.local/bin/kind` → `~/.local/share/ai-sandbox/opt/kind/<version>/kind` (by an agent, below;
  setup only checks it).
- `node_image` on `[tools.kind]` in `versions.toml`: `kindest/node:v1.37.0@sha256:…`, the image
  built for kind 0.33.0. `ai-sandbox-kind-image` prints it. Docker pulls it the first time a cluster
  is created.
- Step `kind/10-path`: no other kind on PATH.
- Step `kind/20-inotify`: `/etc/sysctl.d/60-inotify-kind.conf` (`fs.inotify.max_user_instances =
  512`), applied at once and by systemd-sysctl at every boot. `fs.inotify.max_user_watches` is
  left alone (Ubuntu's default is already 524288 on the laptop).
- The `kind` skill in `~/.claude/skills/kind/`: the rules and commands for sessions.
- `ai-sandbox-kind-status`, `ai-sandbox-kind-image`; the lines in `~/.claude/CLAUDE.md`.

Command logging: kind has no option to log the commands run against it, so the module doesn't
add one. The `<repo>-` prefix and the containers' age say who made a cluster and when.

## Installing

For an agent, when setup stops with `missing kind`:

1. If another kind is on PATH (`type -a kind`), tell the owner and remove it with their OK.
2. Download the release asset `kind-linux-<amd64|arm64>` of
   `github.com/kubernetes-sigs/kind` at the pinned tag, check its sha256 against `versions.toml`,
   and install it as `~/.local/share/ai-sandbox/opt/kind/<version>/kind` (mode 755).
3. `ln -sfn ~/.local/share/ai-sandbox/opt/kind/<version>/kind ~/.local/bin/kind`; check
   `kind version` shows the pin.
4. Append to `~/.local/state/ai-sandbox/upgrades.log` and run setup again.

## Upgrading

A new kind release comes with its own node images. By PR, change in `versions.toml`: the kind
pin, both checksums (the release's `.sha256sum` assets), and `node_image` (the image and digest
for the wanted Kubernetes version from the release notes). Keep kubectl (tools module) within a
few minor versions of the node image. Then install as above into a new version directory.

Existing clusters keep running on their old image; they are the repos'. Tell the owner which
clusters exist (`kind get clusters`) so the repos can recreate them on the new image.

### Rolling back

Point the link back at the previous `opt/kind/<version>/` and revert the pins. Clusters created
with the new node image may not work with the old kind: recreate them.

## Credentials

None.
