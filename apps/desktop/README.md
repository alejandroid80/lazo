# Lazo para escritorio

Lazo desktop recibe fotos y vídeos de la app Android por la red local. Incluye
la biblioteca de medios, álbumes, favoritos, búsqueda y la pantalla que
empareja el móvil mediante QR.

La aplicación de escritorio está configurada para Linux. Requiere
Flutter, Dart y las dependencias de escritorio de Flutter para Linux.

```sh
flutter pub get
flutter test
flutter run -d linux
```

Mantén el ordenador y el móvil en la misma red local durante la transferencia.
El protocolo actual usa HTTP sin TLS, así que debe utilizarse en una red de
confianza.
