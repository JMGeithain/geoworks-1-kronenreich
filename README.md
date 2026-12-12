# Kronenreich – Match-3 für GeoWorks 1.x

Match-3-Puzzle nach dem Spielprinzip von Royal Kingdom: benachbarte
Edelsteine tauschen, Reihen bilden, Ziele bei begrenzten Zügen erreichen.
Komplett eigene 2D-Grafik, eigener Titel und eigener Code – keine
Original-Assets.

Gebaut wird mit dem
[pcgeos-1-sdk-v2](https://github.com/JMGeithain/pcgeos-1-sdk-v2)
(Ensemble-1.2-Profil, Kernel 622.3, UI 693.0, 8086-NASM). Projektaufbau
und Manifest folgen den Vorgängerprojekten Uhr und Squad Brücke
(`project.json` plus eine NASM-Hauptquelle).

**Status: gebaut, aber noch nicht nativ getestet.**
`native_runtime_tested` steht im Manifest auf `false`. Die
`g1krone.geo` wurde mit dem SDK (Commit `8ff60e9`) und NASM 3.02
erzeugt: 8908 Byte, SHA256
`aff51002615b7f868766d7c098c5be4c6ce783940c5c224de6e72f7cd8c973f0`,
Token `G1KR`. Verifiziert sind die Host-Tests unter `tests/`, der
SDK-Build (zweimal reproduzierbar) und `sdk.pl inspect` ohne Warnungen.
Der Laufzeittest unter Ensemble 1.2 steht noch aus (siehe
`TESTBERICHT.md`).

## Vorschau

Simulierte Anzeige (kein GEOS-Screenshot), groß und klein:

![Kronenreich, große Anzeige](preview-640.png)

![Kronenreich, kleine Anzeige](preview-320.png)

## Spielprinzip

- **Feld:** 8×8 Edelsteine in fünf Farben, jede mit eigener Form
  (rot = Kreis, blau = Quadrat, grün = Dreieck, gelb = Raute,
  lila = Kreuz), damit sie auch ohne Farbwahrnehmung unterscheidbar sind.
- **Tauschen:** Zwei benachbarte Steine tauschen. Entsteht eine Reihe
  oder Spalte aus mindestens drei gleichen, verschwinden sie, Steine
  fallen nach, neue kommen von oben, Kettenreaktionen geben
  Punktebonus (10 Punkte je Stein × Kaskadenstufe). Ein Tausch ohne
  Treffer wird zurückgenommen und kostet keinen Zug.
- **Spezialsteine:** Ein Vierer erzeugt eine Rakete (waagerechter Lauf →
  Spaltenrakete, senkrechter Lauf → Zeilenrakete), ein Fünfer eine
  Krone. Raketen räumen ihre Zeile/Spalte, wenn man sie tauscht, sie
  Teil eines Treffers sind oder ein Treffer daneben landet; Ketten
  lösen einander aus. Die Krone tauscht man mit einem Stein, dann
  verschwinden alle Steine dieser Farbe; ein Treffer neben der Krone
  räumt 3×3. Krone gegen Krone räumt das ganze Feld.
- **Kisten:** Braune Rahmen auf Zellen. Der Stein darin ist sichtbar,
  kann aber nicht getauscht werden und zählt nicht für Reihen. Ein
  Treffer daneben (oder eine Rakete durch die Kiste) zerstört sie
  (+50 Punkte). Kisten fallen mit ihrem Stein.
- **Sterne:** Gelbe Sterne auf Steinen; wird der Stein geräumt, ist der
  Stern eingesammelt (+100 Punkte).
- **Sackgasse:** Gibt es keinen möglichen Zug mehr, wird das Feld
  automatisch gemischt (Meldung unten). Die Taste `T` zeigt einen Tipp.

## Level und Ziele

Zehn Level mit begrenzten Zügen. Ziel erreicht = Level geschafft,
Züge leer = noch einmal versuchen.

| Level | Züge | Ziel | Hindernisse |
|---|---|---|---|
| 1 | 20 | 15 rote Steine | – |
| 2 | 20 | 20 blaue Steine | – |
| 3 | 22 | 6 Kisten | 6 Kisten |
| 4 | 22 | 5 Sterne | 7 Sterne |
| 5 | 20 | 25 grüne Steine | 4 Kisten |
| 6 | 24 | 10 Kisten | 10 Kisten |
| 7 | 24 | 8 Sterne | 4 Kisten, 10 Sterne |
| 8 | 22 | 30 gelbe Steine | 6 Kisten |
| 9 | 26 | 14 Kisten | 14 Kisten, 5 Sterne |
| 10 | 26 | 10 Sterne | 8 Kisten, 12 Sterne |

Oben stehen Level, verbleibende Züge, Punkte, Ziel mit Fortschritt
und ein Fortschrittsbalken.

## Bedienung

| Eingabe | Wirkung |
|---|---|
| Maus | Stein anklicken, dann Nachbarfeld anklicken |
| Pfeiltasten / `WASD` / `IJKL` | Cursor bewegen (weißer Rahmen) |
| Leertaste / Eingabe | Stein auswählen (gelber Rahmen), dann Nachbar wählen |
| `T` | Tipp anzeigen (grüner Rahmen) |
| `P` / `H` | Pause mit Hilfe |
| `R` | Level neu starten |
| Leertaste | Start, nächstes Level, noch einmal |

Das Fenster skaliert: klein spielbar, maximiert mit großen Steinen.
Ein echtes Vollbild ohne Fensterrahmen gibt der SDK-Adapter nicht her –
**maximiertes Fenster ist der Vollbild-Modus**.

## Projektstruktur

| Datei | Inhalt |
|---|---|
| `project.json` | SDK-Manifest: Name `g1krone`, Token `G1KR`, Startgröße 400×480 |
| `kronenreich.nasm` | Gesamtes Spiel (8086-NASM, eine Datei) |
| `g1krone.geo` | Gebautes Spiel (8908 Byte, Hash siehe oben) |
| `tools/render_preview.py` | Layout-Simulation (kein GEOS-Screenshot) |
| `preview-320.png`, `preview-640.png` | Simulierte Anzeige klein/groß |
| `tests/test_logic.py` | Host-Tests der Spiellogik (15 Tests) |
| `tests/check_source.py` | Statischer Check: Labels, 8086-Befehle, Ordinale, DGROUP |
| `TESTBERICHT.md` | Vorlage für den ersten Laufzeittest |

Der Spielzustand liegt im DGROUP ab Offset 88h (Prozessklasse bei 40h
plus 18 Byte Kopf plus 6 Byte je Methode = Tabellenende 82h bei
8 Methoden). Das 8×8-Feld ist in Nibbles gepackt (32 Byte, Zellwerte
0..4 Farben, 5..9 Zeilenraketen, 10..14 Spaltenraketen, 15 Krone),
Kisten, Sterne, Treffer- und Auslöse-Masken sind je 8 Byte.

## Build

Voraussetzung ist NASM (hier 3.02, aus dem SDK-Toolchain-Lockfile
gebaut) sowie Perl ab 5.26. Für den reinen Anwendungs-Build ist keine
Ensemble-1.2-Installation nötig; `--target-root` ist optional und
prüft zusätzlich gegen eine eigene Zielinstallation.

```sh
cd pcgeos-1-sdk-v2
perl sdk.pl build --project ../geoworks-kronenreich
# Ergebnis: build/g1krone/g1krone.geo
perl sdk.pl inspect build/g1krone/g1krone.geo
```

Zum Ausprobieren die `g1krone.geo` in `WORLD` einer **Testkopie** der
Ensemble-1.2-Installation legen, GEOS neu starten und „Kronenreich“
im GeoManager öffnen. Originalinstallation unverändert lassen.

## Tests

```sh
python3 tests/test_logic.py     # 15 Logiktests
python3 tests/check_source.py   # statischer Quellcheck
python3 tools/render_preview.py # Vorschau-Bilder neu erzeugen
```

## Annahmen – bitte beim ersten Laufzeittest prüfen

Das SDK belegt nur einen Ausschnitt der Kernel-Aufrufe; dieses Spiel
benutzt ausschließlich dokumentierte Ordinale (149, 169, 184, 211,
212, 316, 324, 336, 346, 355, 440, 446, 447, 489). Timer-Start,
Eingabeparameter und Ton sind im belegten Ausschnitt nicht enthalten
und wie bei Uhr und Squad Brücke als abschaltbare Annahmen umgesetzt:

| Annahme | Umsetzung | Wenn sie nicht trägt |
|---|---|---|
| Periodischer Tick | Selbstnachricht an den eigenen Prozess (`USE_POLL_LOOP`, ca. 15 Ticks/s) | Meldungen/Blitz bleiben stehen; Spiel bleibt per Eingabe spielbar |
| Tastatur 007Bh | CX = Zeichen, Pfeile als 1Ch/1Dh/1Eh/1Fh | WASD/IJKL und Maus bleiben |
| Maus 00C3h | CX/DX = Klickposition in Fensterpixeln | Tastatursteuerung bleibt |
| Lautsprecher | PIT/Port 61h (`USE_SPEAKER_BEEP`) | Ton abschalten |
| VGA-Palette | Palettenindizes wie in den Vorgängerprojekten | Farben anpassen |
| DGROUP frei ab 88h | Aus dem SDK-Builder abgeleitet | Zustand weiter nach hinten legen |

Erst nach ausgefülltem `TESTBERICHT.md` darf `native_runtime_tested`
auf `true` gesetzt werden.
