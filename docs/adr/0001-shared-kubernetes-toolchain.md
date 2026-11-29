# ADR 0001: Shared Kubernetes toolchain on the host, clusters owned by repos

- **ID**: ADR-88c28a4786
- **Status**: Accepted 2026-11-29 (implemented in #51; adopted from the retrospective draft)
- **Date**: 2026-11-29
- **Source retrospective**: [retrospective/2026-11-29-51.md](../../retrospective/2026-11-29-51.md)
- **PRs covered**: #51

## Context

Several repos on an ai-sandbox host run local Kubernetes clusters with kind. Before #51 each repo
brought its own tools. On the laptop:
- k8s-platform's session-start hook ran `scripts/sandbox-setup.sh`. That put kubectl 1.35.5 in
  `/usr/local/bin` and would re-download it whenever the version differed from its own pin.
- Its subagents curled kind (v0.33.0 and v0.27.0) and kubectl into five directories under
  `/tmp`.
- It started `dockerd` by hand when Docker didn't answer.
- It created clusters named `k8-platform-chainsaw` and `argo37`, which say little about who
  owns them.

Every session shares `~/.kube/config` and one Docker daemon, so one session's
`kubectl config use-context` or cluster delete can hit another's work. The owner wanted versions
decided centrally: "your thing about the kubectl host is exactly why we are pinning it
centrally". Clusters should stay each repo's own. The Docker engine is the owner's to maintain:
"if it's not running, there needs to be an error ... because that means something has to be
maintained on that sandbox, which is on my laptop".

## Decision

ai-sandbox installs kind, its node image and kubectl at one pinned version per host, and checks
the host's Docker but never installs or starts it. Every kind cluster belongs to the repo that
creates it and is named `<repo>-<name>`, and no session installs its own copies of these tools.

- `versions.toml` pins kind (`==0.33.0`, sha256 per platform). The node image is pinned by digest
  in `node_image` on `[tools.kind]` (`kindest/node:v1.37.0@sha256:a1ed56cf…`), and
  `ai-sandbox-kind-image` prints it.
- kubectl is pinned in the `tools` module (`==1.37.3`). Docker is a `system` tool with a minimum
  (`>=24.0`, what Ubuntu 24.04 shipped with), so hosts that haven't updated in years still pass.
- Setup fails while another copy of kind or kubectl is on PATH (`module_path_check`), and stops if
  `docker info` fails. Settings deny `dockerd`.
- The `kind` skill (installed in `~/.claude/skills/kind/`) is the rule for sessions:
  - check `kind get clusters` and `kubectl config get-contexts` first;
  - name clusters `<repo>-<name>`;
  - always pass `--context kind-<cluster>`;
  - touch only your own repo's clusters;
  - never install kind, kubectl or Docker, in `/tmp` included, and give subagents the same rules;
  - stop and ask the owner before bypassing any of this.
- The module creates no clusters.

## Alternatives considered

- **Each repo pins and installs its own kind and kubectl** (the status quo). Rejected: this is
  how the host ended up with three kind versions and four kubectl copies, and with a script that
  overwrites another repo's tools.
- **Put the node image in a separate `[tools.kindest-node]` entry with a new `image:` source.**
  Rejected: the image is only valid for one kind release, and the owner wanted it in the kind
  module. A field on the kind entry keeps them in one place, so they change together.
- **Install Docker from Docker's own apt repo, pinned exactly.** Rejected for now: it would
  replace the distro package and stop every running container. Docker is broadly compatible
  with kind, and the distro patches it.
- **The module creates a shared cluster for all repos.** Rejected by the owner: clusters are
  owned by each repo.
- **Log every kind command.** kind has no option for it. A wrapper was judged "something crazy";
  the name prefix and the containers' age answer "who made this".

## Consequences

- One `versions.toml` change upgrades kind, its image and kubectl for every repo on the host.
  Clusters on the old image keep running and are the repos' to recreate.
- Repo scripts that install tools must learn about ai-sandbox hosts (k8s-platform `kp-uvy.20`).
  In an Anthropic cloud sandbox they may still install what they like.
- Setup stops on a hand-installed copy on PATH, which is a manual step for the owner. Copies
  outside PATH (e.g. `/tmp`) are left to the skill (retro R4 proposes a status warning). Other
  shared CLIs (helm, argocd, …) are not covered yet (retro R5, bead as-rwy).
- Docker outages are visible (`ai-sandbox-status`) but never repaired automatically.

## References

- [`retrospective/2026-11-29-51.md`](../../retrospective/2026-11-29-51.md) — the source retrospective.
- [`modules/kind/README.md`](../../modules/kind/README.md), [`modules/tools/README.md`](../../modules/tools/README.md),
  [`modules/docker/README.md`](../../modules/docker/README.md),
  [`modules/kind/skills/kind/SKILL.md`](../../modules/kind/skills/kind/SKILL.md).
- Builds on ADR-1c84464698 (one versions.toml) and ADR-a3b4ac11b0 (agents install modules) from
  [`retrospective/2026-11-28-41/`](../../retrospective/2026-11-28-41/) (drafts, not yet adopted).
- PRs: #51. k8s-platform beads `kp-uvy.20`, `kp-uvy.21`.
