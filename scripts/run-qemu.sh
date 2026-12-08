#!/usr/bin/env bash
# Boot the newest ISO in QEMU (BIOS). Requires qemu-desktop.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="$(find "$ROOT/out" -maxdepth 1 -name '*.iso' -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"
[ -n "$ISO" ] || { echo "No ISO in $ROOT/out" >&2; exit 1; }
exec qemu-system-x86_64 -enable-kvm -cpu host -m 4G -smp 4 \
    -device virtio-vga-gl -display gtk,gl=on \
    -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
    -cdrom "$ISO" -boot d
