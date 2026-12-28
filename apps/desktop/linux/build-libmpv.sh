#!/usr/bin/env bash
# Compila una libmpv autónoma para incluirla en el paquete de Linux.
#
# FFmpeg y libass van enlazados dentro, así que solo depende de bibliotecas
# presentes en cualquier escritorio con GTK 3 (fontconfig, PulseAudio, ALSA...).
# FFmpeg y mpv se compilan en su variante LGPL.
#
# Uso: build-libmpv.sh <directorio de salida>
# LAZO_LIBMPV_SOURCES puede apuntar a una carpeta con los fuentes descargados.
set -euo pipefail

[ "$#" -eq 1 ] || { echo "Uso: $0 <directorio de salida>" >&2; exit 2; }
mkdir -p "$1"
out=$(cd "$1" && pwd)

ffmpeg=ffmpeg-6.1.7
libass=libass-0.17.3
mpv=mpv-0.36.0

sources=${LAZO_LIBMPV_SOURCES:-}
work=$(mktemp -d "${TMPDIR:-/tmp}/lazo-libmpv.XXXXXX")
trap 'rm -rf "$work"' EXIT
prefix="$work/prefix"
jobs=$(nproc)

fetch() { # url fichero sha256
  if [ -n "$sources" ]; then
    cp "$sources/$2" "$work/$2"
  else
    curl -fsSL --retry 3 -o "$work/$2" "$1"
  fi
  echo "$3  $work/$2" | sha256sum -c -
  tar -C "$work" -xf "$work/$2"
}

fetch "https://ffmpeg.org/releases/$ffmpeg.tar.xz" "$ffmpeg.tar.xz" \
  bda602e66efa78163a8c6d3280b984f75e680d6fe4d521761fa8d72c816e2e08
fetch "https://github.com/libass/libass/releases/download/${libass#libass-}/$libass.tar.xz" \
  "$libass.tar.xz" eae425da50f0015c21f7b3a9c7262a910f0218af469e22e2931462fed3c50959
fetch "https://github.com/mpv-player/mpv/archive/refs/tags/v${mpv#mpv-}.tar.gz" \
  "$mpv.tar.gz" 29abc44f8ebee013bb2f9fe14d80b30db19b534c679056e4851ceadf5a5e8bf6

export PKG_CONFIG_PATH="$prefix/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

cd "$work/$ffmpeg"
./configure --prefix="$prefix" --libdir="$prefix/lib" \
  --enable-static --disable-shared --enable-pic \
  --disable-autodetect --enable-zlib \
  --disable-programs --disable-doc --disable-avdevice --disable-network \
  --disable-encoders --disable-muxers --disable-debug
make -j"$jobs" >/dev/null
make install >/dev/null

cd "$work/$libass"
./configure --prefix="$prefix" --libdir="$prefix/lib" \
  --enable-static --disable-shared --with-pic --disable-libunibreak
make -j"$jobs" >/dev/null
make install >/dev/null

# Al ser estáticas, sus dependencias privadas también hacen falta al enlazar.
# Se declaran como públicas para que el resto (fontconfig, PulseAudio...) siga
# enlazándose de forma dinámica.
for pc in "$prefix"/lib/pkgconfig/*.pc; do
  awk '
    /^Requires(\.private)?:/ { sub(/^[^:]*:/, ""); if ($0 ~ /[^ ]/) req = req (req ? ", " : "") $0; next }
    /^Libs(\.private)?:/ { sub(/^[^:]*:/, ""); libs = libs " " $0; next }
    { print }
    END { print "Requires: " req; print "Libs: " libs }
  ' "$pc" > "$pc.tmp"
  mv "$pc.tmp" "$pc"
done

# --exclude-libs y -Bsymbolic evitan choques con otra FFmpeg del sistema.
cd "$work/$mpv"
meson setup build --prefix="$prefix" --libdir=lib --buildtype=release \
  --auto-features=disabled \
  -Dlibmpv=true -Dcplayer=false -Dgpl=false -Dplain-gl=enabled -Dgl=enabled \
  -Dpulse=enabled -Dalsa=enabled -Dzlib=enabled \
  -Dlua=disabled \
  -Dc_link_args='-Wl,-Bsymbolic -Wl,--exclude-libs,ALL -static-libgcc'
ninja -C build
install -Dm755 "$(readlink -f build/libmpv.so.2)" "$out/libmpv.so.2"
strip --strip-unneeded "$out/libmpv.so.2"

echo "libmpv lista en $out/libmpv.so.2"
ls -l "$out/libmpv.so.2"

# Cualquier otra dependencia impediría arrancar Lazo en sistemas sin ella.
allowed='lib(c|m|z|asound|pulse|fontconfig|freetype|fribidi|harfbuzz)\.so\.[0-9]+'
needed=$(readelf -d "$out/libmpv.so.2" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
echo "$needed"
if unexpected=$(grep -vxE "$allowed" <<< "$needed"); then
  echo "Dependencias no previstas: $unexpected" >&2
  rm "$out/libmpv.so.2"
  exit 1
fi
