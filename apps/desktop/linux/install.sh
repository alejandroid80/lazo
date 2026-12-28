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

install_dir="$HOME/.local/opt/lazo"
icon_root="$HOME/.local/share/icons/hicolor"
applications_dir="$HOME/.local/share/applications"
install -d "$install_dir"
cp -a "$bundle_dir/." "$install_dir/"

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
Exec="$install_dir/lazo_desktop"
Icon=lazo
Terminal=false
Categories=Graphics;Utility;
StartupWMClass=com.example.lazo_desktop
EOF
chmod 644 "$temporary_file"
mv "$temporary_file" "$desktop_file"
trap - 0 HUP INT TERM

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t "$icon_root"
fi

printf 'Installed Lazo to %s\n' "$install_dir"
printf 'Installed desktop launcher: %s\n' "$desktop_file"
if ! command -v ffmpeg >/dev/null 2>&1; then
  printf 'Note: install FFmpeg to enable video thumbnails.\n' >&2
fi
if [ ! -f "$install_dir/lib/libmpv.so.2" ] &&
  command -v ldconfig >/dev/null 2>&1 &&
  ! ldconfig -p 2>/dev/null | grep -q 'libmpv\.so'; then
  printf 'Note: this build needs libmpv installed on the system to start.\n' >&2
fi
