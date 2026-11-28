# Lazo

![Lazo — sincronización local de fotos](lazo.jpeg)

Lazo sincroniza fotos y vídeos seleccionados de un móvil Android con un
ordenador a través de la misma red local. El emparejamiento se realiza con un
código QR y la transferencia no usa un servicio en la nube. Los originales
permanecen en el móvil salvo que la persona elija borrarlos explícitamente.

## Aplicaciones

- `apps/mobile/`: aplicación Android para emparejar el ordenador, seleccionar
  carpetas y gestionar la cola de sincronización.
- `apps/desktop/`: aplicación de escritorio que recibe y organiza los medios;
  está configurada para Linux.
- `packages/core/`: modelos y protocolo compartidos.

## Puesta en marcha

1. Conecta el móvil y el ordenador a la misma red local.
2. Inicia la aplicación desktop y muestra su QR de emparejamiento.
3. En Android, escanea el QR, selecciona las carpetas y revisa la cola.

Para desarrollo se necesita Flutter y Dart. Android también requiere el
toolchain de Android; el destino desktop configurado en este repositorio es
Linux.

```sh
cd apps/desktop
flutter pub get
flutter run -d linux
```

En otra terminal, inicia la app Android con un dispositivo conectado:

```sh
cd apps/mobile
flutter pub get
flutter run -d <dispositivo-android>
```

## Privacidad y red

Las transferencias se realizan directamente entre los dispositivos por la red
local, sin nube. El protocolo actual usa HTTP sin TLS; utiliza una red local de
confianza.

## Pruebas

Ejecuta `flutter test` desde `apps/mobile/`, `apps/desktop/` o `packages/core/`.
