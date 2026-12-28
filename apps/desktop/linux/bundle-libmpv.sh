#!/bin/sh
# Copia libmpv en un bundle de Flutter y hace que el plugin de vídeo la
# encuentre junto a él, sin depender de la del sistema.
#
# Uso: bundle-libmpv.sh <libmpv.so.2> <directorio del bundle>
set -eu
library=$1
bundle=$2
install -Dm755 "$library" "$bundle/lib/libmpv.so.2"
patchelf --set-rpath '$ORIGIN' "$bundle/lib/libmedia_kit_video_plugin.so"
