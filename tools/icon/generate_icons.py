#!/usr/bin/env python3
"""Draws the game's icon as SVG files.

Uses only the Python standard library. Run from the repository root:

    python3 tools/icon/generate_icons.py
    godot --headless --path . --script tools/icon/render_icons.gd

The first command writes the SVG sources; the second rasterizes them into the
PNG files that the boot splash and the Android launcher need.

The icon is the game's letter wheel: a ring of letter tiles, one of them
picked (gold), around a gold disc with a stroked "S" and a white timer arc.
Everything is plain shapes (no fonts), so it renders the same everywhere.

Outputs:
    icon.svg                                    project icon (window, favicon)
    assets/icon/splash.svg                      boot splash / web loading screen
    assets/icon/android_foreground.svg          adaptive icon, foreground layer
    assets/icon/android_background.svg          adaptive icon, background layer
    assets/icon/android_monochrome.svg          adaptive icon, themed (Android 13+)
    assets/logo.tres                            main menu logo (DPITexture, no import)
"""

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ICON_DIR = ROOT / "assets" / "icon"

# Colors from the game's theme (assets/theme/main_theme.tres).
NAVY = "#16213e"
NAVY_LIGHT = "#2a4478"
GOLD = "#f9c74f"
WHITE = "#ffffff"

LETTER_COUNT = 26
PICKED_TILE = 3  # Index of the gold tile, counted clockwise from the top.
TIMER_FRACTION = 0.7  # How much of the timer arc is left.


def fmt(value):
    return f"{value:.2f}".rstrip("0").rstrip(".")


def svg(width, height, body, view_box=None):
    view_box = view_box or f"0 0 {width} {height}"
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="{view_box}">\n{body}</svg>\n'
    )


def background_gradient(gradient_id):
    return (
        f'  <defs>\n'
        f'    <linearGradient id="{gradient_id}" x1="0" y1="0" x2="0" y2="1">\n'
        f'      <stop offset="0" stop-color="{NAVY_LIGHT}"/>\n'
        f'      <stop offset="1" stop-color="{NAVY}"/>\n'
        f'    </linearGradient>\n'
        f'  </defs>\n'
    )


def letter_ring(cx, cy, radius, tile_radius, color=WHITE, opacity=0.35, picked=GOLD):
    """The letter tiles around the wheel, as circles."""
    parts = []
    for i in range(LETTER_COUNT):
        angle = -math.pi / 2 + i * 2 * math.pi / LETTER_COUNT
        x = cx + radius * math.cos(angle)
        y = cy + radius * math.sin(angle)
        if i == PICKED_TILE and picked:
            fill = f'fill="{picked}"'
            r = tile_radius * 1.3
        else:
            fill = f'fill="{color}" fill-opacity="{opacity}"'
            r = tile_radius
        parts.append(f'  <circle cx="{fmt(x)}" cy="{fmt(y)}" r="{fmt(r)}" {fill}/>\n')
    return "".join(parts)


def timer_arc(cx, cy, radius, width, color=WHITE):
    """The time left, as an arc that starts at the top and runs clockwise."""
    end = -math.pi / 2 + TIMER_FRACTION * 2 * math.pi
    x0, y0 = cx, cy - radius
    x1 = cx + radius * math.cos(end)
    y1 = cy + radius * math.sin(end)
    large = 1 if TIMER_FRACTION > 0.5 else 0
    return (
        f'  <path d="M {fmt(x0)} {fmt(y0)} A {fmt(radius)} {fmt(radius)} 0 {large} 1 '
        f'{fmt(x1)} {fmt(y1)}" fill="none" stroke="{color}" stroke-width="{fmt(width)}" '
        f'stroke-linecap="round"/>\n'
    )


def letter_s(cx, cy, size, color):
    """A geometric "S": two stacked arcs with round ends, `size` tall."""
    stroke = size * 0.17
    r = (size - stroke) / 4
    top = (cx, cy - r)
    bottom = (cx, cy + r)
    start = math.radians(-28)
    end = math.radians(152)
    x0 = top[0] + r * math.cos(start)
    y0 = top[1] + r * math.sin(start)
    x1 = bottom[0] + r * math.cos(end)
    y1 = bottom[1] + r * math.sin(end)
    return (
        f'  <path d="M {fmt(x0)} {fmt(y0)} '
        f'A {fmt(r)} {fmt(r)} 0 1 0 {fmt(cx)} {fmt(cy)} '
        f'A {fmt(r)} {fmt(r)} 0 1 1 {fmt(x1)} {fmt(y1)}" '
        f'fill="none" stroke="{color}" stroke-width="{fmt(stroke)}" '
        f'stroke-linecap="round" stroke-linejoin="round"/>\n'
    )


def emblem(cx, cy, scale, ring=True):
    """The wheel, sized for a 512 px square when `scale` is 1."""
    body = ""
    if ring:
        body += letter_ring(cx, cy, 196 * scale, 12 * scale)
    body += timer_arc(cx, cy, 154 * scale, 14 * scale)
    body += f'  <circle cx="{fmt(cx)}" cy="{fmt(cy)}" r="{fmt(126 * scale)}" fill="{GOLD}"/>\n'
    body += letter_s(cx, cy, 170 * scale, NAVY)
    return body


def app_icon():
    body = background_gradient("bg")
    body += '  <rect width="512" height="512" rx="112" fill="url(#bg)"/>\n'
    body += emblem(256, 256, 1)
    return svg(512, 512, body)


def logo():
    # The emblem alone (no background tile), for the main menu.
    size = 432
    return svg(size, size, emblem(size / 2, size / 2, 1))


def dpi_texture(svg_source):
    """A Godot DPITexture resource holding the SVG, so it needs no import step."""
    escaped = svg_source.strip().replace("\\", "\\\\").replace('"', '\\"').replace("\n", "")
    return f'[gd_resource type="DPITexture" format=3]\n\n[resource]\n_source = "{escaped}"\n'


def splash():
    # Portrait, like the game; the emblem sits slightly above the middle.
    # IntroTransition (scripts/ui/intro_transition.gd) relies on this layout.
    width, height = 720, 1280
    body = f'  <rect width="{width}" height="{height}" fill="{NAVY}"/>\n'
    body += emblem(width / 2, height * 0.45, 0.9)
    return svg(width, height, body)


# Adaptive icons are 108 dp squares; launchers show the middle 72 dp through a
# mask (a circle, a squircle...) and keep the middle 66 dp safe. On the 432 px
# canvas that is a 144 px visible radius, so the emblem is scaled to fit it.
ADAPTIVE_SIZE = 432
ADAPTIVE_SCALE = 0.66


def android_foreground():
    c = ADAPTIVE_SIZE / 2
    body = timer_arc(c, c, 154 * ADAPTIVE_SCALE, 14 * ADAPTIVE_SCALE)
    body += f'  <circle cx="{fmt(c)}" cy="{fmt(c)}" r="{fmt(126 * ADAPTIVE_SCALE)}" fill="{GOLD}"/>\n'
    body += letter_s(c, c, 170 * ADAPTIVE_SCALE, NAVY)
    return svg(ADAPTIVE_SIZE, ADAPTIVE_SIZE, body)


def android_background():
    # The letter ring sits on the background layer, so the launcher's
    # parallax effect moves the disc over it.
    c = ADAPTIVE_SIZE / 2
    body = background_gradient("bg")
    body += f'  <rect width="{ADAPTIVE_SIZE}" height="{ADAPTIVE_SIZE}" fill="url(#bg)"/>\n'
    body += letter_ring(c, c, 196 * ADAPTIVE_SCALE, 12 * ADAPTIVE_SCALE)
    return svg(ADAPTIVE_SIZE, ADAPTIVE_SIZE, body)


def android_monochrome():
    # Android 13+ tints this layer with the user's theme; only alpha counts.
    c = ADAPTIVE_SIZE / 2
    body = timer_arc(c, c, 154 * ADAPTIVE_SCALE, 14 * ADAPTIVE_SCALE, WHITE)
    body += letter_s(c, c, 190 * ADAPTIVE_SCALE, WHITE)
    return svg(ADAPTIVE_SIZE, ADAPTIVE_SIZE, body)


def main():
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    outputs = {
        ROOT / "icon.svg": app_icon(),
        ICON_DIR / "splash.svg": splash(),
        ICON_DIR / "android_foreground.svg": android_foreground(),
        ICON_DIR / "android_background.svg": android_background(),
        ICON_DIR / "android_monochrome.svg": android_monochrome(),
        ROOT / "assets" / "logo.tres": dpi_texture(logo()),
    }
    for path, content in outputs.items():
        path.write_text(content)
        print(f"wrote {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
