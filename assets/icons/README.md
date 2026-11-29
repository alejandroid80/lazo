# Icono de Lazo — Drácula

Icono minimalista derivado de `lazo.jpeg`. Se conserva únicamente el concepto
del lazo (cinta con dos bucles, nudo y dos colas); se eliminan las miniaturas de
fotos, el texto y el resto de elementos decorativos del original.

## Paleta

| Elemento | Color | Dracula |
| --- | --- | --- |
| Fondo | `#282A36` | Background |
| Cinta | `#BD93F9` | Purple |
| Nudo | `#FF79C6` | Pink |

Sin degradados, sombras ni texturas. Pensado para leerse a 16 px.

## Archivos

```
lazo-icon.svg                     Icono maestro con fondo redondeado (web/Linux)
lazo-symbol.svg                   Solo el símbolo, fondo transparente
android/
  lazo-icon-foreground.svg        Capa foreground adaptive (108 dp)
  lazo-icon-background.svg        Capa background adaptive (108 dp)
  lazo-{48,72,96,144,192}.png     Icono legacy por densidad
  lazo-foreground-{108..432}.png  Foreground adaptive por densidad
  lazo-background-{108..432}.png  Background adaptive por densidad
linux/
  lazo-{16..512}.png              Iconos PNG con esquinas transparentes
windows/
  lazo.ico                        Icono Windows multi-resolución
```

## Android

Los PNG ya están instalados en `apps/mobile/android/app/src/main/res/`:

- `mipmap-*/ic_launcher.png` (icono legacy).
- `drawable-*/ic_launcher_foreground.png` y `ic_launcher_background.png`.
- `mipmap-anydpi-v26/ic_launcher.xml` (adaptive icon).

El `AndroidManifest.xml` ya apunta a `@mipmap/ic_launcher`, así que no hace
falta cambiarlo.

## Linux

El bundle Linux incluye `lazo-256.png` y la ventana GTK lo utiliza como icono.
Después de compilar la app, instala el bundle en `~/.local/opt/lazo`, los
tamaños del tema Hicolor y un acceso directo de usuario:

```bash
apps/desktop/linux/install.sh
```

El script detecta el bundle de release o debug en `apps/desktop/build/linux`
o acepta directamente la ruta del bundle:

```bash
apps/desktop/linux/install.sh apps/desktop/build/linux/x64/release/bundle
```

El acceso directo usa `Icon=lazo` y los PNG de Hicolor instalados por el
script.

## Windows

`apps/desktop/windows/runner/resources/app_icon.ico` contiene el mismo icono
para el ejecutable Windows. Se genera desde el PNG de 256 px:

```sh
magick assets/icons/linux/lazo-256.png \
  -define icon:auto-resize=256,128,64,48,32,16 \
  apps/desktop/windows/runner/resources/app_icon.ico
```

## Regenerar los PNG

Los PNG se generan desde los SVG con `librsvg` + `cairo` (no con ImageMagick,
que rasteriza el fondo blanco). Desde esta carpeta:

```sh
python3 render_png.py
```
