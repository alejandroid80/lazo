# Lazo para escritorio

Lazo desktop recibe fotos y vídeos de la app Android por la red local. Incluye
la biblioteca de medios, álbumes, favoritos, búsqueda y la pantalla que
empareja el móvil mediante QR.

La aplicación de escritorio está configurada para Linux y Windows. Requiere
Flutter y Dart; en Linux también requiere las dependencias de escritorio de
Flutter para Linux.
Para mostrar miniaturas de vídeos, también requiere FFmpeg disponible como
`ffmpeg` en el `PATH`.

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
Requiere GTK 3; FFmpeg es necesario para las miniaturas de vídeo.

Mantén el ordenador y el móvil en la misma red local durante la transferencia.
El protocolo actual usa HTTP sin TLS, así que debe utilizarse en una red de
confianza.
