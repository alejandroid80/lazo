# Lazo

<p align="center">
  <img src="assets/icons/lazo-icon.svg" alt="Logo de Lazo" width="160">
</p>

<p align="center">
  Sincroniza las fotos y los vídeos de tu Android con tu ordenador, directamente
  por la red local y sin subirlos a la nube.
</p>

Lazo es una aplicación para copiar y organizar fotos y vídeos entre un móvil
Android y un ordenador Linux o Windows. El móvil y el ordenador se emparejan
escaneando un código QR; después, la app móvil mantiene una cola de los
elementos seleccionados y el escritorio los recibe y organiza en una biblioteca
local.

La transferencia no elimina los originales del teléfono. Puedes elegir qué
carpetas o álbumes incluir, ver qué elementos están pendientes o ya se han
sincronizado y borrar elementos del móvil únicamente mediante una acción
explícita.

## Funciones

- **Emparejamiento con QR:** configura la conexión local entre Android y el
  ordenador sin introducir manualmente direcciones ni tokens.
- **Sincronización directa:** transfiere los archivos por la misma red local,
  sin cuentas ni almacenamiento en la nube.
- **Selección y cola:** escoge los álbumes que quieres sincronizar y consulta
  el estado de cada elemento pendiente.
- **Reanudación de transferencias:** los archivos se envían por fragmentos;
  las subidas incompletas pueden reanudarse y las sesiones con fragmentos
  ausentes se reinician de forma recuperable.
- **Biblioteca de escritorio:** consulta, busca, ordena y organiza el contenido
  recibido con álbumes y favoritos; la galería incluye miniaturas de fotos y
  vídeos.
- **Control de borrado:** los originales permanecen en el móvil. La limpieza de
  medios sincronizados requiere confirmación y una acción manual.
- **Reporte de errores:** desde Android puedes preparar un issue de GitHub con
  una descripción y las versiones de la app y del sistema. El reporte se abre
  para que lo revises y lo envíes; no se incluyen fotos, rutas, datos de
  emparejamiento ni registros.
- **Actualizaciones desde GitHub:** Lazo compara su versión con la última
  release publicada al abrirse y desde Ajustes. Si hay una versión nueva,
  descarga el instalador oficial y lo aplica: el APK en Android, el paquete de
  Linux o el ZIP de Windows. La descarga se verifica con `SHA256SUMS.txt`
  cuando la release lo incluye.
- **Linux y Windows:** la aplicación de escritorio está disponible para ambas
  plataformas.

## Descargas

Consulta la sección [Releases](https://github.com/alejandroid80/lazo/releases)
para descargar la versión más reciente:

| Plataforma | Descarga | Instalación |
|---|---|---|
| Windows x64 | [Lazo para Windows](https://github.com/alejandroid80/lazo/releases/download/v1.0.7/lazo-windows-x64.zip) | Extrae el ZIP y ejecuta `lazo_desktop.exe`. Puede ser necesario instalar el [Microsoft Visual C++ Redistributable](https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist). |
| Linux x64 | [Paquete de Lazo para Linux](https://github.com/alejandroid80/lazo/releases/download/v1.0.7/lazo-linux-x64-1.0.7-1.tar.gz) | Extrae el `.tar.gz` y ejecuta `./apps/desktop/linux/install.sh`. Después, abre Lazo desde el menú de aplicaciones. Requiere GTK 3; FFmpeg habilita las miniaturas de vídeo. |
| Android | [APK de Lazo](https://github.com/alejandroid80/lazo/releases/latest/download/lazo-android-1.0.7.apk) | Descarga e instala el APK. Android puede pedir permiso para instalar aplicaciones desde esa fuente. |

## Primeros pasos

1. Instala y abre Lazo en Linux o Windows.
2. En el escritorio, abre la pantalla de emparejamiento para mostrar el código
   QR.
3. Instala Lazo en Android y escanea el código QR.
4. Selecciona los álbumes o carpetas que quieras sincronizar.
5. Mantén ambos dispositivos en la misma red local y pulsa sincronizar.

## Actualizar Lazo

Lazo consulta la última release del repositorio al arrancar y muestra un aviso
si hay una versión más reciente. También puedes comprobarlo manualmente:

- **Escritorio:** abre **Ajustes → Actualizaciones**. La app descarga el
  instalador, lo aplica y se reinicia. En Linux se ejecuta el `install.sh`
  incluido en el paquete; en Windows el ZIP se extrae sobre la carpeta actual
  cuando Lazo se cierra.
- **Android:** abre el menú **⋮ → Actualizaciones**. Se descarga el APK y se
  abre el instalador del sistema. Android pedirá permiso para instalar apps
  desde Lazo la primera vez.

Para que la actualización funcione, cada release debe incluir los assets con
estos nombres:

| Plataforma | Asset |
|---|---|
| Android | `lazo-android-<versión>.apk` |
| Linux x64 | `lazo-linux-x64-<versión>-<build>.tar.gz` |
| Windows x64 | `lazo-windows-x64.zip` |

Opcionalmente, `SHA256SUMS.txt` con el formato `hash  nombre-del-asset`; si
está presente, la app comprueba la integridad de la descarga antes de instalar.
En Android, el APK nuevo debe estar firmado con la misma clave que el
instalado; si cambia la firma, Android rechazará la actualización y habrá que
desinstalar y volver a instalar Lazo una vez. Desde la 1.0.4 todas las releases
usan la misma clave; las versiones anteriores requieren esa reinstalación.

## Privacidad y seguridad de red

Los archivos se transfieren directamente entre el móvil y el ordenador. Lazo no
usa un servicio en la nube para sincronizarlos. El protocolo actual utiliza
HTTP sin TLS: usa Lazo únicamente en una red local de confianza. Evita redes
públicas o compartidas.

## Desarrollo

El proyecto está organizado como un monorepo Flutter:

- `apps/mobile/`: cliente Android; emparejamiento, selección de medios, cola y
  transferencias.
- `apps/desktop/`: aplicación Linux/Windows; servidor local, emparejamiento y
  biblioteca de medios recibidos.
- `packages/core/`: modelos y protocolo compartidos entre las aplicaciones.

Se necesita Flutter y Dart. Para Android, instala también Android SDK y conecta
un dispositivo o inicia un emulador. Para ejecutar la aplicación de escritorio
en Linux, instala las dependencias de escritorio de Flutter y GTK 3.

```sh
cd apps/desktop
flutter pub get
flutter test
flutter run -d linux
```

En otra terminal, inicia la app Android:

```sh
cd apps/mobile
flutter pub get
flutter test
flutter run -d <dispositivo-android>
```

Para compilar la aplicación de escritorio para Windows se requiere Windows y
Visual Studio 2022 con las herramientas de C++. El workflow de GitHub Actions
genera el paquete Windows x64.

## Pruebas

Ejecuta `flutter test` desde `apps/mobile/`, `apps/desktop/` o
`packages/core/` para probar cada paquete.
