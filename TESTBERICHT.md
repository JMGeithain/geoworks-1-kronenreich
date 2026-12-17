# Testbericht – Kronenreich (GeoWorks 1.x)

Status: **noch nicht nativ getestet** – Vorlage für den ersten
Laufzeittest. Erst nach ausgefülltem Bericht darf
`native_runtime_tested` in `project.json` geändert werden.

## Getestete Datei

- Datei: `g1krone.geo`
- Größe: 8908 Byte
- SHA256: `aff51002615b7f868766d7c098c5be4c6ce783940c5c224de6e72f7cd8c973f0`
- Gebaut: 12.12.2026 mit pcgeos-1-sdk-v2 (Commit `8ff60e9`),
  NASM 3.02, ohne `--target-root`
- Token: `G1KR`, Kernel 622.3, UI 693.0

## Zielkonfiguration (ausfüllen)

- GeoWorks-/Ensemble-Version:
- DOS-Version / Emulator (falls zutreffend):
- Grafiktreiber / Auflösung:
- Testkopie der Installation verwendet: ja / nein
- Datum / Tester:

## Ablauf

1. GEOS sauber beenden, `g1krone.geo` in `WORLD` der Testkopie legen.
2. GEOS neu starten, „Kronenreich“ im GeoManager öffnen.
3. Prüfpunkte unten abarbeiten, Auffälligkeiten notieren.
4. Ergebnis-Tabelle ausfüllen und Abschlussfrage beantworten.

## Prüfpunkte

### Start und Anzeige
- [ ] Spiel startet, Titelbildschirm mit „KRONENREICH“ erscheint
- [ ] Leertaste startet Level 1, 8×8-Feld ohne Start-Treffer
- [ ] HUD zeigt Level, Züge, Punkte, Ziel und Fortschrittsbalken
- [ ] Fünf Steinformen sind unterscheidbar (Kreis/Quadrat/Dreieck/Raute/Kreuz)
- [ ] Fenster verkleinern: Feld bleibt lesbar und klickbar
- [ ] Fenster maximieren: große Steine, Vollbild-Modus
- [ ] Überdecken/Freilegen und Minimieren/Wiederherstellen ohne Fehler

### Steuerung und Tauschen
- [ ] Maus: Stein anklicken (gelber Rahmen), Nachbar anklicken tauscht
- [ ] Tastatur: Cursor mit WASD/Pfeilen, Auswahl mit Leertaste
- [ ] Ungültiger Tausch wird zurückgenommen und kostet keinen Zug
- [ ] Gültiger Tausch räumt die Reihe, Steine fallen nach, neue kommen
- [ ] Kettenreaktion (Kaskade) läuft und gibt mehr Punkte
- [ ] Taste `T` zeigt einen Tipp (grüner Rahmen)

### Spezialsteine, Kisten, Sterne
- [ ] Vierer erzeugt eine Rakete mit weißem Pfeil
- [ ] Rakete per Tausch räumt Zeile bzw. Spalte
- [ ] Treffer neben einer Rakete löst sie aus, Ketten funktionieren
- [ ] Fünfer erzeugt eine Krone
- [ ] Krone mit Stein tauschen räumt alle Steine dieser Farbe
- [ ] Kiste ist nicht tauschbar, Treffer daneben zerstört sie
- [ ] Stern wird eingesammelt, wenn sein Stein geräumt wird

### Level, Ziele, Ende
- [ ] Zugzähler sinkt nur bei gültigen Zügen
- [ ] Zielfortschritt und Balken stimmen
- [ ] Ziel erreicht: „LEVEL GESCHAFFT!“, Leertaste startet nächstes Level
- [ ] Züge leer: „KEINE ZUEGE MEHR“, Leertaste startet Level neu
- [ ] `P` pausiert mit Hilfe, `P` setzt fort
- [ ] `R` startet das Level neu
- [ ] Kein Zug mehr möglich: Feld wird gemischt, Meldung erscheint
- [ ] Ton: Piepen bei Treffer/Fehler (falls Lautsprecher-Annahme trägt)
- [ ] Spiel schließen und erneut öffnen ohne Absturz

## Annahmen-Ergebnis

| Annahme | Trägt? (ja/nein) | Beobachtung |
|---|---|---|
| Selbstnachricht-Tick (`USE_POLL_LOOP`) | | |
| Tastatur 007Bh, Pfeile 1Ch–1Fh | | |
| Maus 00C3h, CX/DX = Position | | |
| Lautsprecher PIT/Port 61h | | |
| VGA-Palettenfarben | | |
| DGROUP frei ab 88h | | |
| Fenster-Skalierung über `GrGetWinBounds` | | |

## Abschluss

- Darf `native_runtime_tested` auf `true`? ja / nein
- Gefundene Fehler / Wünsche:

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

## Update 12.12.2026 (abends) – Systemschrift, Teil-Redraw, feinere Grafik

Johannes' Retest am 12.12.2026: Icons sind da, alle drei Apps
starten und funktionieren auf deutschem GeoWorks 1.2.8; Grafik zu
grob, Texte sollten Systemschrift nutzen.

Neue Datei: `g1krone.geo`, 13676 Byte, SHA256
`f71ee13f754acdedde9b0857c1af332534afeee423bf5a24bac03afed9559ec0`
(vorher 12960 Byte, `a723ad1e…`). Änderungen: alle Texte in
Berkeley-Systemschrift (Font-ID `0202h`, Ordinale 330/359/366,
Punktgröße an Fenstergröße gekoppelt, ü als GEOS-Byte `9Fh`),
Teil-Redraws über Dirty-Maske/-Bits statt Vollaufbau, feinere
Sprite-Tabellen (Kontur/Facette/Glanz, Kisten mit Maserung und
Kreuz, Sterne, Rakete, Krone, dezentes Schachmuster). Icon
unverändert (11 Ressourcen, `sdk.pl inspect` ohne Warnungen).

DOSBox-Laufzeittest hier (Kopie von Johannes' deutschem
GeoWorks 1.2.8, SVGA 800×600, nur lokale Referenz in
`/tmp/geokrone-test`, nichts davon im Projekt):

- [x] Icon im GeoManager, Spiel startet, Titel-Overlay lesbar
- [x] Berkeley-Schrift sichtbar: „Level 1“, „Züge 20“ (ü korrekt),
      „Punkte 0“, „Ziel: Rot 0/15“, Fußzeile vollständig
- [x] Start per Klick, Tipp mit `T` („Tipp: grüner Rahmen“)
- [x] Ein Tausch per Maus: Züge 20→19, Punkte 0→90, Brett/HUD
      ohne Alt-Rahmen aktualisiert
- [x] Pause-Overlay („Pause“, Hilfe, „P: weiter“), Weiter per Klick
- [x] Fenster maximiert (Schrift/Grafik skalieren, kein Überlauf)
      und wiederhergestellt
- [ ] Fenster kleiner als Startgröße 400×480 ziehen: in der
      Testumgebung nicht zuverlässig auslösbar – bitte auf dem
      echten System prüfen (Schriftgröße ist formelbegrenzt)
- [ ] Sieg/Niederlage/Kisten/Sterne/Rakete/Krone im echten Spiel:
      hier nur Vorschau-Simulation, bitte im Retest prüfen

Hinweis aus dem Test: Tastatur-Ereignisse kamen in dieser
DOSBox-Umgebung doppelt an (Taste drücken+loslassen), der Tausch
wurde deshalb per Maus geprüft. Voller Neuaufbau (z. B. Pause)
ist unter DOSBox sichtbar langsam; die Teil-Redraws im normalen
Spiel sind davon nicht betroffen.

Retest-Hinweise für Johannes: neue `g1krone.geo` in `WORLD`
ersetzen, GEOS neu starten. Prüfen: Schriftbild und Umlaute,
Flackern bei Cursorbewegung/Tausch/Kaskaden, Grafikfeinheit,
kleines und maximiertes Fenster, Pause/Sieg/Niederlage.
`native_runtime_tested` bleibt `false`, bis der Retest vorliegt.

## Update 17.12.2026 – Tasten-Entprellung, IJKL-Korrektur

Neue Datei: `g1krone.geo`, 13820 Byte, SHA256
`ea2a9f5e1aeb32c99ff926708fd85f5cbc4991e852baa088f7a4eb7aa2b64791`
(vorher 13676 Byte, `f71ee13f…`), gebaut mit pcgeos-1-sdk-v2 und
NASM 3.02, zweimal reproduzierbar, `sdk.pl inspect` ohne
Warnungen. Änderung nur im Eingabepfad: dieselbe Taste innerhalb
von 35 Hundertsteln nur einmal (GeoWecker-Muster, DOS-Uhr
`INT 21h AH=2Ch`, `USE_DOS_TIME`; letzte Taste/Zeitpunkt im freien
DGROUP-Streifen 82h–87h). Dazu IJKL wie dokumentiert korrigiert
(I hoch, K runter; früher fehlte I und K ging hoch). Spielablauf,
Anzeige und Berkeley unverändert.

Host-Tests: 16 Logiktests grün (neu: Entprellungs-Regel Druck+
Loslassen, bewusstes Wiederholen, andere Taste sofort),
statischer Check grün (361 Labels, DGROUP 0x82..0xfe).

Basebox-Laufzeittest hier (Testkopie von Johannes' deutschem
GeoWorks 1.2.8, SVGA 800×600, nur lokale Referenz in
`~/workspace/kronenreich-test`, Screenshots dort unter `shots/`):

- [x] Icon im GeoManager (ausgewählt: 13.820 Byte), Start per
      Doppelklick, Titelbildschirm mit Berkeley-Schrift
- [x] Cursor je genau ein Feld: `D`/Pfeil rechts, `A`/Pfeil links,
      `W`/Pfeil hoch, `S`/Pfeil runter, `I`/`K`/`J`/`L`
- [x] Leertaste und Eingabe: Auswahl bleibt stehen, Abwahl erst
      beim zweiten bewussten Druck nach >0,35 s
- [x] `T`: Tipp mit grünem Rahmen und Meldung „Tipp: grüner Rahmen“
- [x] `P` und `H`: Pause-Overlay bleibt an, Weiter erst beim
      zweiten bewussten Druck
- [x] `R`: Level neu (Züge 20, Punkte 0)
- [x] Maus: Start per Klick, Tausch auf Tipp-Zelle
      (Züge 20→19, Punkte 180, Ziel Rot 3/15), HUD sauber
- [x] Fenster klein (Startgröße) und maximiert ohne Überlagerung,
      Schrift skaliert, Wiederherstellen sauber
- [x] Schließen über Systemmenü und Neustart über GeoManager-Icon
- [ ] Leertasten-Start vom Titelbild: in Basebox ohne vorherigen
      Klick ins Fenster nicht auslösbar (Tastaturfokus der
      Testumgebung; Start per Klick, danach wirken alle Tasten) –
      bitte auf dem echten System prüfen
- [ ] Sieg/Niederlage/Kisten/Sterne/Rakete/Krone: hier nicht
      erneut durchgespielt (unveränderter Spielablauf)

Hinweis: Unter starker Emulator-Last wurde ein Loslass-Echo
einmal später als 0,35 s verarbeitet und zählte als zweiter Druck
(Cursor zwei Felder); mit kurzem Tastendruck und Pausen lief die
Sequenz sauber. Dieselbe Grenze gilt für GeoWecker.

Retest-Hinweise für Johannes: neue `g1krone.geo` in `WORLD`
ersetzen, GEOS neu starten. Prüfen: `P`/`H` Pause an/aus,
Leertaste/Eingabe Auswahl, Cursor Pfeile/WASD/IJKL je ein Feld,
`T` Tipp, `R` Neustart, Leertasten-Start vom Titel und nach
Sieg/Niederlage. `native_runtime_tested` bleibt `false`, bis der
Retest vorliegt. Kein GitHub-Upload in diesem Schritt.
