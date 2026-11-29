# shellcheck shell=bash
# The module's tools are the only copies on PATH: a hand-installed kubectl elsewhere (e.g.
# /usr/local/bin, put there by a repo's own setup script) would shadow ai-sandbox's or be
# overwritten by that script. Setup doesn't remove other copies; README.md#installing says how.

# shellcheck source=../../../lib/modules.sh
source "$AI_SANDBOX_LIB/modules.sh"

check() {
  local out
  out=$(module_path_check "${AI_SANDBOX_MODULE:-tools}") && return 0
  while read -r l; do info "$l"; done <<<"$out"
  return 1
}

apply() {
  local out
  out=$(module_path_check "${AI_SANDBOX_MODULE:-tools}") ||
    die "$out"$'\n'"   follow modules/${AI_SANDBOX_MODULE:-tools}/README.md#installing (remove the other copy, with the owner's OK)"
}
