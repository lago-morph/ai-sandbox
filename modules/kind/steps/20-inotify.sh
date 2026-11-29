# shellcheck shell=bash
# fs.inotify.max_user_instances >= 512. kind runs each node as a container whose processes are
# host root, so kubelet, containerd and every pod that watches files share root's inotify
# instances; the default 128 runs out ("too many open files"). Setup owns the sysctl.d file, so
# systemd-sysctl applies it at every boot (systemd is PID 1 on every ai-sandbox host).

KIND_SYSCTL_FILE=${KIND_SYSCTL_FILE:-/etc/sysctl.d/60-inotify-kind.conf}
KIND_INOTIFY_PROC=${KIND_INOTIFY_PROC:-/proc/sys/fs/inotify/max_user_instances}
KIND_INOTIFY_MIN=512

_kind_sysctl_src() { echo "${AI_SANDBOX_MODULE_DIR:-$AI_SANDBOX_MODULES_DIR/kind}/templates/sysctl/60-inotify-kind.conf"; }
_kind_inotify_now() { cat "$KIND_INOTIFY_PROC" 2>/dev/null || echo 0; }

check() {
  local ok=0
  cmp -s "$(_kind_sysctl_src)" "$KIND_SYSCTL_FILE" || { info "$KIND_SYSCTL_FILE is missing or differs"; ok=1; }
  [ "$(_kind_inotify_now)" -ge $KIND_INOTIFY_MIN ] ||
    { info "fs.inotify.max_user_instances is $(_kind_inotify_now), kind needs >= $KIND_INOTIFY_MIN"; ok=1; }
  return $ok
}

apply() {
  if ! cmp -s "$(_kind_sysctl_src)" "$KIND_SYSCTL_FILE"; then
    sudo install -m 644 "$(_kind_sysctl_src)" "$KIND_SYSCTL_FILE"
  fi
  [ "$(_kind_inotify_now)" -ge $KIND_INOTIFY_MIN ] || sudo sysctl -q -p "$KIND_SYSCTL_FILE" >/dev/null
}
