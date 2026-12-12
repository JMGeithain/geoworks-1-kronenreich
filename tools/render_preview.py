#!/usr/bin/env python3
"""Layout-Simulation des Spiels (kein GEOS-Screenshot).

Zeichnet eine Beispielszene mit denselben logischen Koordinaten (0..255)
und Farben wie kronenreich.nasm: HUD, 8x8-Brett mit Edelstein-Formen,
Kiste, Stern, Rakete, Krone, Cursor und Auswahl. Erfordert Pillow.
Ausgabe: preview-320.png und preview-640.png.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tests"))
from test_logic import Game, color_of, CROWN  # noqa: E402

BLUE = (0, 0, 170)
BLACK = (0, 0, 0)
DGRAY = (85, 85, 85)
BROWN = (170, 85, 0)
YELLOW = (255, 255, 85)
WHITE = (255, 255, 255)
LGREEN = (85, 255, 85)
GEM = [(255, 85, 85), (85, 85, 255), (85, 255, 85),
       (255, 255, 85), (170, 0, 170)]
BOARD_X, BOARD_Y, CELL = 32, 40, 24


def render(width, height, path):
    img = Image.new("RGB", (width, height), BLUE)
    d = ImageDraw.Draw(img)
    sx, sy = width / 256, height / 256

    def rect(x, y, w, h, color):
        d.rectangle((x * sx, y * sy, (x + w) * sx - 1, (y + h) * sy - 1),
                    fill=color)

    def frame(x, y, w, h, color):
        d.rectangle((x * sx, y * sy, (x + w) * sx - 1, (y + h) * sy - 1),
                    outline=color, width=max(1, int(sx)))

    def text(x, y, s, color=WHITE):
        d.text((x * sx, y * sy), s, fill=color)

    game = Game(seed=20261212)
    game.level = 3
    game.setup_level()
    game.board[10] = 5 + 0      # Zeilenrakete rot
    game.board[21] = 10 + 1     # Spaltenrakete blau
    game.board[36] = CROWN
    game.score = 1250

    def gem(cx, cy, value, crate, star):
        def r(x, y, w, h, color):
            rect(cx + x, cy + y, w, h, color)
        if value == CROWN:
            for x, y, w, h in [(4, 7, 4, 8), (10, 5, 4, 10), (16, 7, 4, 8),
                               (4, 14, 16, 6)]:
                r(x, y, w, h, YELLOW)
            r(10, 16, 4, 3, (170, 0, 0))
        else:
            c = color_of(value)
            col = GEM[c]
            if c == 0:
                for x, y, w, h in [(7, 3, 10, 3), (4, 6, 16, 12),
                                   (7, 18, 10, 3)]:
                    r(x, y, w, h, col)
            elif c == 1:
                r(4, 4, 16, 16, col)
            elif c == 2:
                for x, y, w in [(10, 4, 4), (8, 8, 8), (6, 12, 12),
                                (4, 16, 16)]:
                    r(x, y, w, 4, col)
            elif c == 3:
                for x, y, w in [(10, 2, 4), (6, 6, 12), (3, 10, 18),
                                (6, 14, 12), (10, 18, 4)]:
                    r(x, y, w, 4, col)
            else:
                r(9, 3, 6, 18, col)
                r(3, 9, 18, 6, col)
            r(7, 6, 3, 3, WHITE)
            if 5 <= value < 10:
                r(2, 11, 17, 3, WHITE)
                r(19, 9, 3, 7, WHITE)
            elif value >= 10:
                r(11, 2, 3, 17, WHITE)
                r(9, 19, 7, 3, WHITE)
        if crate:
            for x, y, w, h in [(1, 1, 22, 3), (1, 20, 22, 3),
                               (1, 1, 3, 22), (20, 1, 3, 22),
                               (4, 4, 4, 3), (16, 17, 4, 3),
                               (16, 4, 4, 3), (4, 17, 4, 3)]:
                r(x, y, w, h, BROWN)
        if star:
            r(18, 1, 2, 6, YELLOW)
            r(16, 3, 6, 2, YELLOW)

    frame(BOARD_X - 5, BOARD_Y - 5, 202, 202, YELLOW)
    frame(BOARD_X - 3, BOARD_Y - 3, 198, 198, YELLOW)
    for i in range(64):
        x = BOARD_X + (i % 8) * CELL
        y = BOARD_Y + (i // 8) * CELL
        rect(x, y, CELL, CELL,
             DGRAY if (i % 8 + i // 8) % 2 else BLACK)
        gem(x, y, game.board[i], i in game.crates, i in game.stars)
    # Cursor und Auswahl
    frame(BOARD_X + 3 * CELL + 1, BOARD_Y + 4 * CELL + 1, 22, 22, WHITE)
    frame(BOARD_X + 4 * CELL, BOARD_Y + 4 * CELL, 24, 24, YELLOW)
    frame(BOARD_X + 4 * CELL + 2, BOARD_Y + 4 * CELL + 2, 20, 20, YELLOW)

    rect(0, 0, 256, 34, BLACK)
    text(4, 3, "LEVEL 3")
    text(62, 3, "ZUEGE 18")
    text(132, 3, "PUNKTE 1250")
    text(4, 15, "ZIEL: KISTEN 2/6", YELLOW)
    rect(0, 29, 256, 3, DGRAY)
    rect(0, 29, 85, 3, LGREEN)
    rect(0, 236, 256, 20, BLACK)
    text(28, 241, "TAUSCHEN: KLICK ODER LEERTASTE")
    img.save(path)
    print(path, img.size)


if __name__ == "__main__":
    root = Path(__file__).resolve().parent.parent
    render(640, 640, root / "preview-640.png")
    render(320, 320, root / "preview-320.png")
