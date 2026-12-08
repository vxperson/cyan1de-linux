#!/usr/bin/env bash
# Build the Calamares package used by the live ISO. Calamares is not in the
# Arch repositories, so it is built from the pinned AUR recipe into localrepo/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/installer/aur/calamares"
WORK="$ROOT/build/calamares-aur"
DEST="$ROOT/localrepo"

DEPS=(
    kcoreaddons kpmcore libpwquality
    qt6-declarative qt6-svg yaml-cpp extra-cmake-modules
    libglvnd ninja qt6-tools qt6-translations
)

missing=()
pacman -Qg base-devel >/dev/null 2>&1 || missing+=(base-devel)
for dep in "${DEPS[@]}"; do
    pacman -Q "$dep" >/dev/null 2>&1 || missing+=("$dep")
done
if [ "${#missing[@]}" -gt 0 ]; then
    echo "Installing Calamares build dependencies: ${missing[*]}"
    sudo pacman -S --needed --noconfirm "${missing[@]}"
fi

command -v makepkg >/dev/null || {
    echo "makepkg is missing (install base-devel)" >&2
    exit 1
}

mkdir -p "$WORK" "$DEST"
rsync -a --delete "$SRC/" "$WORK/"
rm -f "$WORK"/*.pkg.tar.* 2>/dev/null || true

echo "Building Calamares from the pinned AUR recipe..."
( cd "$WORK" && \
  PKGDEST="$DEST" SRCDEST="$ROOT/build/calamares-src" \
  makepkg -f --noconfirm )

# Debug symbols are not useful on the live ISO.
rm -f "$DEST"/calamares-debug-*.pkg.tar.zst

echo "Calamares package written to $DEST"
