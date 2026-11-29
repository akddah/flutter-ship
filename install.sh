#!/usr/bin/env bash
# install.sh — install the `tf-account` CLI into a bin directory on your PATH.
#
# Usage:
#   ./install.sh            # install to the best bin dir (default: ~/.local/bin)
#   PREFIX=/usr/local ./install.sh   # install to /usr/local/bin (may need sudo)
#   ./install.sh --uninstall
set -euo pipefail

NAME="tf-account"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$SRC_DIR/bin/$NAME"

# Pick an install dir: explicit PREFIX wins, else ~/.local/bin, else /usr/local/bin.
if [[ -n "${PREFIX:-}" ]]; then
  BIN_DIR="$PREFIX/bin"
elif [[ -w "$HOME/.local/bin" || ! -e "$HOME/.local/bin" ]]; then
  BIN_DIR="$HOME/.local/bin"
else
  BIN_DIR="/usr/local/bin"
fi
DEST="$BIN_DIR/$NAME"

if [[ "${1:-}" == "--uninstall" ]]; then
  rm -f "$DEST" && echo "removed $DEST" || true
  exit 0
fi

[[ -f "$SRC" ]] || { echo "error: $SRC not found" >&2; exit 1; }

mkdir -p "$BIN_DIR"
install -m 0755 "$SRC" "$DEST"
echo "installed $NAME -> $DEST"

# Warn if the chosen bin dir is not on PATH yet.
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *)
    echo
    echo "NOTE: $BIN_DIR is not on your PATH. Add this to your shell profile:"
    echo "  export PATH=\"$BIN_DIR:\$PATH\""
    ;;
esac

echo
echo "Try: $NAME --help"
