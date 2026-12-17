#!/usr/bin/env python3
"""Host-Tests der Spiellogik, die kronenreich.nasm in 8086-Assembler umsetzt.

Modell der Rechenvorschriften (Match-3, Kaskaden, Spezialsteine, Ziele,
Level, Mischen), kein Lauf des GEOS-Programms. Zellwerte wie im NASM-Code:
0..4 normale Farben, 5..9 Rakete Zeile (Farbe Wert-5), 10..14 Rakete
Spalte (Farbe Wert-10), 15 Krone/Bombe. Kisten und Sterne sind Masken.
"""
import unittest

W = H = 8
COLORS = 5
CROWN = 15
# Level: Zuege, Zieltyp (0=Farbe,1=Kisten,2=Sterne), Zielwert, Farbe,
# Kisten auf dem Feld, Sterne auf dem Feld
LEVELS = [
    (20, 0, 15, 0, 0, 0),
    (20, 0, 20, 1, 0, 0),
    (22, 1, 6, 0, 6, 0),
    (22, 2, 5, 0, 0, 7),
    (20, 0, 25, 2, 4, 0),
    (24, 1, 10, 0, 10, 0),
    (24, 2, 8, 0, 4, 10),
    (22, 0, 30, 3, 6, 0),
    (26, 1, 14, 0, 14, 5),
    (26, 2, 10, 0, 8, 12),
]


def color_of(v):
    if v < 5:
        return v
    if v < 10:
        return v - 5
    if v < 15:
        return v - 10
    return None


class Rng:
    """Gleicher LCG wie im NASM-Code (seedbar)."""

    def __init__(self, seed=0x2A6D):
        self.state = seed & 0xFFFF

    def next(self):
        self.state = (self.state * 251 + 11) & 0xFFFF
        return self.state >> 8

    def below(self, n):
        return self.next() % n


class Game:
    def __init__(self, seed=0x2A6D):
        self.rng = Rng(seed)
        self.level = 1
        self.score = 0
        self.state = "title"
        self.setup_level()

    def setup_level(self):
        moves, gtype, target, gcolor, crates, stars = LEVELS[self.level - 1]
        self.moves = moves
        self.goal_type = gtype
        self.goal_target = target
        self.goal_color = gcolor
        self.goal_prog = 0
        self.crates = set()
        self.stars = set()
        self.board = [0] * 64
        for i in range(64):
            while True:
                c = self.rng.below(COLORS)
                x, y = i % W, i // W
                if x >= 2 and color_of(self.board[i - 1]) == c \
                        and color_of(self.board[i - 2]) == c:
                    continue
                if y >= 2 and color_of(self.board[i - W]) == c \
                        and color_of(self.board[i - 2 * W]) == c:
                    continue
                self.board[i] = c
                break
        self._place(self.crates, crates)
        self._place(self.stars, stars, avoid=self.crates)
        if not self.has_move():
            self.shuffle()
        self.state = "play"

    def _place(self, mask, count, avoid=()):
        placed = 0
        guard = 0
        while placed < count and guard < 500:
            guard += 1
            i = self.rng.below(64)
            if i in mask or i in avoid:
                continue
            mask.add(i)
            placed += 1

    # ------------------------------------------------------------ Matches
    def find_matches(self):
        """Liefert (markierte Zellen, laengster Lauf als (len, horiz, start))."""
        marked = set()
        best = (0, True, 0)
        for y in range(H):
            x = 0
            while x < W:
                i = y * W + x
                c = color_of(self.board[i])
                if c is None or i in self.crates:
                    x += 1
                    continue
                run = 1
                while x + run < W:
                    j = i + run
                    if j in self.crates or color_of(self.board[j]) != c:
                        break
                    run += 1
                if run >= 3:
                    marked.update(range(i, i + run))
                    if run > best[0]:
                        best = (run, True, i)
                x += run
        for x in range(W):
            y = 0
            while y < H:
                i = y * W + x
                c = color_of(self.board[i])
                if c is None or i in self.crates:
                    y += 1
                    continue
                run = 1
                while y + run < H:
                    j = i + run * W
                    if j in self.crates or color_of(self.board[j]) != c:
                        break
                    run += 1
                if run >= 3:
                    marked.update(i + k * W for k in range(run))
                    if run > best[0]:
                        best = (run, False, i)
                y += run
        return marked, best

    def match_at(self, i):
        c = color_of(self.board[i])
        if c is None or i in self.crates:
            return False
        x, y = i % W, i // W
        n = 1
        for dx in (-1, 1):
            k = x + dx
            while 0 <= k < W and (y * W + k) not in self.crates \
                    and color_of(self.board[y * W + k]) == c:
                n += 1
                k += dx
        if n >= 3:
            return True
        n = 1
        for dy in (-1, 1):
            k = y + dy
            while 0 <= k < H and (k * W + x) not in self.crates \
                    and color_of(self.board[k * W + x]) == c:
                n += 1
                k += dy
        return n >= 3

    def has_move(self):
        for i in range(64):
            for j in (i + 1 if i % W < W - 1 else None,
                      i + W if i < 56 else None):
                if j is None or i in self.crates or j in self.crates:
                    continue
                if self.board[i] >= 5 or self.board[j] >= 5:
                    return True
                self.board[i], self.board[j] = self.board[j], self.board[i]
                ok = self.match_at(i) or self.match_at(j)
                self.board[i], self.board[j] = self.board[j], self.board[i]
                if ok:
                    return True
        return False

    def shuffle(self):
        cells = [i for i in range(64)
                 if i not in self.crates and self.board[i] < 5]
        values = [self.board[i] for i in cells]
        for _ in range(200):
            for k in range(len(values) - 1, 0, -1):
                r = self.rng.below(k + 1)
                values[k], values[r] = values[r], values[k]
            for i, v in zip(cells, values):
                self.board[i] = v
            if not self.find_matches()[0] and self.has_move():
                return True
        return False

    # ------------------------------------------------------------ Aufloesung
    def _expand_specials(self, marked):
        triggered = set()
        changed = True
        while changed:
            changed = False
            for i in range(64):
                v = self.board[i]
                if v < 5 or i in triggered or i in self.crates:
                    continue
                x, y = i % W, i // W
                near = i in marked or any(
                    (y + dy) * W + (x + dx) in marked
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                    if 0 <= x + dx < W and 0 <= y + dy < H)
                if not near:
                    continue
                triggered.add(i)
                changed = True
                if v < 10:      # Rakete Zeile
                    marked.update(range(y * W, y * W + W))
                elif v < 15:    # Rakete Spalte
                    marked.update(x + k * W for k in range(H))
                else:           # Krone: 3x3
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if 0 <= x + dx < W and 0 <= y + dy < H:
                                marked.add((y + dy) * W + x + dx)
        return marked

    def _apply_clear(self, marked, cascade):
        # Kisten: direkt getroffen oder Nachbar einer geräumten Zelle
        hit_crates = set()
        for i in list(marked):
            if i in self.crates:
                hit_crates.add(i)
            x, y = i % W, i // W
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < W and 0 <= y + dy < H:
                    j = (y + dy) * W + x + dx
                    if j in self.crates:
                        hit_crates.add(j)
        for i in marked:
            c = color_of(self.board[i])
            if c is not None:
                self.score += 10 * cascade
                if self.goal_type == 0 and c == self.goal_color:
                    self.goal_prog += 1
            if i in self.stars:
                self.stars.discard(i)
                self.score += 100
                if self.goal_type == 2:
                    self.goal_prog += 1
        for i in hit_crates:
            self.crates.discard(i)
            self.score += 50
            if self.goal_type == 1:
                self.goal_prog += 1
        # Schwerkraft je Spalte, Sterne wandern mit dem Stein
        for x in range(W):
            keep = [(self.board[y * W + x], (y * W + x) in self.stars)
                    for y in range(H) if (y * W + x) not in marked]
            self.stars = {s for s in self.stars if s % W != x}
            top = H - len(keep)
            for y in range(H):
                i = y * W + x
                if y < top:
                    self.board[i] = self.rng.below(COLORS)
                else:
                    v, star = keep[y - top]
                    self.board[i] = v
                    if star:
                        self.stars.add(i)

    def resolve(self, swap_pair=()):
        cascade = 1
        while True:
            marked, (run, horiz, start) = self.find_matches()
            if not marked:
                break
            create_idx = create_val = None
            if run >= 4:
                cells = [start + (k if horiz else k * W) for k in range(run)]
                create_idx = next((s for s in swap_pair if s in cells),
                                  cells[1])
                c = color_of(self.board[create_idx])
                if run >= 5:
                    create_val = CROWN
                elif horiz:     # waagerechter Lauf -> Spaltenrakete
                    create_val = 10 + c
                else:           # senkrechter Lauf -> Zeilenrakete
                    create_val = 5 + c
            marked = self._expand_specials(marked)
            self._apply_clear(marked, cascade)
            if create_idx is not None:
                self.board[create_idx] = create_val
                self.crates.discard(create_idx)
                self.stars.discard(create_idx)
            cascade += 1
        return cascade - 1

    def _after_move(self):
        if self.goal_prog >= self.goal_target:
            self.state = "win"
        elif self.moves <= 0:
            self.state = "over"
        elif not self.has_move():
            self.shuffle()

    def swap(self, a, b):
        """True, wenn der Zug galt (und einen Zug gekostet hat)."""
        if self.state != "play" or a in self.crates or b in self.crates:
            return False
        va, vb = self.board[a], self.board[b]
        if va == CROWN or vb == CROWN:
            self.moves -= 1
            if va == CROWN and vb == CROWN:
                marked = set(range(64))
            else:
                other = vb if va == CROWN else va
                c = color_of(other)
                marked = {a, b} | {i for i in range(64)
                                   if color_of(self.board[i]) == c}
            self._apply_clear(self._expand_specials(marked), 1)
            self.resolve()
            self._after_move()
            return True
        if va >= 5 or vb >= 5:  # Rakete per Tausch ausloesen
            self.moves -= 1
            self.board[a], self.board[b] = vb, va
            self._apply_clear(self._expand_specials({a, b}), 1)
            self.resolve()
            self._after_move()
            return True
        self.board[a], self.board[b] = vb, va
        if not self.find_matches()[0]:
            self.board[a], self.board[b] = va, vb
            return False
        # Sterne wandern mit dem Stein
        for mask in (self.stars,):
            ha, hb = a in mask, b in mask
            mask.discard(a)
            mask.discard(b)
            if hb:
                mask.add(a)
            if ha:
                mask.add(b)
        self.moves -= 1
        self.resolve(swap_pair=(a, b))
        self._after_move()
        return True


def flat(rows):
    return [v for row in rows for v in row]


class BoardTests(unittest.TestCase):
    def setUp(self):
        self.g = Game(seed=1234)
        self.g.crates = set()
        self.g.stars = set()

    def test_levels_table(self):
        self.assertEqual(len(LEVELS), 10)
        for moves, gtype, target, color, crates, stars in LEVELS:
            self.assertGreater(moves, 0)
            self.assertIn(gtype, (0, 1, 2))
            if gtype == 1:
                self.assertGreaterEqual(crates, target)
            if gtype == 2:
                self.assertGreaterEqual(stars, target)

    def test_initial_board_no_matches_but_move(self):
        for seed in range(20):
            g = Game(seed=seed * 977 + 1)
            self.assertFalse(g.find_matches()[0])
            self.assertTrue(g.has_move())

    def test_rng_deterministic(self):
        a, b = Rng(42), Rng(42)
        self.assertEqual([a.next() for _ in range(10)],
                         [b.next() for _ in range(10)])

    def test_invalid_swap_free_and_reverted(self):
        self.g.board = [(x + 2 * y) % 5 for y in range(8) for x in range(8)]
        self.assertFalse(self.g.find_matches()[0])
        before = list(self.g.board)
        moves = self.g.moves
        self.assertFalse(self.g.swap(0, 1))
        self.assertEqual(self.g.board, before)
        self.assertEqual(self.g.moves, moves)

    def test_valid_swap_clears_and_counts_goal(self):
        self.g.goal_type, self.g.goal_color = 0, 0
        self.g.goal_target = 99
        self.g.board = flat([
            [0, 0, 1, 2, 3, 4, 1, 2],
            [1, 2, 0, 3, 4, 1, 2, 3],
            [2, 3, 4, 1, 2, 3, 4, 1],
            [3, 4, 1, 2, 3, 4, 1, 2],
            [4, 1, 2, 3, 4, 1, 2, 3],
            [1, 2, 3, 4, 1, 2, 3, 4],
            [2, 3, 4, 1, 2, 3, 4, 1],
            [3, 4, 1, 2, 3, 4, 1, 2],
        ])
        moves = self.g.moves
        self.assertTrue(self.g.swap(2, 10))  # 0 in die Reihe tauschen
        self.assertEqual(self.g.moves, moves - 1)
        self.assertGreaterEqual(self.g.goal_prog, 3)
        self.assertFalse(self.g.find_matches()[0])

    def test_four_match_creates_column_rocket(self):
        self.g.board = [1 + ((x + 2 * y) % 4)
                        for y in range(8) for x in range(8)]
        for i in range(4):
            self.g.board[i] = 0
        self.g.resolve()
        self.assertIn(10, self.g.board)  # Spaltenrakete, Farbe 0

    def test_five_match_creates_crown(self):
        self.g.board = [1 + ((x + 2 * y) % 4)
                        for y in range(8) for x in range(8)]
        for i in range(5):
            self.g.board[i] = 0
        self.g.resolve()
        self.assertIn(CROWN, self.g.board)

    def test_rocket_swap_clears_row(self):
        self.g.board = flat([[0, 1, 2, 3, 4, 0, 1, 2]] * 8)
        self.g.board[0] = 5 + 0  # Zeilenrakete rot
        score = self.g.score
        self.assertTrue(self.g.swap(0, 1))
        self.assertGreaterEqual(self.g.score - score, 80)

    def test_crown_swap_clears_color(self):
        self.g.board = flat([[0, 1, 2, 3, 4, 0, 1, 2]] * 8)
        self.g.board[0] = CROWN
        reds = sum(1 for v in self.g.board if color_of(v) == 1)
        score = self.g.score
        self.assertTrue(self.g.swap(0, 1))
        self.assertGreaterEqual(self.g.score - score, reds * 10)

    def test_crate_blocks_and_breaks_from_adjacent_match(self):
        self.g.goal_type, self.g.goal_target = 1, 99
        self.g.board = flat([
            [0, 0, 0, 2, 3, 4, 1, 2],
            [1, 2, 3, 4, 1, 2, 3, 4],
            [2, 3, 4, 1, 2, 3, 4, 1],
            [3, 4, 1, 2, 3, 4, 1, 2],
            [4, 1, 2, 3, 4, 1, 2, 3],
            [1, 2, 3, 4, 1, 2, 3, 4],
            [2, 3, 4, 1, 2, 3, 4, 1],
            [3, 4, 1, 2, 3, 4, 1, 2],
        ])
        self.g.crates = {8}  # unter dem ersten Trefferstein
        self.assertFalse(self.g.swap(8, 9))  # Kiste nicht tauschbar
        self.g.resolve()
        self.assertNotIn(8, self.g.crates)
        self.assertEqual(self.g.goal_prog, 1)

    def test_star_collected_when_gem_clears(self):
        self.g.goal_type, self.g.goal_target = 2, 99
        self.g.board = flat([[0, 0, 0, 2, 3, 4, 1, 2]] +
                            [[1, 2, 3, 4, 1, 2, 3, 4]] * 7)
        self.g.stars = {1}
        self.g.resolve()
        self.assertEqual(self.g.goal_prog, 1)

    def test_win_and_lose(self):
        self.g.goal_type, self.g.goal_color, self.g.goal_target = 0, 0, 3
        self.g.board = flat([[0, 0, 1, 2, 3, 4, 1, 2],
                             [1, 2, 0, 3, 4, 1, 2, 3]] +
                            [[2, 3, 4, 1, 2, 3, 4, 1]] * 6)
        self.assertTrue(self.g.swap(2, 10))
        self.assertEqual(self.g.state, "win")
        g2 = Game(seed=7)
        g2.crates, g2.stars = set(), set()
        g2.goal_target = 999
        g2.moves = 1
        g2.board = flat([[0, 0, 1, 2, 3, 4, 1, 2],
                         [1, 2, 0, 3, 4, 1, 2, 3]] +
                        [[2, 3, 4, 1, 2, 3, 4, 1]] * 6)
        self.assertTrue(g2.swap(2, 10))
        self.assertEqual(g2.state, "over")

    def test_shuffle_restores_move_without_matches(self):
        before = sorted(self.g.board)
        self.assertTrue(self.g.shuffle())
        self.assertEqual(sorted(self.g.board), before)
        self.assertFalse(self.g.find_matches()[0])
        self.assertTrue(self.g.has_move())

    def test_cascade_multiplier_scores_more(self):
        self.g.board = flat([[0, 0, 0, 2, 3, 4, 1, 2]] +
                            [[1, 2, 3, 4, 1, 2, 3, 4]] * 7)
        cascades = self.g.resolve()
        self.assertGreaterEqual(cascades, 1)
        self.assertGreaterEqual(self.g.score, 30)

    def test_color_of_specials(self):
        self.assertEqual(color_of(5), 0)
        self.assertEqual(color_of(14), 4)
        self.assertIsNone(color_of(CROWN))

    def test_keyboard_debounce_press_release(self):
        # GeoWorks liefert Druck UND Loslassen als Zeichen: dieselbe
        # Taste <35 Hundertstel wird nur einmal angenommen, sonst
        # schaltet P/H die Pause doppelt, Leertaste/Eingabe hebt die
        # Auswahl gleich wieder auf und der Cursor springt zwei
        # Felder (GeoWecker-Erfahrung, gleiche Regel).
        import pathlib

        def accepted(events):
            last_key, last_cs, out = None, 0, []
            for key, cs in events:
                if key == last_key and 0 <= cs - last_cs < 35:
                    continue
                last_key, last_cs = key, cs
                out.append(key)
            return out

        # P: Druck+Loslassen = einmal Pause an (nicht an+aus)
        self.assertEqual(accepted([("P", 0), ("P", 12)]), ["P"])
        # Bewusstes zweites P nach 0,5 s setzt fort
        self.assertEqual(accepted([("P", 0), ("P", 12), ("P", 62),
                                   ("P", 74)]), ["P", "P"])
        # Leertaste: Start ohne Auswahl-Echo, Auswahl bleibt stehen
        self.assertEqual(accepted([(" ", 0), (" ", 15)]), [" "])
        # Cursor-Tasten bewegen genau ein Feld je Druck
        for key in ("W", "A", "S", "D", "I", "J", "K", "L",
                    "\x90", "\x91", "\x92", "\x93"):
            self.assertEqual(accepted([(key, 0), (key, 10)]), [key])
        # H/T/R/Eingabe gleiche Fehlerklasse, gleiche Regel
        for key in ("H", "T", "R", "\r"):
            self.assertEqual(accepted([(key, 0), (key, 10)]), [key])
        # Andere Taste sofort danach geht durch (D nach A)
        self.assertEqual(accepted([("A", 0), ("D", 5)]), ["A", "D"])
        # Quelle traegt die Entprellung wirklich (GeoWecker-Muster)
        src = (pathlib.Path(__file__).resolve().parent.parent
               / "kronenreich.nasm").read_text()
        self.assertIn("ST_LASTKEY", src)
        self.assertIn("ST_LASTKEY_CS", src)
        self.assertIn("cmp ax,35", src)
        self.assertIn("now_cs:", src)


if __name__ == "__main__":
    unittest.main(verbosity=2)
