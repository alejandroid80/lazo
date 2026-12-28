# Lazo para escritorio

Lazo desktop recibe fotos y vídeos de la app Android por la red local. Incluye
la biblioteca de medios, álbumes, favoritos, búsqueda y la pantalla que
empareja el móvil mediante QR.

La aplicación de escritorio está configurada para Linux y Windows. Requiere
Flutter y Dart. Para compilar en Linux, instala también las dependencias de
escritorio de Flutter y los encabezados de libmpv (`libmpv-dev` en
Debian/Ubuntu, `mpv-devel` en Fedora).
Para mostrar miniaturas de vídeos, también requiere FFmpeg disponible como
`ffmpeg` en el `PATH`.
Al ejecutar en desarrollo se usa la `libmpv` del sistema. El paquete instalable
incluye la suya, que compila `linux/build-libmpv.sh` (necesita `nasm`, `meson`,
`patchelf` y los encabezados de fontconfig, FriBidi, HarfBuzz, PulseAudio y
ALSA).

```sh
flutter pub get
flutter test
flutter run -d linux
```

Para compilar Windows desde una máquina Windows con Visual Studio 2022:

```powershell
cd apps/desktop
flutter pub get
flutter test
flutter build windows --release
```

El ejecutable y sus DLLs quedan en
`build/windows/x64/runner/Release/`. El workflow de GitHub Actions genera
además un `.zip` descargable para Windows x64.

Para generar un paquete Linux x64 instalable:

```sh
FLUTTER_BIN=/ruta/a/flutter apps/desktop/linux/package.sh
```

El `.tar.gz` se crea en `build/linux/x64/release/`. Extrae el archivo y ejecuta
`apps/desktop/linux/install.sh` desde la carpeta extraída. Instala Lazo en
`~/.local/opt/lazo` y crea el acceso de escritorio para el usuario actual.
Requiere GTK 3 y `libpulse`; FFmpeg es necesario para las miniaturas de vídeo.

Mantén el ordenador y el móvil en la misma red local durante la transferencia.
El protocolo actual usa HTTP sin TLS, así que debe utilizarse en una red de
confianza.

## Actualizaciones

La app de escritorio comprueba la última release de GitHub al arrancar y desde
**Ajustes → Actualizaciones**. Para que una release sea instalable debe incluir
`lazo-linux-x64-<versión>-<build>.tar.gz` (Linux) o `lazo-windows-x64.zip`
(Windows), además del `SHA256SUMS.txt` opcional. En Linux el actualizador
extrae el paquete, espera a que Lazo se cierre, ejecuta el `install.sh` incluido
y vuelve a abrir la app. En Windows espera al cierre, extrae el ZIP sobre la
carpeta del ejecutable y lo relanza.
