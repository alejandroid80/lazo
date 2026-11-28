#!/bin/sh
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo_root=$(CDPATH= cd -- "$script_dir/../../.." && pwd)

if [ "$#" -gt 1 ]; then
  printf 'Usage: %s [path/to/linux/bundle]\n' "$0" >&2
  exit 2
fi

bundle_dir=
if [ "$#" -eq 1 ]; then
  if ! bundle_dir=$(CDPATH= cd -- "$1" 2>/dev/null && pwd); then
    printf 'Bundle directory does not exist: %s\n' "$1" >&2
    exit 1
  fi
else
  for candidate in \
    "$repo_root"/apps/desktop/build/linux/*/release/bundle \
    "$repo_root"/apps/desktop/build/linux/*/debug/bundle
  do
    if [ -x "$candidate/lazo_desktop" ]; then
      bundle_dir=$candidate
      break
    fi
  done
fi

if [ -z "$bundle_dir" ] || [ ! -x "$bundle_dir/lazo_desktop" ]; then
  printf 'Build the Linux app first, or pass its bundle directory.\n' >&2
  exit 1
fi

icon_root="$HOME/.local/share/icons/hicolor"
applications_dir="$HOME/.local/share/applications"
install -Dm644 "$repo_root/assets/icons/lazo-icon.svg" \
  "$icon_root/scalable/apps/lazo.svg"
for size in 16 22 24 32 48 64 128 256 512; do
  install -Dm644 "$repo_root/assets/icons/linux/lazo-$size.png" \
    "$icon_root/${size}x${size}/apps/lazo.png"
done

mkdir -p "$applications_dir"
desktop_file="$applications_dir/lazo.desktop"
temporary_file="$desktop_file.tmp.$$"
trap 'rm -f "$temporary_file"' 0 HUP INT TERM
cat > "$temporary_file" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Lazo
Comment=Sincroniza fotos localmente con el PC
Exec="$bundle_dir/lazo_desktop"
Path=$bundle_dir
Icon=lazo
Terminal=false
Categories=Graphics;Utility;
StartupWMClass=com.example.foto_sync_desktop
EOF
chmod 644 "$temporary_file"
mv "$temporary_file" "$desktop_file"
trap - 0 HUP INT TERM

printf 'Installed Lazo desktop launcher: %s\n' "$desktop_file"
