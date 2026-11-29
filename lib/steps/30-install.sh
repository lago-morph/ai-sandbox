# shellcheck shell=bash
# Copies this repo's commands to ~/.local/bin and its lib/config/templates and versions.toml to
# ~/.local/share/ai-sandbox, and records in ~/.local/share/ai-sandbox/VERSION the commit
# (git describe) of the checkout setup last ran from, so one hash says what the host runs. The
# host only changes when setup is run again.

INSTALL_DIRS=(lib config templates)

_checkout_version() { git -C "$AI_SANDBOX_REPO_DIR" describe --always --dirty 2>/dev/null; }

_bin_files() { find "$AI_SANDBOX_REPO_DIR/bin" -maxdepth 1 -type f -printf '%f\n' | sort; }

check() {
  local ok=0 f d
  for f in $(_bin_files); do
    cmp -s "$AI_SANDBOX_REPO_DIR/bin/$f" "$AI_SANDBOX_BIN/$f" || { info "$AI_SANDBOX_BIN/$f is missing or differs"; ok=1; }
  done
  for d in "${INSTALL_DIRS[@]}"; do
    diff -rq --exclude=__pycache__ "$AI_SANDBOX_REPO_DIR/$d" "$AI_SANDBOX_SHARE/$d" >/dev/null 2>&1 || { info "$AI_SANDBOX_SHARE/$d is missing or differs"; ok=1; }
  done
  cmp -s "$AI_SANDBOX_REPO_DIR/versions.toml" "$AI_SANDBOX_SHARE/versions.toml" || { info "$AI_SANDBOX_SHARE/versions.toml is missing or differs"; ok=1; }
  local want have; want=$(_checkout_version) have=$(cat "$AI_SANDBOX_SHARE/VERSION" 2>/dev/null)
  if [ -n "$want" ] && [ "$want" != "$have" ]; then info "$AI_SANDBOX_SHARE/VERSION is ${have:-missing}, this checkout is $want"; ok=1; fi
  return $ok
}

apply() {
  local f d
  mkdir -p "$AI_SANDBOX_BIN" "$AI_SANDBOX_SHARE"
  # Remove commands a previous install put there that this version no longer has.
  if [ -f "$AI_SANDBOX_SHARE/installed-bin.txt" ]; then
    for f in $(comm -23 <(sort "$AI_SANDBOX_SHARE/installed-bin.txt") <(_bin_files)); do
      rm -f "$AI_SANDBOX_BIN/$f"
    done
  fi
  for f in $(_bin_files); do install -m 755 "$AI_SANDBOX_REPO_DIR/bin/$f" "$AI_SANDBOX_BIN/$f"; done
  _bin_files > "$AI_SANDBOX_SHARE/installed-bin.txt"
  for d in "${INSTALL_DIRS[@]}"; do
    rm -rf "${AI_SANDBOX_SHARE:?}/${d:?}"
    cp -r "$AI_SANDBOX_REPO_DIR/$d" "$AI_SANDBOX_SHARE/$d"
    find "$AI_SANDBOX_SHARE/$d" -depth -type d -name __pycache__ -exec rm -rf {} +
  done
  cp "$AI_SANDBOX_REPO_DIR/versions.toml" "$AI_SANDBOX_SHARE/versions.toml"
  _checkout_version > "$AI_SANDBOX_SHARE/VERSION" || true
}
