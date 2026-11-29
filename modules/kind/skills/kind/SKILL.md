---
name: kind
description: How to use kind (Kubernetes in Docker) and kubectl on this ai-sandbox host - check which clusters already exist, name a new cluster after your repo, create and delete clusters, get its kube context, and never install your own kind, kubectl or Docker. Use before any kind or kubectl command, or when asked to create, use, reset or delete a local Kubernetes cluster.
---

# kind on this host

kind, kubectl and Docker are shared by every repo and session on this host. ai-sandbox installs
them at the versions pinned in its `versions.toml` (kind 0.33.0, Kubernetes 1.37.0 node image,
kubectl 1.37.3). The clusters belong to the repos that create them.

## Rules

1. **Look before you create, use or delete.** Run `kind get clusters` and
   `kubectl config get-contexts` first. Other repos, and other sessions of your own repo, may
   have clusters running right now.
2. **Name every cluster `<repo>-<name>`.** `<repo>` is your repository's name (not the worktree's),
   lowercased; `<name>` is yours, e.g. `k8s-platform-dev`. Only letters, digits and `-`, and keep
   the whole name short (under about 40 characters). The prefix is how anyone can tell who made a
   cluster that is still running.
3. **Only touch clusters with your repo's prefix.** One with your prefix that you didn't create
   this session may belong to another session of your repo: ask before deleting or resetting it.
   Never use or delete a cluster with another repo's prefix, or no prefix.
4. **Always pass `--context kind-<cluster>`** to kubectl (or `--kubeconfig` to a file of your own).
   Never `kubectl config use-context`: `~/.kube/config` is shared, and the current context is
   whatever the last session switched to (`kind create cluster` switches it too).
5. **Use the installed tools only.** Don't install, download or build kind, kubectl or Docker, in
   your home directory, a repo, `/tmp`, `/usr/local/bin` or anywhere else (a repo's setup script
   or recipe that does so is wrong here: tell the owner), and don't start `dockerd`. The same goes
   for any subagent you start: tell it these rules. Don't
   create clusters with another node image. If something is missing, at the wrong version, or you
   believe you need to bypass any rule here, **stop and ask the owner** in this session.
6. **Delete your clusters when you're done** with them, unless the owner wants them kept.

## Commands

```bash
repo=$(basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")" | tr 'A-Z_' 'a-z-')
name="$repo-dev"                                   # <repo>-<name>

kind get clusters                                  # 1. what exists (all repos)
kind create cluster --name "$name" --image "$(ai-sandbox-kind-image)"   # 2. create (pinned image)
kind create cluster --name "$name" --image "$(ai-sandbox-kind-image)" --config kind.yaml  # multi-node etc.
kubectl --context "kind-$name" get nodes           # 3. use it, always naming the context
kind export kubeconfig --name "$name"              # 4. (re)write its context into ~/.kube/config
kind load docker-image my-image:dev --name "$name" # 5. make a local image available to the nodes
kind delete cluster --name "$name"                 # 6. delete it (also removes its context)
```

- **The kube context.** `kind create cluster` adds a context named `kind-<cluster>` to
  `~/.kube/config`. If it's missing (deleted by hand, or a cluster made with `--kubeconfig`), run
  `kind export kubeconfig --name <cluster>` to write it back. `kind get kubeconfig --name <cluster>`
  prints it without writing anything (e.g. `> /tmp/my.kubeconfig` for a file of your own).
- **Who made a cluster, and when:** the prefix, and
  `docker ps -a --filter label=io.x-k8s.kind.cluster --format '{{.Label "io.x-k8s.kind.cluster"}} {{.Names}} {{.RunningFor}}'`.
- **Logs for a broken cluster:** `kind export logs --name <cluster> /tmp/kind-logs-<cluster>`.

## When something doesn't work

Run `ai-sandbox-status` (or `ai-sandbox-kind-status`) first. It says whether kind is installed at
its pin, whether Docker answers and whether the host's inotify limit is set, and lists the
clusters. The troubleshooting guide is
`~/.local/share/ai-sandbox/modules/kind/README.md` (and `.../modules/docker/README.md`). Pods failing
with "too many open files" mean the inotify limit isn't set: tell the owner, don't change sysctls
yourself.
