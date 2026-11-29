# shellcheck shell=bash
# The user can reach the host's Docker daemon: it is in the docker group, and the daemon answers.
# Setup never installs, starts or reconfigures Docker: the engine is the owner's to maintain, so a
# daemon that doesn't answer stops setup (modules/docker/README.md#troubleshooting).

docker_answers() { timeout 10 docker info --format '{{.ServerVersion}}' >/dev/null 2>&1; }

check() {
  local ok=0
  if ! getent group docker >/dev/null; then info "group docker does not exist (is Docker installed?)"; ok=1
  elif ! id -nG "$USER" | tr ' ' '\n' | grep -qx docker; then info "$USER is not in group docker"; ok=1
  elif ! id -nG | tr ' ' '\n' | grep -qx docker; then
    info "$USER is in group docker, but running processes aren't yet; restart the machine (WSL: wsl.exe --shutdown) to pick it up"
  fi
  docker_answers || { info "the Docker daemon doesn't answer (docker info fails)"; ok=1; }
  return $ok
}

apply() {
  getent group docker >/dev/null ||
    die "group docker does not exist: Docker isn't installed; follow modules/docker/README.md#installing"
  if ! id -nG "$USER" | tr ' ' '\n' | grep -qx docker; then
    sudo usermod -aG docker "$USER"
    info "added $USER to group docker; it takes effect after a restart (WSL: wsl.exe --shutdown)"
  fi
  docker_answers ||
    die "the Docker daemon doesn't answer (docker info fails). Don't start dockerd by hand: tell the owner; see modules/docker/README.md#troubleshooting"
}
