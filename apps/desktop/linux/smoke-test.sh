#!/usr/bin/env bash
# Comprueba que una app instalada arranca y que su servidor responde, con una
# carpeta de usuario temporal para no tocar datos reales.
#
# Uso: smoke-test.sh <ruta a lazo_desktop>
set -euo pipefail
app=$1
port=${LAZO_PORT:-18765}
home=$(mktemp -d "${TMPDIR:-/tmp}/lazo-smoke.XXXXXX")
pid=
cleanup() {
  [ -z "$pid" ] || { kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; }
  rm -rf "$home"
}
trap cleanup EXIT

if ldd "$app" | grep 'not found'; then
  echo "Faltan bibliotecas" >&2
  exit 1
fi

HOME="$home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" \
  XDG_CACHE_HOME="$home/cache" LAZO_PORT="$port" "$app" >"$home/log" 2>&1 &
pid=$!
for _ in $(seq 30); do
  kill -0 "$pid" 2>/dev/null || break
  # Esta respuesta demuestra que la app ha terminado de arrancar.
  if curl -sf "http://127.0.0.1:$port/api/health"; then
    echo "Lazo arranca correctamente"
    exit 0
  fi
  sleep 1
done
echo "Lazo no ha arrancado" >&2
cat "$home/log" >&2
exit 1
