#!/usr/bin/env bash
# Build the Cyan1de Linux live ISO. Run as your user; mkarchiso is invoked via sudo.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

"$ROOT/scripts/stage.sh"

# Always start from a clean work tree. Reusing it after a build would reuse a
# root-owned airootfs and can silently bake stale files into the ISO.
if [ -e "$ROOT/work" ]; then
    sudo rm -rf "$ROOT/work"
fi

if [ "$EUID" -ne 0 ]; then
    command -v mkarchiso >/dev/null || { echo "mkarchiso not found (install archiso)" >&2; exit 1; }
    sudo -- env PATH="$PATH" mkarchiso -v -w "$ROOT/work" -o "$ROOT/out" "$ROOT/build/profile"
    sudo chown -R "$(id -u):$(id -g)" "$ROOT/out" "$ROOT/build"
else
    mkarchiso -v -w "$ROOT/work" -o "$ROOT/out" "$ROOT/build/profile"
fi

ISO="$(find "$ROOT/out" -maxdepth 1 -name '*.iso' -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"
if [ -n "$ISO" ]; then
    echo
    echo "ISO: $ISO"
    sha256sum "$ISO"
fi
