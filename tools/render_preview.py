#!/usr/bin/env python3
"""Layout-Simulation des Spiels (kein GEOS-Screenshot).

Zeichnet eine Beispielszene mit denselben logischen Koordinaten
(0..255), Farben und Sprite-Tabellen wie kronenreich.nasm (die
Tabellen werden aus der NASM-Quelle gelesen, damit Vorschau und
Spiel nicht auseinanderlaufen). Die Schrift ist eine Serifenschrift
als Annaeherung an die GeoWorks-Systemschrift Berkeley, mit
derselben Punktgroessen-Formel wie im Spiel (font_pt).
Ausgabe: preview-320.png und preview-640.png. Erfordert Pillow.
"""
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tests"))
from test_logic import Game, color_of, CROWN  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
# EGA-Palette wie im Spiel (Palettenindizes 0..15)
PALETTE = [(0, 0, 0), (0, 0, 170), (0, 170, 0), (0, 170, 170),
           (170, 0, 0), (170, 0, 170), (170, 85, 0), (170, 170, 170),
           (85, 85, 85), (85, 85, 255), (85, 255, 85), (85, 255, 255),
           (255, 85, 85), (255, 85, 255), (255, 255, 85), (255, 255, 255)]
COL = {"COL_BLACK": 0, "COL_BLUE": 1, "COL_GREEN": 2, "COL_CYAN": 3,
       "COL_RED": 4, "COL_MAGENTA": 5, "COL_BROWN": 6, "COL_GRAY": 7,
       "COL_DGRAY": 8, "COL_LBLUE": 9, "COL_LGREEN": 10,
       "COL_LCYAN": 11, "COL_LRED": 12, "COL_LMAGENTA": 13,
       "COL_YELLOW": 14, "COL_WHITE": 15}
BOARD_X, BOARD_Y, CELL = 32, 40, 24


def parse_tables():
    """Sprite-Tabellen und Paletten aus kronenreich.nasm lesen."""
    src = (ROOT / "kronenreich.nasm").read_text(encoding="utf-8")
    palettes = []
    block = src.split("gem_palettes:")[1].split("gem_sprites:")[0]
    for line in block.splitlines():
        m = re.search(r"db\s+(COL_\w+),(COL_\w+),(COL_\w+)", line)
        if m:
            palettes.append([COL[g] for g in m.groups()])
    tables = {}
    for name in ("spr_circle", "spr_square", "spr_triangle",
                 "spr_diamond", "spr_cross", "spr_crown",
                 "spr_rocket_row", "spr_rocket_col", "spr_crate",
                 "spr_star"):
        block = src.split(name + ":")[1]
        entries = []
        for line in block.splitlines()[1:]:
            m = re.match(r"\s*db\s+(\d+),(\d+),(\d+),(\d+),(\d+)", line)
            if not m:
                break
            entries.append(tuple(int(v) for v in m.groups()))
        tables[name] = entries
    return palettes, tables


PALETTES, TABLES = parse_tables()
GEM_TABLES = ["spr_circle", "spr_square", "spr_triangle",
              "spr_diamond", "spr_cross"]


def font_pt(width, height):
    return max(9, min(26, min(width // 22, height // 24)))


def load_font(pt):
    for path in ("/usr/share/fonts/truetype/liberation/"
                 "LiberationSerif-Regular.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"):
        if Path(path).exists():
            return ImageFont.truetype(path, pt)
    return ImageFont.load_default()


def render(width, height, path):
    img = Image.new("RGB", (width, height), PALETTE[COL["COL_BLUE"]])
    d = ImageDraw.Draw(img)
    sx, sy = width / 256, height / 256
    font = load_font(font_pt(width, height))

    def rect(x, y, w, h, color):
        d.rectangle((x * sx, y * sy, (x + w) * sx - 1, (y + h) * sy - 1),
                    fill=PALETTE[color])

    def frame(x, y, w, h, color):
        d.rectangle((x * sx, y * sy, (x + w) * sx - 1, (y + h) * sy - 1),
                    outline=PALETTE[color], width=max(1, int(sx)))

    def text(x, y, s, color=15):
        d.text((x * sx, y * sy), s, fill=PALETTE[color], font=font)

    def text_centered(y, s, color=15):
        w = d.textlength(s, font=font)
        d.text(((width - w) / 2, y * sy), s,
               fill=PALETTE[color], font=font)

    game = Game(seed=20261212)
    game.level = 3
    game.setup_level()
    game.board[10] = 5 + 0      # Zeilenrakete rot
    game.board[21] = 10 + 1     # Spaltenrakete blau
    game.board[36] = CROWN
    game.score = 1250

    def sprite(cx, cy, name, color_idx=0):
        for x, y, w, h, c in TABLES[name]:
            if c < 16:
                c = PALETTES[color_idx][c]
            else:
                c -= 16
            rect(cx + x, cy + y, w, h, c)

    def gem(cx, cy, value, crate, star):
        if value == CROWN:
            sprite(cx, cy, "spr_crown")
        else:
            c = color_of(value)
            sprite(cx, cy, GEM_TABLES[c], c)
            if 5 <= value < 10:
                sprite(cx, cy, "spr_rocket_row", c)
            elif value >= 10:
                sprite(cx, cy, "spr_rocket_col", c)
        if crate:
            sprite(cx, cy, "spr_crate")
        if star:
            sprite(cx, cy, "spr_star")

    frame(BOARD_X - 5, BOARD_Y - 5, 202, 202, COL["COL_BROWN"])
    frame(BOARD_X - 3, BOARD_Y - 3, 198, 198, COL["COL_YELLOW"])
    for dx, dy in ((-6, -6), (194, -6), (-6, 194), (194, 194)):
        rect(BOARD_X + dx, BOARD_Y + dy, 4, 4, COL["COL_YELLOW"])
    for i in range(64):
        x = BOARD_X + (i % 8) * CELL
        y = BOARD_Y + (i // 8) * CELL
        rect(x, y, CELL, CELL,
             COL["COL_BLUE"] if (i % 8 + i // 8) % 2 else COL["COL_BLACK"])
        gem(x, y, game.board[i], i in game.crates, i in game.stars)
    # Cursor und Auswahl
    frame(BOARD_X + 3 * CELL + 1, BOARD_Y + 4 * CELL + 1, 22, 22,
          COL["COL_WHITE"])
    frame(BOARD_X + 4 * CELL, BOARD_Y + 4 * CELL, 24, 24,
          COL["COL_YELLOW"])
    frame(BOARD_X + 4 * CELL + 2, BOARD_Y + 4 * CELL + 2, 20, 20,
          COL["COL_YELLOW"])

    rect(0, 0, 256, 34, COL["COL_BLACK"])
    text(4, 2, "Level 3")
    text(92, 2, "Züge 18")
    text(168, 2, "Punkte 1250")
    text(4, 16, "Ziel: Kisten 2/6", COL["COL_YELLOW"])
    rect(0, 29, 256, 3, COL["COL_DGRAY"])
    rect(0, 29, 85, 3, COL["COL_LGREEN"])
    rect(0, 236, 256, 20, COL["COL_BLACK"])
    text_centered(239, "Tauschen: Klick / Leertaste")
    img.save(path)
    print(path, img.size)


if __name__ == "__main__":
    render(640, 640, ROOT / "preview-640.png")
    render(320, 320, ROOT / "preview-320.png")
