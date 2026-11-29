**Docker on this host.** Docker is the host's engine (the distro's package, run by systemd),
maintained by the owner through ai-sandbox. Use it as it is. Never install Docker, start `dockerd`
yourself, or change its config or socket. If `docker info` fails, stop and tell the owner (run
`ai-sandbox-status` first); don't work around it.
