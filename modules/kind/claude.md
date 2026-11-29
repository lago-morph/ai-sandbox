**kind on this host.** kind, its pinned Kubernetes 1.37 node image, kubectl and Docker are shared
and installed by ai-sandbox; the clusters belong to the repos that create them. Before any `kind`
or `kubectl` command, read the `kind` skill: check what clusters exist, name yours
`<repo>-<name>`, always pass `--context kind-<cluster>`, never touch another repo's clusters, and
never install your own kind, kubectl or Docker. If you think you need to bypass that, stop and ask
the owner.
