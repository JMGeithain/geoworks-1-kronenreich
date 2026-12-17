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

Simulierte Anzeige (kein GEOS-Screenshot; Sprite-Tabellen aus der
Quelle, Serifenschrift als Berkeley-Näherung), groß und klein:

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

Tastatur mit Entprellung gegen Druck+Loslassen, die GeoWorks beide
als Zeichen liefert – jede Taste wirkt genau einmal (dieselbe Taste
innerhalb von 0,35 s nur einmal, wie GeoWecker; bewusstes Wiederholen
danach geht, eine andere Taste sofort). So schaltet `P`/`H` die Pause
nicht gleich wieder aus, Leertaste/Eingabe hebt die Auswahl nicht
sofort auf und der Cursor springt nicht zwei Felder.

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
| `tests/test_logic.py` | Host-Tests der Spiellogik (16 Tests) |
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
python3 tests/test_logic.py     # 16 Logiktests
python3 tests/check_source.py   # statischer Quellcheck
python3 tools/render_preview.py # Vorschau-Bilder neu erzeugen
```

## Annahmen – bitte beim ersten Laufzeittest prüfen

Das SDK belegt nur einen Ausschnitt der Kernel-Aufrufe; dieses Spiel
benutzt ausschließlich dokumentierte Ordinale (149, 169, 184, 211,
212, 316, 324, 330, 336, 346, 355, 359, 366, 440, 446, 447, 489). Timer-Start,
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

## Update 12.12.2026 – Fehlerbehebung und Icon

Erster Test in Johannes' echter GeoWorks-1-Installation: Alle drei Apps
(Uhr, Squad Brücke, Kronenreich) stürzten ab und zeigten kein eigenes
Icon. Symptom hier: Fataler Kernel-Fehler „bad handle passed to system“ beim Start.

Ursache: `app_open` rief `reset_game` vor `ObjCallSuperNoLock` auf und zerstörte AX (Nachricht 0A01h wurde zu 0005h) – dazu derselbe Stack-Fehler in den `*_lrect`-Routinen und in `draw_cell_frame` (`add sp,6` statt 4). Gemeinsam behoben in allen drei Apps:

- Eintrittsregister in `app_open` sichern/wiederherstellen, damit
  `ObjCallSuperNoLock` (489) AX=0A01h und die übrigen Parameter
  unverändert bekommt (wie in Johannes' laufender Schnecke-App,
  geoworks-1-snake).
- Stack-Bilanzen der Zeichenroutinen korrigiert.
- Pfeiltasten als VC-Codes 90h–93h (statt 1Ch–1Fh), wie Schnecke.
- GState-Handle (DI) in den Grafik-Wrappern frisch aus dem Zustand
  laden; Tick-Wiedereintrittsschutz (synchron zugestellte Ticks werden
  verworfen, wie Schnecke).
- Eigenes Icon: `icon.txt` (32×20, eigene Grafik) plus
  Moniker-Liste mit sechs Varianten (64×40/48×30 Farbe+Mono,
  64×18/48×14 Mono) als zusätzliche Ressourcen – Format wie in
  Johannes' geoworks-1-snake (`sdk-patch/icon-support.patch` dort).
  Die nötige SDK-Erweiterung (Icons.pm, Moniker-Liste in Objects.pm,
  `icon`/`window_hint`/`view.max_width|max_height` in project.json)
  liegt als `sdk-patch/icon-support.patch` bei; Vorschau:
  `icon-preview.png`.
- `window_hint` [7,2] und maximale Fenstergröße 2048×1536 wie Schnecke.

Verifikation hier: Laufzeittest unter DOSBox mit einer Kopie von
Johannes' deutschem GeoWorks 1.2.8 (SVGA 800×600): Icon erscheint im
GeoManager, App startet und ist bedienbar. Das ersetzt nicht den
Retest auf Johannes' System; `native_runtime_tested` bleibt `false`.

Aktuelle Datei: `g1krone.geo`, 12960 Byte, SHA256 `a723ad1e104931296c8fa0f6636d072987b491909ab3bf938d4019493389a354`,
gebaut mit NASM 3.02, `sdk.pl inspect` ohne Warnungen (11 Ressourcen).

## Update 12.12.2026 (abends) – Systemschrift, weniger Flackern, feinere Grafik

Johannes' Retest am 12.12.2026: Alle drei Apps (Uhr, Squad Brücke,
Kronenreich) starten und funktionieren auf seinem deutschen
GeoWorks 1.2.8, die Icons sind da – aber die Grafik war zu grob
und die Texte sollten die Systemschrift nutzen. Diese Version
setzt das für Kronenreich um:

- **Systemschrift Berkeley** (Font-ID `0202h`) für alle Texte:
  HUD (Level/Züge/Punkte/Ziel), Titel, Pause/Hilfe, Sieg,
  Niederlage und Meldungen. Gezeichnet wird mit `GrSetFont`
  (Ordinal 366), `GrSetTextColor` (359) und `GrDrawText` (330);
  die alte eigene 5×7-Pixel-Schrift ist entfernt. Jede Zeile wird
  in einem DGROUP-Puffer zusammengesetzt (Beschriftung + Zahlen in
  einem `GrDrawText`, z. B. „Ziel: Rot 3/15“). Die Punktgröße
  folgt der Fenstergröße (`font_pt`: kleinerer Wert aus Breite/22
  und Höhe/24, begrenzt auf 9–26 pt, Titel 1,5-fach), damit nichts
  überläuft. Umlaute gehen: „Züge“, „Grün“, „grüner Rahmen“ –
  im GEOS-Zeichensatz ist ü = `9Fh` (nicht Latin-1 `FCh`, das
  ergab im DOSBox-Test ein Komma-Glyphen). `GrDrawText`-y ist die
  Textoberkante, keine Grundlinie (ebenfalls im Test geprüft).
- **Weniger Flackern (Teil-Redraws):** Geänderte Zellen werden in
  einer Dirty-Maske gesammelt (Cursor-/Auswahl-/Tipp-Rahmen,
  Kaskaden je Spalte bis zur untersten geräumten Zelle, zerstörte
  Kisten), HUD und Fußzeile nur bei geänderten Werten, der
  Trefferblitz nur als Fensterrand. Ein voller Aufbau läuft nur
  noch bei Expose/Resize und Zustandswechseln
  (Titel/Pause/Sieg/Niederlage).
- **Feinere Grafik:** Edelsteine als Sprite-Tabellen mit dunkler
  Kontur, Facette und Glanzlicht je Farbe/Form, Kisten mit
  Holzmaserung, Kreuzbalken und Nägeln, fünfzackige Sterne,
  Raketen mit Flamme/Fenster/Spitze, Krone mit Kugeln und
  Juwelen, dezentes Schachmuster (Schwarz/Dunkelblau) und
  Goldrahmen mit Eckstiften. Icon unverändert.

Verifikation hier: Host-Tests (15) und statischer Check grün
(prüft jetzt auch Berkeley-ID, Text-Ordinale und Dirty-Bausteine),
SDK-Build plus `sdk.pl inspect` ohne Warnungen (11 Ressourcen,
Icon erhalten). Laufzeittest unter DOSBox mit einer Kopie von
Johannes' deutschem GeoWorks 1.2.8 (SVGA 800×600, nur lokale
Referenz): Icon im GeoManager, Spiel startet, Berkeley-Schrift
sichtbar inkl. „Züge“ mit ü, Tipp (T) und ein Tausch per Maus
(Züge 20→19, Punkte 0→90, HUD sauber aktualisiert), Pause-Overlay,
Fenster maximiert und wiederhergestellt. Kleines Fenster =
Startgröße 400×480; noch kleiner ziehen ließ sich in der
Testumgebung nicht zuverlässig auslösen. Die Vorschauen
`preview-320/640.png` sind Simulationen (Sprite-Tabellen aus der
Quelle gelesen, Serifenschrift als Berkeley-Näherung), keine
GEOS-Screenshots.

Aktuelle Datei: `g1krone.geo`, 13676 Byte, SHA256
`f71ee13f754acdedde9b0857c1af332534afeee423bf5a24bac03afed9559ec0`.
Bitte auf dem echten System retesten (siehe `TESTBERICHT.md`);
`native_runtime_tested` bleibt bis dahin `false`. Kein
GitHub-Upload in diesem Schritt.

## Update 17.12.2026 – Tasten-Entprellung, IJKL-Korrektur

GeoWorks 1.2.8 liefert Drücken und Loslassen beide als Zeichen.
Ohne Entprellung wirkte jede Taste doppelt: `P`/`H` schalteten die
Pause an und gleich wieder aus, Leertaste/Eingabe hob die Auswahl
sofort auf (bzw. wählte nach Titel/Sieg eine Zelle aus), der Cursor
sprang zwei Felder, `T`/`R` liefen zweimal. Eingebaut wie in
GeoWecker: dieselbe Taste (nach Großschreibung, Pfeile 90h–93h
unverändert) wird innerhalb von 35 Hundertsteln nur einmal
angenommen; Zeitbasis ist die DOS-Uhr (`INT 21h AH=2Ch`,
`USE_DOS_TIME`, abschaltbar). Letzte Taste und Zeitpunkt liegen im
freien DGROUP-Streifen 82h–87h zwischen Methodentabelle und
Spielzustand; Spielablauf, Anzeige und Berkeley-Schrift sind
unverändert. Nebenbei Altfehler korrigiert: `I` fehlte und `K` ging
hoch – jetzt gilt das dokumentierte IJKL (I hoch, J links, K
runter, L rechts).

Verifikation hier: Host-Tests (16, neu: Entprellungs-Regel) und
statischer Check grün, SDK-Build zweimal reproduzierbar,
`sdk.pl inspect` ohne Warnungen. Laufzeittest in Basebox mit einer
Testkopie von Johannes' deutschem GeoWorks 1.2.8 (SVGA 800×600, nur
lokale Referenz): Icon im GeoManager, Start per Doppelklick,
jede dokumentierte Taste genau einmal (Pfeile/WASD/IJKL je ein
Feld, Leertaste/Eingabe Auswahl und Abwahl erst beim zweiten
bewussten Druck, `T` Tipp, `P`/`H` Pause bleibt an und setzt erst
beim zweiten Druck fort, `R` Neustart), Maus-Tausch (Züge 20→19,
Punkte 180, Ziel 3/15), Fenster klein und maximiert ohne
Überlagerung, Schließen und Neustart über das Icon. Ehrliche
Grenzen: Der Leertasten-Start vom Titelbild ließ sich in Basebox
ohne vorherigen Klick ins Fenster nicht auslösen (Tastaturfokus;
Start per Klick, danach wirken alle Tasten) – bitte auf dem echten
System prüfen. Unter starker Emulator-Last kann das
Loslass-Echo später als 0,35 s verarbeitet werden und dann als
zweiter Druck zählen; das ist dieselbe Grenze wie bei GeoWecker.

Aktuelle Datei: `g1krone.geo`, 13820 Byte, SHA256
`ea2a9f5e1aeb32c99ff926708fd85f5cbc4991e852baa088f7a4eb7aa2b64791`
(vorher 13676 Byte, `f71ee13f…`). Bitte `g1krone.geo` in `WORLD`
ersetzen, GEOS neu starten und retesten: Pause mit `P`/`H`,
Auswahl mit Leertaste/Eingabe, Cursor mit Pfeilen/WASD/IJKL,
Tipp `T`, Neustart `R`, Leertasten-Start vom Titel.
`native_runtime_tested` bleibt `false`, bis der Retest vorliegt.
Kein GitHub-Upload in diesem Schritt.
