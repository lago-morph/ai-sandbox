# Architecture decision records

Decisions that affect several files or outlive a session. Each starts as a draft in a
retrospective (`retrospective/<date>-<pr>/ADR-<hash>-<name>.md`) and is adopted here, numbered,
when the owner accepts it. The `ADR-<hash>` ID stays the same.

| # | ID | Decision |
|---|----|----------|
| [0001](0001-shared-kubernetes-toolchain.md) | ADR-88c28a4786 | Shared Kubernetes toolchain on the host (kind, node image, kubectl; Docker checked only), clusters owned by repos |
