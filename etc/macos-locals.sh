#!/bin/bash
# vim: set expandtab ts=2 sts=2 sw=2:

# A collection of bash scripts for installing some libraries/packages in
# the user namespace ($HOME/.local/). Similar to etc/linux-locals.sh

set -eu -o pipefail

PREFIX="$HOME/.local"

COLOR_NONE="\033[0m"
COLOR_RED="\033[0;31m"
COLOR_GREEN="\033[0;32m"
COLOR_YELLOW="\033[0;33m"
COLOR_CYAN="\033[0;36m"
COLOR_WHITE="\033[1;37m"

_which() {
  which "$@" >/dev/null || { echo "$@ not found"; return 1; }
  echo -e "\n${COLOR_CYAN}$(which "$@")${COLOR_NONE}"
}

#---------------------------------------------------------------------------------------------------

install_uv() {
  # Install uv, into ~/.local/bin/uv
  # To update, run `uv self update`
  # https://docs.astral.sh/uv/getting-started/installation/
  curl -LsSf https://astral.sh/uv/install.sh | sh

  _which uv
  uv --version
}

#---------------------------------------------------------------------------------------------------
# entrypoint script
if [ `uname` != "Darwin" ]; then
  echo "Run on macOS (not on Linux)"; exit 1
fi
if [[ -n "${1:-}" && "${1:-}" != "--help" ]] && \
  declare -f "${1:-}" | { command -v bat &>/dev/null && bat --language=bash --style=grid || cat; }; then
  $@
else
  [[ "$#" == 0 ]] || echo "Unknown command: ${1}"
  echo "Usage: $0 [command], where command is one of the following:"
  declare -F | cut -d" " -f3 | grep -v '^_'
  exit 1;
fi
