# The docker module

The host's Docker engine, which kind (and anything else that needs containers) uses. Setup
**checks** it and never installs, starts or reconfigures it: Docker on an ai-sandbox host is the
owner's to maintain. On the laptop host it is Ubuntu's `docker.io` package, run by systemd (not
Docker Desktop's WSL integration).

Status: **ran on the laptop host** (WSL2, Ubuntu 26.04.1, docker.io 29.1.3) on 2026-11-29. The
"Docker Desktop" and "daemon down" paths are untested.

## Troubleshooting

`ai-sandbox-docker-status` prints `engine <version> answers` when all is well. Otherwise:

- **`the Docker daemon doesn't answer`**: check `systemctl status docker.service docker.socket`
  and `journalctl -u docker -n 50`. Show the owner. Don't start `dockerd` by hand (a repo's script
  may do that in a cloud sandbox; never here): a daemon started outside systemd has no restart,
  no logs in the journal and leaves a pidfile that confuses the next start. With the owner's OK,
  `sudo systemctl start docker`.
- **`permission denied ... docker.sock`**: the user isn't in group `docker` yet (setup adds it;
  it takes effect after a restart, on WSL `wsl.exe --shutdown`). Don't `chmod` the socket.
- **`too-old docker`**: the distro's package is older than `versions.toml` accepts. Ask the owner
  (update the package, or lower the minimum by PR).
- **`missing docker`**: see Installing.

## What the module does

- `versions.toml`: `docker` is a `system` tool with a minimum version (`>=24.0`, what Ubuntu
  24.04 shipped at release in 2023), not a pin: the distro updates it.
- Step `docker/10-access`: adds the user to group `docker` (sudo) and checks the daemon answers
  (`docker info`); stops setup if it doesn't.
- Deny rules for `dockerd` in `~/.claude/settings.json`; the lines in `~/.claude/CLAUDE.md`;
  `ai-sandbox-docker-status`.

## Installing

Only with the owner's OK, as it is a host-wide change. On Ubuntu: `sudo apt-get install docker.io`
(the distro's package, started by systemd), then run setup again. Docker Desktop's WSL integration
also passes the check if its version is new enough; the owner chooses.

## Upgrading

The distro's updates (`apt`) do it. To require a newer minimum, change `version` in
`versions.toml` by PR.

### Rolling back

Through the distro's package manager, with the owner.

## Credentials

None.
