#!/usr/bin/env python3
"""Render the Lazo SVG icons to PNG at every Android/Linux size.

Requires pycairo and the GTK Rsvg bindings (librsvg). ImageMagick is not
suitable here: its SVG rasterizer paints a white background instead of
respecting transparency.
"""

from pathlib import Path

import cairo
import gi

gi.require_version("Rsvg", "2.0")
from gi.repository import Rsvg

BASE = Path(__file__).resolve().parent


def render(svg_path: Path, out_path: Path, size: int, solid: bool = False) -> None:
    handle = Rsvg.Handle.new_from_file(str(svg_path))
    dims = handle.get_dimensions()
    scale = size / dims.width
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    cr = cairo.Context(surface)
    if solid:
        cr.set_source_rgb(40 / 255, 42 / 255, 54 / 255)  # #282A36
        cr.paint()
    cr.scale(scale, scale)
    cr.translate((size / scale - dims.width) / 2, (size / scale - dims.height) / 2)
    handle.render_cairo(cr)
    surface.write_to_png(str(out_path))


def main() -> None:
    for size in (16, 22, 24, 32, 48, 64, 128, 256, 512):
        render(BASE / "lazo-icon.svg", BASE / "linux" / f"lazo-{size}.png", size)

    for size in (48, 72, 96, 144, 192):
        render(
            BASE / "lazo-icon.svg",
            BASE / "android" / f"lazo-{size}.png",
            size,
            solid=True,
        )

    for size in (108, 162, 216, 324, 432):
        render(
            BASE / "android" / "lazo-icon-foreground.svg",
            BASE / "android" / f"lazo-foreground-{size}.png",
            size,
        )
        render(
            BASE / "android" / "lazo-icon-background.svg",
            BASE / "android" / f"lazo-background-{size}.png",
            size,
        )


if __name__ == "__main__":
    main()
