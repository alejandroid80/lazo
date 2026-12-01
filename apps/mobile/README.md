# Lazo para Android

La app móvil empareja con Lazo desktop mediante QR, permite escoger los álbumes
de fotos y vídeos y mantiene una cola de transferencia. La sincronización no
borra los originales; el borrado de medios sincronizados requiere una acción
manual.

## Desarrollo

Requiere Flutter, Dart, Android SDK y un dispositivo o emulador Android.

```sh
flutter pub get
flutter test
flutter run -d <dispositivo-android>
```

El móvil y el ordenador deben estar en la misma red local. Inicia Lazo desktop
y escanea su QR desde la pantalla de emparejamiento.

## Actualizaciones

En el menú **⋮ → Actualizaciones** puedes comparar la versión instalada con la
última release de GitHub. Si hay una versión nueva, Lazo descarga el APK
(`lazo-android-<versión>.apk`), comprueba su SHA-256 si la release publica
`SHA256SUMS.txt` y abre el instalador del sistema. Android pedirá permiso para
instalar aplicaciones desde Lazo la primera vez. El APK debe estar firmado con
la misma clave que el instalado; si cambia la firma, es necesario desinstalar y
volver a instalar Lazo una vez.
