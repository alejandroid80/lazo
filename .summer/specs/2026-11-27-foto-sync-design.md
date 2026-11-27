# Especificación de diseño: FotoSync

- **Fecha**: 2026-11-27
- **Estado**: aprobado por el usuario, pendiente de plan de implementación
- **Proyecto**: `foto-sync`

## 1. Contexto y objetivo

El usuario quiere sincronizar las fotos (y vídeos) de su móvil Android con su ordenador Linux sin depender de la nube, y organizarlas en una galería de escritorio con álbumes, favoritos y búsqueda.

Decisiones confirmadas con el usuario:

| Decisión | Elección |
| --- | --- |
| Transporte | WiFi local, móvil y PC en la misma red, sin servidor externo ni nube |
| Galería | Solo en el ordenador; el móvil es únicamente remitente |
| Tecnología | Flutter, una sola base de código para Linux y Android |
| Funciones v1 | Subida automática, álbumes manuales, vídeos, deduplicación, favoritos y búsqueda |
| Motor de sincronización | Servidor HTTP embebido en el PC con descubrimiento mDNS y emparejamiento por QR; IP manual como reserva |

## 2. Objetivos no funcionales

- **Privacidad**: las imágenes nunca salen de la red local. Sin servicios de terceros.
- **Fiabilidad**: una subida interrumpida se reanuda; un archivo ya subido no se sube dos veces.
- **Uso offline**: sin conexión con el PC, el móvil encola los archivos y reintenta después.
- **Portabilidad**: la biblioteca del PC es una carpeta normal con archivos con nombre estable, legible sin la app.

## 3. Fuera de alcance de la v1

- Edición de imágenes (rotar, recortar, filtros).
- Reconocimiento facial, detección de escenas o geolocalización.
- Sincronización en la nube o acceso desde internet.
- Sincronizar álbumes/favoritos de vuelta al móvil (la sincronización es unidireccional).
- Varios ordenadores o varios móviles simultáneos: la v1 admite exactamente un ordenador y un móvil emparejados.
- Cifrado de los archivos almacenados y TLS (se evalúan para una v2).

## 4. Arquitectura

Mono-repo con tres paquetes Flutter/Dart:

```
foto-sync/
  packages/core/     # compartido por ambas apps
  apps/desktop/      # Flutter Linux
  apps/mobile/       # Flutter Android
```

### 4.1 `packages/core`

Responsabilidad: contratos compartidos, sin UI y sin dependencias de plataforma.

- Modelos: `MediaItem`, `Album`, `PendingUpload`, `DeviceInfo`.
- DTOs del protocolo HTTP con serialización JSON.
- Utilidades: `Sha256Helper`, `PathLayout`, constantes del protocolo (`PROTOCOL_VERSION`, `CHUNK_SIZE`).
- No depende de `dart:io` en las capas que se compartan con tests puros, salvo en las utilidades de archivos explícitamente marcadas.

### 4.2 `apps/desktop`

Responsabilidad: galería, biblioteca en disco y extremo servidor de la sincronización.

| Componente | Responsabilidad | Depende de |
| --- | --- | --- |
| `GalleryScreen` | Rejilla de miniaturas, filtros por álbum/favorito, búsqueda | `MediaRepository`, `ThumbnailCache` |
| `AlbumScreen` | Crear/renombrar/borrar álbumes, añadir y quitar fotos | `AlbumRepository` |
| `SyncServer` | Servidor HTTP `shelf`, validación de token, endpoints de subida | `UploadManager`, `MediaRepository` |
| `DiscoveryService` | Publica `_fotosync._tcp` por mDNS con IP, puerto y nombre | `SyncServer` |
| `PairingDialog` | Muestra el QR con `fotosync://pair?h=...&p=...&t=...` | `DiscoveryService` |
| `UploadManager` | Sesiones de subida por `uploadId`, ensamblado de chunks, verificación de hash | `PathLayout`, `MediaRepository` |
| `MediaRepository` | Acceso a SQLite: indexar, consultar, favoritos, búsqueda | `database.dart` (drift) |
| `AlbumRepository` | Operaciones CRUD de álbumes y pertenencia | `database.dart` (drift) |
| `ThumbnailCache` | Genera miniaturas reales de imágenes (paquete `image`) y una miniatura marcador para vídeos; la extracción del primer frame de vídeo queda para v2 | `MediaRepository` |

### 4.3 `apps/mobile`

Responsabilidad: detectar medios nuevos, calcular hash y subirlos encolados.

| Componente | Responsabilidad | Depende de |
| --- | --- | --- |
| `PairingScreen` | Escanea el QR, guarda host, puerto y token; permite introducir IP a mano | `mobile_scanner`, `core` |
| `MediaObserver` | Consulta MediaStore periódicamente buscando fotos/vídeos nuevos | `photo_manager` |
| `ForegroundSyncService` | Mantiene el proceso vivo y dispara el observador cada 60 s | `flutter_foreground_task` |
| `UploadQueue` | Persiste la cola de subida en SQLite local con estados y reintentos | `drift` |
| `Hasher` | Calcula SHA-256 del archivo antes de consultar al PC | `core` |
| `SyncClient` | Llama a los endpoints HTTP con el token y sube por chunks | `core` |
| `SyncStatusScreen` | Muestra cola, progreso, errores y botón «sincronizar ahora» | `UploadQueue`, `SyncClient` |

Limitación conocida de Android: las restricciones de ejecución en segundo plano hacen que la detección sea periódica (60 s por defecto), no instantánea. El botón manual permite forzarla.

## 5. Protocolo de sincronización

HTTP/1.1 sobre la LAN. Autenticación con `Authorization: Bearer <token>` en todas las peticiones excepto `health`. El token se genera en el PC al emparejar y se comparte en el QR.

| Método y ruta | Cuerpo / parámetros | Respuesta |
| --- | --- | --- |
| `GET /api/health` | — | `{ "app": "fotosync", "version": 1, "deviceName": string }` |
| `POST /api/media/check` | `{ sha256, size, originalName, mime, takenAt }` | `{ status: "exists" }` o `{ status: "needed", uploadId: string }` |
| `POST /api/media/upload/{uploadId}/chunk/{index}` | bytes del chunk (1 MiB salvo el último, que puede ser menor) | `{ received: index, nextExpected: index + 1 }` |
| `POST /api/media/upload/{uploadId}/complete` | — | `{ status: "ok", mediaId: int }` |

Detalles:

- El `uploadId` se genera en el PC y se guarda en la tabla `uploads` junto al hash, tamaño esperado y número de chunks. Es estable: si el móvil reintenta, `check` devuelve el mismo `uploadId` y los chunks ya recibidos se conservan.
- El móvil envía los chunks en orden. El PC rechaza un chunk con un índice mayor que `nextExpected` con `409 Conflict`.
- En `complete`, el PC concatena los chunks, recalcula SHA-256 y lo compara con el declarado. Si no coincide, descarta la sesión y devuelve `422`.
- Tras verificar, mueve el archivo a su ruta definitiva, inserta la fila en `media` y genera la miniatura. La respuesta incluye el `mediaId`.
- Un `sha256` ya indexado devuelve siempre `exists`, sin importar el nombre original.

## 6. Modelo de datos (PC, SQLite con drift)

```sql
media(
  id INTEGER PRIMARY KEY,
  sha256 TEXT NOT NULL UNIQUE,
  original_name TEXT NOT NULL,
  relative_path TEXT NOT NULL,
  mime TEXT NOT NULL,
  size INTEGER NOT NULL,
  width INTEGER,
  height INTEGER,
  duration_ms INTEGER,
  taken_at INTEGER NOT NULL,
  imported_at INTEGER NOT NULL,
  favorite INTEGER NOT NULL DEFAULT 0
)

albums(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  cover_media_id INTEGER REFERENCES media(id)
)

album_media(
  album_id INTEGER NOT NULL REFERENCES albums(id) ON DELETE CASCADE,
  media_id INTEGER NOT NULL REFERENCES media(id) ON DELETE CASCADE,
  added_at INTEGER NOT NULL,
  PRIMARY KEY (album_id, media_id)
)

uploads(
  upload_id TEXT PRIMARY KEY,
  sha256 TEXT NOT NULL,
  expected_size INTEGER NOT NULL,
  original_name TEXT NOT NULL,
  mime TEXT NOT NULL,
  taken_at INTEGER NOT NULL,
  total_chunks INTEGER NOT NULL,
  received_chunks INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
)
```

Índices: `media(taken_at)`, `media(favorite)`, `album_media(media_id)`. La búsqueda por nombre usa `LIKE` sobre `original_name` (sin FTS en v1).

### 6.1 Cola del móvil (SQLite local)

```sql
pending_uploads(
  id INTEGER PRIMARY KEY,
  sha256 TEXT NOT NULL,
  local_uri TEXT NOT NULL,
  original_name TEXT NOT NULL,
  mime TEXT NOT NULL,
  size INTEGER NOT NULL,
  taken_at INTEGER NOT NULL,
  status TEXT NOT NULL,          -- queued | hashing | uploading | done | error
  upload_id TEXT,
  next_chunk INTEGER NOT NULL DEFAULT 0,
  attempts INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  created_at INTEGER NOT NULL
)
```

## 7. Almacenamiento en el PC

Ruta base: `~/SincronizarFotos/` (configurable en ajustes).

```
~/SincronizarFotos/
  media/2026/11/<sha256>.jpg
  media/2026/11/<sha256>.mp4
  thumbs/<sha256>_256.jpg
  incoming/<uploadId>/000000.chunk ...   # se borra al completar
  library.sqlite
```

La extensión del archivo se deriva del `mime`. La carpeta `YYYY/MM` se calcula con `taken_at`, con `imported_at` como reserva si `taken_at` es 0. Los nombres originales se conservan solo como metadato, no en el disco, para garantizar estabilidad y evitar colisiones.

## 8. Manejo de errores y casos límite

| Situación | Comportamiento |
| --- | --- |
| Móvil sin red o PC apagado | La cola persiste; reintento con backoff exponencial (1 s → 5 min, máximo 24 h). |
| Subida interrumpida | Los chunks ya confirmados se conservan en `incoming/<uploadId>/`; el móvil reanuda en `next_chunk`. |
| Mismo hash dos veces | `check` devuelve `exists`; no se transfiere el archivo. |
| Hash no coincide al completar | `422`, sesión descartada, el móvil reintenta desde cero y marca el error. |
| Token inválido | `401`; el móvil vuelve a la pantalla de emparejamiento. |
| Descubrimiento mDNS falla | El usuario introduce host y puerto manualmente; el token sigue viniendo del QR. |
| Vídeo muy grande | Chunks de 1 MiB (el último puede ser menor); sin límite artificial de tamaño en v1. |
| Permiso de fotos denegado en Android | Pantalla explicativa y acceso a ajustes del sistema. |
| Foto borrada del móvil antes de subirse | Se marca como error y se descarta tras 3 reintentos. |

## 9. Seguridad

- El QR contiene host, puerto y un token aleatorio de 32 bytes en base64url.
- El servidor escucha en `0.0.0.0` pero rechaza cualquier petición sin el token correcto.
- `health` no expone el token ni datos de la biblioteca.
- Tráfico HTTP en claro dentro de la LAN: se documenta que la app debe usarse en una WiFi de confianza. TLS y cifrado en reposo quedan para una v2.

## 10. Estrategia de pruebas

- **Unitarias (`core`)**: cálculo de SHA-256, serialización de DTOs, `PathLayout`, decisión de `exists`/`needed`.
- **Unitarias (desktop)**: repositorio de álbumes (crear, renombrar, borrar, añadir, quitar), favoritos, búsqueda por nombre, deduplicación.
- **Integración**: `SyncServer` dentro de `shelf_test` con un cliente simulado que sube una imagen y un vídeo, reanuda una subida cortada, envía un duplicado y un hash inválido.
- **Widget**: galería (rejilla, filtro, búsqueda), pantalla de álbumes, pantalla de estado del móvil.
- **Manual**: dispositivo Android real y escritorio Linux en la misma WiFi; comprobación de emparejamiento, subida automática, reanudación tras cortar el WiFi, y reproducción de vídeos.

## 11. Entorno de desarrollo

Esta máquina no tiene Flutter, Dart, JDK ni Android SDK instalados. Antes de poder compilar o ejecutar pruebas hay que instalar:

- Flutter SDK estable (incluye Dart).
- JDK 17 y Android SDK/platform-tools para el targets de Android.
- Dependencias de Linux para Flutter desktop (clang, cmake, ninja, GTK 3).

La creación del código y de la estructura del proyecto no depende de esa instalación, pero la verificación real sí.

## 12. Hitos de implementación

1. **H1 — Núcleo y servidor**: `packages/core`, esquema SQLite, `SyncServer`, emparejamiento y subida manual desde el móvil con dedup y reanudación.
2. **H2 — Galería**: rejilla, miniaturas, favoritos, búsqueda y álbumes en la app de escritorio.
3. **H3 — Automatización móvil**: `MediaObserver`, servicio en primer plano y cola con reintentos.
4. **H4 — Vídeos y pulido**: miniatura marcador de vídeo, pruebas de integración y verificación manual. La columna `duration_ms` existe en el esquema pero se rellenará en una versión posterior.

Cada hito termina con sus pruebas correspondientes y deja una app ejecutable.

## 13. Criterios de aceptación

- Emparejar el móvil escaneando un QR y también introduciendo la IP a mano.
- Subir automáticamente una foto y un vídeo nuevos sin intervención manual (dentro del intervalo de sondeo).
- Subir la misma foto dos veces no crea un duplicado en la galería.
- Cortar la WiFi a mitad de una subida y restaurarla reanuda sin perder los chunks ya enviados.
- Crear un álbum, añadir fotos, marcar favoritos y buscar por nombre funciona en el escritorio.
- Los archivos resultantes están en `~/SincronizarFotos/` con nombres por hash y se pueden abrir con cualquier visor.
