#!/usr/bin/env bash
# Pintu masuk singkat untuk `curl -fsSL <URL_REPO>/install.sh | bash`.
# Installer lengkap ada di installer/install.sh (folder installer/).
set -euo pipefail

base="${CURS_INSTALLER_URL:-https://raw.githubusercontent.com/alip-sigma/curs/main}"
base="${base%/}"
self_dir=""
if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
  self_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
fi
for cand in "$self_dir/installer/install.sh" "$self_dir/../installer/install.sh"; do
  if [[ -n "$self_dir" && -f "$cand" ]]; then
    exec bash "$cand" "$@"
  fi
done

# Dipipe atau tidak di dalam checkout: unduh installer lengkap lalu jalankan.
if command -v curl >/dev/null 2>&1; then
  tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/curs-bootstrap.XXXXXX")"
  trap 'rm -rf -- "$tmpdir"' EXIT
  curl -fsSL --retry 2 --connect-timeout 15 "$base/installer/install.sh" -o "$tmpdir/install.sh"
elif command -v wget >/dev/null 2>&1; then
  tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/curs-bootstrap.XXXXXX")"
  trap 'rm -rf -- "$tmpdir"' EXIT
  wget -q -O "$tmpdir/install.sh" "$base/installer/install.sh"
else
  printf 'curs: curl atau wget diperlukan untuk mengunduh installer.\n' >&2
  exit 1
fi
rc=0
# Jalankan sebagai skrip pipa (BASH_SOURCE kosong) agar installer membuka /dev/tty
# untuk input menu, bukan membaca sisa baris bootstrap dari stdin.
bash -s -- "$@" < "$tmpdir/install.sh" || rc=$?
exit "$rc"
