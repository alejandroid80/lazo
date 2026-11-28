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
