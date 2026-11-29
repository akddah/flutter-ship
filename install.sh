#!/usr/bin/env bash
# install.sh — install the flutter-ship CLIs (testflight, playstore, tf-account)
# into a bin directory on your PATH.
#
# Usage:
#   ./install.sh                     # install to ~/.local/bin (default)
#   PREFIX=/usr/local ./install.sh   # install to /usr/local/bin (may need sudo)
#   ./install.sh --uninstall
set -euo pipefail

TOOLS=(testflight playstore tf-account testflight-runner testflight-runner-setup)
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Pick an install dir: explicit PREFIX wins, else ~/.local/bin, else /usr/local/bin.
if [[ -n "${PREFIX:-}" ]]; then
  BIN_DIR="$PREFIX/bin"
elif [[ -w "$HOME/.local/bin" || ! -e "$HOME/.local/bin" ]]; then
  BIN_DIR="$HOME/.local/bin"
else
  BIN_DIR="/usr/local/bin"
fi

if [[ "${1:-}" == "--uninstall" ]]; then
  for t in "${TOOLS[@]}"; do rm -f "$BIN_DIR/$t" && echo "removed $BIN_DIR/$t" || true; done
  # Also drop the per-account symlinks (testflight-*, playstore-*).
  find "$BIN_DIR" -maxdepth 1 -type l \( -name 'testflight-*' -o -name 'playstore-*' \) -delete 2>/dev/null || true
  exit 0
fi

mkdir -p "$BIN_DIR"
for t in "${TOOLS[@]}"; do
  [[ -f "$SRC_DIR/bin/$t" ]] || { echo "error: $SRC_DIR/bin/$t not found" >&2; exit 1; }
  install -m 0755 "$SRC_DIR/bin/$t" "$BIN_DIR/$t"
  echo "installed $t -> $BIN_DIR/$t"
done

# Warn if the chosen bin dir is not on PATH yet.
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *)
    echo
    echo "NOTE: $BIN_DIR is not on your PATH. Add this to your shell profile:"
    echo "  export PATH=\"$BIN_DIR:\$PATH\""
    ;;
esac

cat <<'NEXT'

Done. Next steps:
  1. Add your store accounts (see the README): App Store Connect keys and/or
     Google Play service-account keys under ~/.config/.
  2. Create the per-account commands:
       testflight --link      # makes testflight-<account>
       playstore  --link      # makes playstore-<account>
  3. From inside a Flutter project:
       testflight-<account>   # build + upload to TestFlight
       playstore-<account>    # build + upload to Google Play

Help: testflight --help · playstore --help · tf-account --help
NEXT
