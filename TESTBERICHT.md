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
