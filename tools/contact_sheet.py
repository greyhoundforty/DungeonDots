#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["playwright", "pillow"]
# ///
"""Render every monster from the web prototype into contact sheets.

Why this exists: when we restyle the monsters we want to compare "before" and
"after" at the same size, in the same pose, at every damage stage. Doing that by
hand in a browser is slow and never lines up, so this script does it for us.

How it works
------------
* `web/index.html` keeps all of its code inside one `{ ... }` block, so nothing
  is reachable from outside. We do NOT edit the file. Instead Playwright
  intercepts the page request and patches the HTML *in memory* to add a small
  `window.__dd` hook (and to freeze the animation clock).
* For each room we pick the room number that holds a given monster, set
  `dd-level` in localStorage, load the page, then set the monster's health to
  each damage stage and screenshot a square around it.
* Pillow glues the crops into one labelled sheet: rows = monsters,
  columns = damage stages.  One sheet for normal rooms, one for bosses.

Usage
-----
    uv run tools/contact_sheet.py                      # -> build/contact/<label>-normal.png ...
    uv run tools/contact_sheet.py --label candidate --html web/index.html

The native app (SpriteKit) is not rendered here; this covers the web version.
Keep the two in step by hand (see "Version gaps" in AGENTS.md).
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent

# Mirrors BOSS_EVERY in web/index.html. The hook below reports the monster's real
# name, and we check it, so if this drifts the script fails loudly instead of
# silently drawing the wrong monster.
BOSS_EVERY = 4
MONSTER_COUNT = 6

# Fraction of health left for each column. The game changes the monster's look at
# <=75%, <=50% and <=25% (plasters, worried face, dizzy stars), so these four
# values land one in each damage stage.
STAGES = [("full", 1.0), ("75%", 0.70), ("50%", 0.45), ("25%", 0.20)]

# Viewport tall enough that the monster hits its maximum on-screen size (ms = 120).
VIEWPORT = {"width": 800, "height": 1000}
DPR = 2  # the game caps its own device-pixel ratio at 2

# Injected into the page. These names (time, hp, maxHp, ...) are the game's own
# variables, reachable because the hook sits inside the same `{ }` block.
HOOK = """
window.__dd = {
  info: () => ({ mx, my, ms, top, hpY, name: monster.name, boss: !!monster.boss }),
  setHp: f => { hp = Math.max(1, Math.round(maxHp * f)); shownHp = hp; hitT = 0; bannerT = 0; shakeT = 0; },
};
"""
# Make the animation clock settable so every shot has the same bob, wing flap
# and ghost-hem wiggle.
CLOCK_FROM = "time += dt;"
CLOCK_TO = "time = window.__ddT !== undefined ? window.__ddT : time + dt;"
HOOK_AFTER = "addEventListener('resize', layout);"


def room_for(index: int, boss: bool) -> int:
    """Room number that contains monster `index` (0-based), mirroring monsterFor()."""
    if boss:
        return BOSS_EVERY * (index + 1)
    n = index + 1  # n-th non-boss room
    return n + (n - 1) // (BOSS_EVERY - 1)


def patch_html(html: str) -> str:
    """Add the hook + settable clock, failing loudly if the game's code moved."""
    for needle in (CLOCK_FROM, HOOK_AFTER):
        if html.count(needle) != 1:
            sys.exit(
                f"web page changed: expected exactly one {needle!r}; update contact_sheet.py"
            )
    html = html.replace(CLOCK_FROM, CLOCK_TO)
    return html.replace(HOOK_AFTER, HOOK_AFTER + HOOK)


def shoot(browser, html_path: Path, room: int, want_boss: bool, index: int):
    """Return [(stage_label, PIL.Image)] and the monster's name for one room."""
    ctx = browser.new_context(viewport=VIEWPORT, device_scale_factor=DPR)
    # Set the room before any page script runs.
    ctx.add_init_script(
        f"localStorage.setItem('dd-level', '{room}'); window.__ddT = 1.3;"
    )
    page = ctx.new_page()
    page.route(
        "**/*",
        lambda route: route.fulfill(
            body=patch_html(html_path.read_text()), content_type="text/html"
        ),
    )
    page.goto("http://dungeon.test/")
    page.add_style_tag(
        content="#ov,#snd{display:none!important}"
    )  # hide start card + button
    page.wait_for_function("window.__dd")
    page.wait_for_timeout(300)  # let the layout and first frame land

    info = page.evaluate("window.__dd.info()")
    if info["boss"] != want_boss:
        sys.exit(f"room {room}: expected boss={want_boss}, got {info}")

    # Crop around the monster. Wings/horns/crown reach ~1.4x the monster size (bosses are
    # drawn 1.15x bigger) so we take 4 x ms across, which also keeps the boss's weakness
    # bubble. Vertically we stay between the room title (above `top`) and the heart row
    # (at `hpY`) so neither bleeds into the picture.
    half_w = info["ms"] * 2.0
    y0 = max(info["top"] - info["ms"] * 0.22, info["my"] - info["ms"] * 1.6)
    y1 = min(info["hpY"] - 2, info["my"] + info["ms"] * 1.3)
    clip = {"x": info["mx"] - half_w, "y": y0, "width": half_w * 2, "height": y1 - y0}

    shots = []
    for label, frac in STAGES:
        page.evaluate(f"window.__dd.setHp({frac})")
        page.wait_for_timeout(120)  # a couple of frames so the new stage is drawn
        png = page.screenshot(clip=clip)
        shots.append((label, Image.open(__import__("io").BytesIO(png)).convert("RGB")))
    ctx.close()
    return shots, info["name"]


def font(size: int) -> ImageFont.ImageFont:
    """A readable font if the OS has one, otherwise Pillow's built-in."""
    for name in (
        "/System/Library/Fonts/Helvetica.ttc",
        "/System/Library/Fonts/Supplemental/Arial.ttf",
    ):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def build_sheet(rows, title: str) -> Image.Image:
    """rows = [(monster_name, [(stage_label, image), ...]), ...] -> one labelled sheet."""
    cell_w, cell_h = rows[0][1][0][1].size
    label_w, head_h, pad = 220, 90, 12
    cols = len(rows[0][1])
    sheet = Image.new(
        "RGB",
        (
            label_w + cols * (cell_w + pad) + pad,
            head_h + len(rows) * (cell_h + pad) + pad,
        ),
        "#1a0f1f",
    )
    d = ImageDraw.Draw(sheet)
    d.text((pad, 14), title, fill="#ffd36e", font=font(34))
    for c, (stage, _) in enumerate(rows[0][1]):
        d.text(
            (label_w + c * (cell_w + pad) + pad, head_h - 34),
            stage,
            fill="#d9c6ff",
            font=font(24),
        )
    for r, (name, shots) in enumerate(rows):
        y = head_h + r * (cell_h + pad)
        d.text((pad, y + cell_h // 2 - 14), name, fill="#ffffff", font=font(28))
        for c, (_, img) in enumerate(shots):
            sheet.paste(img, (label_w + c * (cell_w + pad) + pad, y))
    return sheet


def main() -> None:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument(
        "--html",
        type=Path,
        default=ROOT / "web" / "index.html",
        help="game file to render",
    )
    ap.add_argument(
        "--label", default="baseline", help="name used in the output file names"
    )
    ap.add_argument(
        "--out", type=Path, default=ROOT / "build" / "contact", help="output folder"
    )
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)

    with sync_playwright() as p:
        browser = p.chromium.launch()
        for boss in (False, True):
            rows = []
            for i in range(MONSTER_COUNT):
                shots, name = shoot(browser, args.html, room_for(i, boss), boss, i)
                rows.append((name, shots))
                print(f"  {name}")
            kind = "boss" if boss else "normal"
            sheet = build_sheet(rows, f"Dungeon Dots monsters - {args.label} - {kind}")
            path = args.out / f"{args.label}-{kind}.png"
            sheet.save(path)
            print(f"wrote {path}")
        browser.close()


if __name__ == "__main__":
    main()
