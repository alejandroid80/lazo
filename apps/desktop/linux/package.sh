#!/bin/sh
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo_root=$(CDPATH= cd -- "$script_dir/../../.." && pwd)
desktop_dir="$repo_root/apps/desktop"
flutter_bin=${FLUTTER_BIN:-$(command -v flutter || true)}

if [ -z "$flutter_bin" ] || [ ! -x "$flutter_bin" ]; then
  printf 'Set FLUTTER_BIN or add flutter to PATH.\n' >&2
  exit 1
fi

cd "$desktop_dir"
"$flutter_bin" build linux --release

version=$(sed -n 's/^version: *//p' pubspec.yaml | head -n 1 | tr '+' '-')
release_dir="$desktop_dir/build/linux/x64/release"
bundle_dir="$release_dir/bundle"
artifact="$release_dir/lazo-linux-x64-$version.tar.gz"
stage=$(mktemp -d "${TMPDIR:-/tmp}/lazo-package.XXXXXX")
trap 'rm -r "$stage"' EXIT

if [ ! -x "$bundle_dir/lazo_desktop" ]; then
  printf 'Linux release bundle was not created: %s\n' "$bundle_dir" >&2
  exit 1
fi

libmpv_dir="$desktop_dir/build/libmpv"
if [ ! -f "$libmpv_dir/libmpv.so.2" ]; then
  "$script_dir/build-libmpv.sh" "$libmpv_dir"
fi
"$script_dir/bundle-libmpv.sh" "$libmpv_dir/libmpv.so.2" "$bundle_dir"

package_root="$stage/lazo-linux-x64"
mkdir -p \
  "$package_root/apps/desktop/build/linux/x64/release" \
  "$package_root/apps/desktop/linux" \
  "$package_root/assets/icons/linux"
cp -a "$bundle_dir" "$package_root/apps/desktop/build/linux/x64/release/"
cp "$script_dir/install.sh" "$package_root/apps/desktop/linux/install.sh"
cp "$repo_root/assets/icons/lazo-icon.svg" "$package_root/assets/icons/"
for size in 16 22 24 32 48 64 128 256 512; do
  cp "$repo_root/assets/icons/linux/lazo-$size.png" \
    "$package_root/assets/icons/linux/"
done
cat > "$package_root/README.txt" <<'EOF'
Lazo para Linux x64

1. Extrae el archivo .tar.gz.
2. Entra en la carpeta lazo-linux-x64 y ejecuta:
   ./apps/desktop/linux/install.sh
3. Abre Lazo desde el menú de aplicaciones.

El instalador configura la aplicación y el icono para el usuario actual.
Requiere GTK 3. FFmpeg debe estar disponible
en PATH para crear miniaturas de vídeos.
EOF
chmod +x "$package_root/apps/desktop/linux/install.sh"

tar -czf "$artifact" -C "$stage" lazo-linux-x64
printf 'Created installable package: %s\n' "$artifact"
