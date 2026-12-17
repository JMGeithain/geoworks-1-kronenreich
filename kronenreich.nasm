; SPDX-License-Identifier: MIT
; Kronenreich - Match-3-Puzzle fuer GeoWorks Ensemble 1.2 (pcgeos-1-sdk-v2)
; Spielprinzip wie Royal Kingdom (benachbarte Edelsteine tauschen, Reihen
; bilden, Tore/Ziele/Zuglimit), aber komplett eigene 2D-Grafik, eigener
; Titel und eigener Code - keine Original-Assets.
;
; Zielprofil des SDK: Ensemble 1.2, Kernel 622.3, UI 693.0, CPU 8086.
; Nur im SDK dokumentierte Kernel-Ordinale per KCALL:
;   149 GeodeGetProcessHandle, 169 ObjMessage, 184 TimerSleep,
;   211/212 GrCreateState/GrDestroyState, 316 GrDrawRect,
;   324 GrDrawEllipse, 330 GrDrawText, 336 GrFillRect,
;   346 GrSetLineColor, 355 GrSetAreaColor, 359 GrSetTextColor,
;   366 GrSetFont, 440 GrGetWinBounds, 446/447 GrBegin/EndUpdate,
;   489 ObjCallSuperNoLock.
; Alle Texte zeichnet die GeoWorks-Systemschrift Berkeley (Font-ID
; 0202h, GrSetFont/GrSetTextColor/GrDrawText) statt einer eigenen
; Pixel-Schrift. Die Punktgroesse folgt der Fenstergroesse (font_pt).
; Neu gezeichnet wird nur, was sich geaendert hat: ST_DIRTY/ST_DIRTY_MASK
; sammeln geaenderte Zellen, HUD, Fusszeile und Blitzrand; ein voller
; Aufbau (draw_all) laeuft nur bei Expose/Resize/Zustandswechsel.
; Nicht im SDK belegt, als Annahme markiert (siehe README):
;   - periodische Selbstnachricht MSG_GAME_TICK per ObjMessage an den
;     eigenen Prozess (Handle:0) mit MF_FORCE_QUEUE=4000h (USE_POLL_LOOP)
;   - Tastatur-/Mausnachrichten 007Bh/00C3h mit den Parametern spaeterer
;     PC/GEOS-Versionen (CX=Zeichen bzw. CX/DX=Position, Pfeile 90h..93h)
;   - PC-Lautsprecher-Piepton ueber PIT/Port 61h (USE_SPEAKER_BEEP)
;   - DOS-Uhr INT 21h AH=2Ch fuer die Tasten-Entprellung (USE_DOS_TIME):
;     GeoWorks 1.2.8 liefert Druecken UND Loslassen beide als Zeichen,
;     daher wird dieselbe Taste innerhalb von 35 Hundertsteln nur
;     einmal angenommen (wie GeoWecker). Ohne Entprellung wuerden
;     Pause (P/H) sofort wieder ausgehen, Leertaste/Eingabe die
;     Auswahl gleich wieder aufheben bzw. nach dem Start eine Zelle
;     auswaehlen und der Cursor zwei Felder weit springen.
; Alle Annahmen sind einzeln abschaltbar.
;
; DGROUP-Belegung: Prozessklasse bei 40h, 18 Byte Kopf plus 6 Byte je
; Methode (siehe SDK-Builder). Bei 8 Methoden endet die Tabelle bei 82h,
; der Spielzustand liegt daher ab 88h bis 0FFh (120 Byte). Das 8x8-Feld
; ist in Nibbles gepackt (32 Byte), Kisten/Sterne/Treffer sind Bitmasken.
; Zellwerte: 0..4 normale Farben, 5..9 Rakete Zeile (Farbe Wert-5),
; 10..14 Rakete Spalte (Farbe Wert-10), 15 Krone/Bombe.
%include "ensemble12.inc"

%define PROCESS_CLASS   0x40
%define USE_POLL_LOOP   1
%define USE_SPEAKER_BEEP 1
%define USE_DOS_TIME    1       ; DOS-Uhr fuer Tasten-Entprellung
%define MSG_GAME_TICK   0x0b02
%define MF_FORCE_QUEUE  0x4000
%define FONT_BERKELEY   0x0202  ; GeoWorks-Systemschrift Berkeley
; Dirty-Bits fuer Teil-Redraws (ST_DIRTY)
%define DIRTY_CELLS     1       ; Zellen aus ST_DIRTY_MASK + Rahmen
%define DIRTY_HUD       2       ; Kopfzeile/Ziel/Balken
%define DIRTY_BOTTOM    4       ; Fusszeile/Meldung
%define DIRTY_FLASH     8       ; Blitzrand loeschen
%define DIRTY_FULL      16      ; voller Aufbau (draw_all)
%define DIRTY_BOARD     32      ; alle 64 Zellen + Rahmen

%define COL_BLACK 0
%define COL_BLUE  1
%define COL_GREEN 2
%define COL_CYAN  3
%define COL_RED   4
%define COL_MAGENTA 5
%define COL_BROWN 6
%define COL_GRAY  7
%define COL_DGRAY 8
%define COL_LBLUE 9
%define COL_LGREEN 10
%define COL_LRED  12
%define COL_LCYAN 11
%define COL_LMAGENTA 13
%define COL_YELLOW 14
%define COL_WHITE 15

%define GS_TITLE 0
%define GS_PLAY  1
%define GS_PAUSE 2
%define GS_WIN   3
%define GS_OVER  4

; Logisches Feld 256x256: Brett x=32..223, y=40..231, Zelle 24.
%define BOARD_X 32
%define BOARD_Y 40
%define CELL    24
%define CROWN   15

; Zustand im DGROUP ab 88h. Die sechs Byte 82h..87h zwischen
; Methodentabelle (Ende 82h) und Zustand sind frei und tragen die
; Tasten-Entprellung (82h Taste, 84h Zeitpunkt als dd Hundertstel);
; der uebrige Zustand 88h..0FFh bleibt unveraendert.
%define ST_LASTKEY  0x82        ; db letzte angenommene Taste (Entprellung)
%define ST_LASTKEY_CS 0x84      ; dd Zeitpunkt der letzten Taste (Hundertstel)
%define ST_WIN      0x88        ; dw Fensterhandle, 0 = keins
%define ST_W        0x8a        ; dw Fensterbreite
%define ST_H        0x8c        ; dw Fensterhoehe
%define ST_GSTATE   0x8e        ; dw aktueller GState
%define ST_MAGIC    0x90        ; db 0A5h = Zustand initialisiert
%define ST_POLL     0x91        ; db Poll-Schleife aktiv
%define ST_STATE    0x92        ; db GS_*
%define ST_LEVEL    0x93        ; db Level 1..10
%define ST_SCORE    0x94        ; dw Punktestand
%define ST_MOVES    0x96        ; db verbleibende Zuege
%define ST_GOAL_PROG 0x97       ; db Zielfortschritt
%define ST_GOAL_TGT 0x98        ; db Zielwert
%define ST_GOAL_TYPE 0x99       ; db 0=Farbe 1=Kisten 2=Sterne
%define ST_GOAL_COL 0x9a        ; db Zielfarbe bei Typ 0
%define ST_CURSOR   0x9b        ; db Cursorzelle 0..63
%define ST_SELECTED 0x9c        ; db ausgewaehlte Zelle, 255 = keine
%define ST_CASCADE  0x9d        ; db aktuelle Kaskadenstufe
%define ST_RNG      0x9e        ; dw Zufallszustand (LCG)
%define ST_MSG      0xa0        ; db Meldung 0=keine 1=gemischt 2=ungueltig 3=Tipp
%define ST_MSG_TTL  0xa1        ; db Ticks bis Meldung verschwindet
%define ST_FLASH    0xa2        ; db Trefferblitz-Phase
%define ST_HINT_A   0xa3        ; db Tipp-Zelle A (255 = keiner)
%define ST_DIRTY_MASK 0xa4      ; 8 Byte Bitmaske geaenderter Zellen
%define ST_TMP1     0xac        ; db Arbeitsbyte
%define ST_TMP2     0xad        ; db Arbeitsbyte
%define ST_DIRTY    0xae        ; db Dirty-Bits (DIRTY_*)
%define ST_HINT_B   0xaf        ; db Tipp-Zelle B (255 = keiner)
%define BOARD       0xb0        ; 32 Byte: 64 Zellen als Nibbles
%define CRATES      0xd0        ; 8 Byte Bitmaske Kisten
%define STARS       0xd8        ; 8 Byte Bitmaske Sterne
%define CLEAR       0xe0        ; 8 Byte Bitmaske zu raeumende Zellen
%define ST_TBUF     0xe0        ; 31 Byte Textpuffer, NUR waehrend des
                                ; Zeichnens: ueberlagert CLEAR/TRIG und
                                ; die Logik-Scratchbytes F0h..FEh, die
                                ; dann alle transient sind (Tipp-Zelle B
                                ; liegt deshalb in ST_HINT_B)
%define TRIG        0xe8        ; 8 Byte Bitmaske ausgeloeste Spezialsteine
%define ST_SWAP_A   0xf0        ; db Tauschzelle A
%define ST_SWAP_B   0xf1        ; db Tauschzelle B
%define ST_CREATE_IDX 0xf2      ; db Spezialstein-Zelle, 255 = keiner
%define ST_CREATE_VAL 0xf3      ; db Spezialstein-Wert
%define ST_BEST_LEN 0xf4        ; db laengster Lauf
%define ST_BEST_HORIZ 0xf5      ; db 1 = waagerecht
%define ST_BEST_START 0xf6      ; db Startzelle des laengsten Laufs
%define ST_TMP3     0xf7        ; db Arbeitsbyte
%define ST_TMP4     0xf8        ; db Arbeitsbyte
%define ST_TMP5     0xf9        ; db Arbeitsbyte
%define ST_TMP6     0xfa        ; db Arbeitsbyte
%define ST_TMP7     0xfb        ; db Arbeitsbyte
%define ST_TMPW3    0xfc        ; dw Arbeitswort
%define ST_TMPW4    0xfe        ; dw Arbeitswort
; DGROUP-Ende 100h erreicht

G1_METHOD 0x0a01, app_open
G1_METHOD 0x0a03, app_close
G1_METHOD 0x0004, meta_attach
G1_METHOD 0x0049, view_exposed
G1_METHOD 0x0057, view_closed
G1_METHOD 0x007b, kbd_char
G1_METHOD 0x00c3, start_select
G1_METHOD MSG_GAME_TICK, game_tick

; ---------------------------------------------------------------- Lebenszyklus
app_open:
 push es
 pop ds
 ; Eintrittsregister sichern: ObjCallSuperNoLock braucht AX=0A01h
 ; (Nachricht) und die uebrigen Parameter unveraendert, wie in
 ; Johannes' laufender Schnecke-App. reset_game zerstoert AX.
 push ax
 push cx
 push dx
 push bp
 push si
 push di
 cmp byte [ST_MAGIC],0xa5
 je .ready
 mov byte [ST_MAGIC],0xa5
 mov word [ST_WIN],0
 mov byte [ST_POLL],0
 mov word [ST_W],400
 mov word [ST_H],480
 mov word [ST_RNG],0x2a6d
 mov byte [ST_DIRTY],DIRTY_FULL
 mov byte [ST_HINT_B],255
 mov si,ST_DIRTY_MASK
 call mask_clear
 call reset_game
.ready:
 mov byte [ST_LASTKEY],0         ; Entprellung frisch: erste Taste zaehlt
 pop di
 pop si
 pop bp
 pop dx
 pop cx
 pop ax
 mov di,PROCESS_CLASS
 KCALL 489                       ; ObjCallSuperNoLock
 retf

app_close:
 mov byte [ST_POLL],0
 mov word [ST_WIN],0
 xor cx,cx
 retf

meta_attach:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

view_closed:
 mov byte [ST_POLL],0
 mov word [ST_WIN],0
 mov di,PROCESS_CLASS
 KCALL 489
 retf

view_exposed:
 mov [ST_WIN],cx                 ; CX = Fensterhandle
 or byte [ST_DIRTY],DIRTY_FULL   ; Expose/Resize: voller Aufbau
 mov di,cx
 KCALL 211                       ; GrCreateState -> DI
 mov [ST_GSTATE],di
 KCALL 446                       ; GrBeginUpdate
 call draw_all
 KCALL 447                       ; GrEndUpdate
 mov di,[ST_GSTATE]
 KCALL 212                       ; GrDestroyState
%if USE_POLL_LOOP
 cmp byte [ST_POLL],0
 jne .done
 mov byte [ST_POLL],1
 call queue_tick
%endif
.done:
 retf

; ------------------------------------------------------------ Periodischer Tick
; Das SDK belegt keinen Timer-Start. Ersatz: Selbstnachricht an den eigenen
; Prozess, dazwischen TimerSleep. Siehe README, Abschnitt Annahmen.
game_tick:
 cmp byte [ST_POLL],1            ; 0=aus, 2=Tick laeuft schon (synchron
 jne .done                       ; zugestellt, wie Schnecke-App abfangen)
 cmp word [ST_WIN],0
 je .stop
 mov byte [ST_POLL],2
 ; Nur Geaendertes neu zeichnen: Meldungsende betrifft Fusszeile
 ; (und ggf. den Tipp-Rahmen), Blitzende nur den Fensterrand.
 cmp byte [ST_MSG_TTL],0
 je .flash
 dec byte [ST_MSG_TTL]
 jnz .sleep
 cmp byte [ST_MSG],3
 jne .msg_off
 mov al,[ST_HINT_A]              ; Tipp-Rahmen-Zellen loeschen
 cmp al,255
 je .hint_b
 call mark_cell
.hint_b:
 mov al,[ST_HINT_B]
 cmp al,255
 je .msg_off
 call mark_cell
.msg_off:
 mov byte [ST_MSG],0
 or byte [ST_DIRTY],DIRTY_BOTTOM
 jmp .redraw
.flash:
 cmp byte [ST_FLASH],0
 je .sleep
 dec byte [ST_FLASH]
 jnz .sleep                      ; Blitz bleibt stehen, kein Redraw
 or byte [ST_DIRTY],DIRTY_FLASH  ; nur Rand loeschen
.redraw:
 call redraw_window
.sleep:
 mov ax,4                        ; ca. 15 Ticks/s bei 60 Ticks/s (Annahme)
 KCALL 184                       ; TimerSleep
 cmp byte [ST_POLL],2            ; waehrend Sleep geschlossen?
 jne .done
 mov byte [ST_POLL],1
 cmp word [ST_WIN],0
 je .stop
 call queue_tick
.done:
 retf
.stop:
 mov byte [ST_POLL],0
 retf

queue_tick:
 KCALL 149                       ; GeodeGetProcessHandle -> BX
 xor si,si
 mov ax,MSG_GAME_TICK
 xor cx,cx
 xor dx,dx
 xor bp,bp
 mov di,MF_FORCE_QUEUE
 KCALL 169                       ; ObjMessage
 ret

; mark_cell: AL = Index als geaendert vormerken. Erhaelt alle Register.
mark_cell:
 push ax
 push bx
 push si
 mov si,ST_DIRTY_MASK
 mov bl,1
 call bit_set
 or byte [ST_DIRTY],DIRTY_CELLS
 pop si
 pop bx
 pop ax
 ret

; Fensterbounds holen und ST_W/ST_H pflegen. Rueckgabe AL=1 bei
; Groessenaenderung (dann ist ein voller Aufbau faellig).
update_bounds:
 mov di,[ST_GSTATE]
 KCALL 440                       ; GrGetWinBounds -> AX,BX,CX,DX
 sub cx,ax
 sub dx,bx
 cmp cx,200
 jb .fallback_w
 cmp cx,2048
 ja .fallback_w
 jmp .width_ok
.fallback_w:
 mov cx,480
.width_ok:
 cmp dx,240
 jb .fallback_h
 cmp dx,2048
 ja .fallback_h
 jmp .height_ok
.fallback_h:
 mov dx,540
.height_ok:
 xor al,al
 cmp cx,[ST_W]
 je .same_w
 mov al,1
.same_w:
 cmp dx,[ST_H]
 je .same_h
 mov al,1
.same_h:
 mov [ST_W],cx
 mov [ST_H],dx
 ret

; Teil-Redraw: nur vorgemerkte Bereiche. Voller Aufbau nur bei
; DIRTY_FULL, Groessenaenderung oder wenn Zellen unter einem
; Overlay (Titel/Pause/Sieg/Niederlage) geaendert wurden.
redraw_window:
 cmp word [ST_WIN],0
 je .done
 cmp byte [ST_DIRTY],0
 je .done                        ; nichts geaendert: kein Flackern
 mov di,[ST_WIN]
 KCALL 211
 mov [ST_GSTATE],di
 call update_bounds
 test al,al
 jnz .full
 test byte [ST_DIRTY],DIRTY_FULL
 jnz .full
 cmp byte [ST_STATE],GS_PLAY
 je .partial
 test byte [ST_DIRTY],DIRTY_CELLS|DIRTY_BOARD
 jnz .full
.partial:
 test byte [ST_DIRTY],DIRTY_BOARD
 jz .cells
 call draw_board                 ; alle Zellen + Rahmen
 jmp .hud
.cells:
 test byte [ST_DIRTY],DIRTY_CELLS
 jz .hud
 call draw_dirty_cells           ; nur geaenderte Zellen
 call draw_frames
.hud:
 test byte [ST_DIRTY],DIRTY_HUD
 jz .bottom
 call draw_hud
.bottom:
 test byte [ST_DIRTY],DIRTY_BOTTOM
 jz .flash
 call draw_bottom
.flash:
 test byte [ST_DIRTY],DIRTY_FLASH
 jz .clear
 call draw_flash_border
.clear:
 mov byte [ST_DIRTY],0
 mov si,ST_DIRTY_MASK
 call mask_clear
 jmp .destroy
.full:
 call draw_all                   ; raeumt Dirty-Zustand selbst
.destroy:
 mov di,[ST_GSTATE]
 KCALL 212
.done:
 ret

; ------------------------------------------------------------------ Zufall
; LCG wie in den Host-Tests, Rueckgabe AL. Zerstoert AX/BX.
rand:
 mov ax,[ST_RNG]
 mov bx,251
 mul bx
 add ax,11
 mov [ST_RNG],ax
 mov al,ah
 ret

; BL = Obergrenze -> AL = Zufall 0..BL-1
rand_below:
 push bx
 call rand
 pop bx
 xor ah,ah
 div bl                          ; AH = Rest
 mov al,ah
 ret

; ------------------------------------------------------------- PC-Lautsprecher
speaker_beep:                    ; AX = Teiler (1193182/Frequenz)
 push ax
 push cx
 mov al,0xb6
 out 0x43,al
 pop cx
 pop ax
 out 0x42,al
 mov al,ah
 out 0x42,al
 in al,0x61
 or al,0x03
 out 0x61,al
 mov ax,2
 KCALL 184
 in al,0x61
 and al,0xfc
 out 0x61,al
 ret

beep_hit:
%if USE_SPEAKER_BEEP
 mov ax,2712                     ; ca. 440 Hz
 call speaker_beep
%endif
 ret

beep_good:
%if USE_SPEAKER_BEEP
 mov ax,1356                     ; ca. 880 Hz
 call speaker_beep
%endif
 ret

beep_bad:
%if USE_SPEAKER_BEEP
 mov ax,5424                     ; ca. 220 Hz
 call speaker_beep
%endif
 ret

; ------------------------------------------------------------ Feld-Zugriffe
; get_cell: AL = Index 0..63 -> AL = Wert. Erhaelt BX/CX/DX/SI/DI/BP.
get_cell:
 push bx
 push cx
 mov cl,al
 shr al,1
 xor ah,ah
 mov bx,ax
 mov al,[BOARD+bx]
 test cl,1
 jz .low
 mov cl,4
 shr al,cl
.low:
 and al,15
 pop cx
 pop bx
 ret

; set_cell: AL = Index, BL = Wert. Erhaelt alle Register ausser AX.
set_cell:
 push bx
 push cx
 push si
 mov cl,al
 shr al,1
 xor ah,ah
 mov si,ax
 mov al,[BOARD+si]
 test cl,1
 jnz .high
 and al,0xf0
 or al,bl
 jmp .store
.high:
 and al,0x0f
 shl bl,1
 shl bl,1
 shl bl,1
 shl bl,1
 or al,bl
.store:
 mov [BOARD+si],al
 pop si
 pop cx
 pop bx
 ret

; bit_test: AL = Index, SI = Maskenbasis -> AL = 0/1. Erhaelt BX/CX/DX/SI/DI.
bit_test:
 push bx
 push cx
 mov cl,al
 and cl,7
 shr al,1
 shr al,1
 shr al,1
 xor ah,ah
 mov bx,ax
 mov al,[si+bx]
 shr al,cl
 and al,1
 pop cx
 pop bx
 ret

; bit_set: AL = Index, BL = 0/1, SI = Maskenbasis. Erhaelt alle Register.
bit_set:
 push ax
 push bx
 push cx
 push dx
 mov dl,bl
 mov cl,al
 and cl,7
 shr al,1
 shr al,1
 shr al,1
 xor ah,ah
 mov bx,ax
 mov al,[si+bx]
 mov ah,1
 shl ah,cl
 test dl,dl
 jz .clear
 or al,ah
 jmp .store
.clear:
 not ah
 and al,ah
.store:
 mov [si+bx],al
 pop dx
 pop cx
 pop bx
 pop ax
 ret

; mask_clear: SI = Maskenbasis, 8 Byte nullen. Erhaelt alle Register.
mask_clear:
 push bx
 xor bx,bx
.loop:
 mov byte [si+bx],0
 inc bx
 cmp bx,8
 jb .loop
 pop bx
 ret

; color_of: AL = Wert -> AL = Farbe 0..4 oder 255 (Krone).
color_of:
 cmp al,CROWN
 je .none
 cmp al,10
 jb .low
 sub al,10
 ret
.low:
 cmp al,5
 jb .done
 sub al,5
.done:
 ret
.none:
 mov al,255
 ret

; cell_color: AL = Index -> AL = Farbe oder 255. Erhaelt BX/CX/DX/SI/DI.
cell_color:
 call get_cell
 jmp color_of

; is_crate: AL = Index -> AL = 0/1
is_crate:
 push si
 mov si,CRATES
 call bit_test
 pop si
 ret

; ------------------------------------------------------------------ Spielstart
reset_game:
 mov byte [ST_LEVEL],1
 mov word [ST_SCORE],0
 call setup_level
 mov byte [ST_STATE],GS_TITLE
 or byte [ST_DIRTY],DIRTY_FULL
 ret

; Level aus der Tabelle einrichten und Feld erzeugen (ohne Start-Treffer,
; mit mindestens einem moeglichen Zug).
setup_level:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Index
 xor ax,ax
 push ax                         ; [bp-4] Versuche
 xor bh,bh
 mov bl,[ST_LEVEL]
 dec bx
 mov ax,bx
 mov bx,6
 mul bx
 mov si,ax
 mov al,[cs:levels+si]
 mov [ST_MOVES],al
 mov al,[cs:levels+si+1]
 mov [ST_GOAL_TYPE],al
 mov al,[cs:levels+si+2]
 mov [ST_GOAL_TGT],al
 mov al,[cs:levels+si+3]
 mov [ST_GOAL_COL],al
 mov al,[cs:levels+si+4]
 mov [ST_TMP3],al               ; Kistenanzahl
 mov al,[cs:levels+si+5]
 mov [ST_TMP4],al               ; Sternanzahl
 mov byte [ST_GOAL_PROG],0
 mov byte [ST_CURSOR],27
 mov byte [ST_SELECTED],255
 mov byte [ST_MSG],0
 mov byte [ST_MSG_TTL],0
 mov byte [ST_FLASH],0
 mov byte [ST_HINT_A],255
 mov byte [ST_HINT_B],255
 or byte [ST_DIRTY],DIRTY_FULL   ; neues Feld: voller Aufbau
 mov si,CRATES
 call mask_clear
 mov si,STARS
 call mask_clear
 mov word [bp-2],0
.fill:
 mov bl,5
 call rand_below                 ; AL = Farbe
 mov [ST_TMP1],al
 mov ax,[bp-2]
 and al,7
 cmp al,2
 jb .check_up
 mov ax,[bp-2]
 dec ax
 call cell_color
 cmp al,[ST_TMP1]
 jne .check_up
 mov ax,[bp-2]
 sub ax,2
 call cell_color
 cmp al,[ST_TMP1]
 je .fill                        ; Dreier waagerecht vermeiden
.check_up:
 cmp word [bp-2],16
 jb .place
 mov ax,[bp-2]
 sub ax,8
 call cell_color
 cmp al,[ST_TMP1]
 jne .place
 mov ax,[bp-2]
 sub ax,16
 call cell_color
 cmp al,[ST_TMP1]
 je .fill                        ; Dreier senkrecht vermeiden
.place:
 mov ax,[bp-2]
 mov bl,[ST_TMP1]
 call set_cell
 inc word [bp-2]
 cmp word [bp-2],64
 jb .fill
 ; Kisten und Sterne zufaellig verteilen (nicht ueberlappend)
 mov al,[ST_TMP3]
 mov si,CRATES
 call place_mask
 mov al,[ST_TMP4]
 mov si,STARS
 call place_mask
 call find_move
 cmp byte [ST_HINT_A],255
 jne .done
 call shuffle_board
.done:
 mov byte [ST_STATE],GS_PLAY
 add sp,4
 pop bp
 ret

; place_mask: AL = Anzahl, SI = Zielmaske. Kisten/Sterne meiden einander.
place_mask:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] noch zu setzen (low)
 push si                         ; [bp-4] Maske
 xor ax,ax
 push ax                         ; [bp-6] Versuche
.loop:
 cmp byte [bp-2],0
 je .done
 cmp word [bp-6],500
 jae .done
 inc word [bp-6]
 mov bl,64
 call rand_below
 mov [ST_TMP1],al
 call is_crate
 test al,al
 jnz .loop
 mov al,[ST_TMP1]
 push si
 mov si,STARS
 call bit_test
 pop si
 test al,al
 jnz .loop
 mov al,[ST_TMP1]
 mov bl,1
 mov si,[bp-4]
 call bit_set
 dec byte [bp-2]
 jmp .loop
.done:
 add sp,6
 pop bp
 ret

start_play:
 or byte [ST_DIRTY],DIRTY_FULL   ; Zustandswechsel: voller Aufbau
 cmp byte [ST_STATE],GS_WIN
 je .next
 cmp byte [ST_STATE],GS_PAUSE
 je .resume
 cmp byte [ST_STATE],GS_OVER
 je .retry
 cmp byte [ST_STATE],GS_TITLE
 jne .done
 mov byte [ST_STATE],GS_PLAY
 ret
.next:
 cmp byte [ST_LEVEL],10
 jae .campaign_done
 inc byte [ST_LEVEL]
 call setup_level
 ret
.campaign_done:
 call reset_game
 mov byte [ST_STATE],GS_PLAY
 ret
.retry:
 call setup_level                ; gleiches Level, Punkte bleiben
 ret
.resume:
 mov byte [ST_STATE],GS_PLAY
.done:
 ret

; ------------------------------------------------------------ Match-Erkennung
; find_matches: CLEAR-Maske fuellen, ST_BEST_* = laengster Lauf.
; Rueckgabe AL = 1 wenn mindestens ein Dreier.
find_matches:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] x
 push ax                         ; [bp-4] y
 push ax                         ; [bp-6] Lauf
 push ax                         ; [bp-8] Farbe
 mov si,CLEAR
 call mask_clear
 mov byte [ST_BEST_LEN],0
 mov word [bp-4],0
.row_y:
 mov word [bp-2],0
.row_x:
 cmp word [bp-2],8
 jae .row_next
 mov ax,[bp-4]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]                   ; Index
 mov [ST_TMP1],al
 call is_crate
 test al,al
 jnz .row_skip1
 mov al,[ST_TMP1]
 call cell_color
 cmp al,255
 je .row_skip1
 mov [bp-8],ax
 mov word [bp-6],1
.row_run:
 mov ax,[bp-2]
 add ax,[bp-6]
 cmp ax,8
 jae .row_mark
 mov bx,[bp-4]
 shl bx,1
 shl bx,1
 shl bx,1
 add ax,bx
 mov [ST_TMP2],al
 call is_crate
 test al,al
 jnz .row_mark
 mov al,[ST_TMP2]
 call cell_color
 cmp ax,[bp-8]
 jne .row_mark
 inc word [bp-6]
 jmp .row_run
.row_mark:
 cmp word [bp-6],3
 jb .row_advance
 xor cx,cx
.row_mark_loop:
 cmp cx,[bp-6]
 jae .row_best
 mov ax,[bp-4]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 add ax,cx
 push cx
 mov si,CLEAR
 mov bl,1
 call bit_set
 pop cx
 inc cx
 jmp .row_mark_loop
.row_best:
 mov ax,[bp-6]
 cmp al,[ST_BEST_LEN]
 jbe .row_advance
 mov [ST_BEST_LEN],al
 mov byte [ST_BEST_HORIZ],1
 mov ax,[bp-4]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov [ST_BEST_START],al
.row_advance:
 mov ax,[bp-6]
 add [bp-2],ax
 jmp .row_x
.row_skip1:
 inc word [bp-2]
 jmp .row_x
.row_next:
 inc word [bp-4]
 cmp word [bp-4],8
 jb .row_y
 ; Spalten
 mov word [bp-2],0
.col_x:
 mov word [bp-4],0
.col_y:
 cmp word [bp-4],8
 jae .col_next
 mov ax,[bp-4]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov [ST_TMP1],al
 call is_crate
 test al,al
 jnz .col_skip1
 mov al,[ST_TMP1]
 call cell_color
 cmp al,255
 je .col_skip1
 mov [bp-8],ax
 mov word [bp-6],1
.col_run:
 mov ax,[bp-4]
 add ax,[bp-6]
 cmp ax,8
 jae .col_mark
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov [ST_TMP2],al
 call is_crate
 test al,al
 jnz .col_mark
 mov al,[ST_TMP2]
 call cell_color
 cmp ax,[bp-8]
 jne .col_mark
 inc word [bp-6]
 jmp .col_run
.col_mark:
 cmp word [bp-6],3
 jb .col_advance
 xor cx,cx
.col_mark_loop:
 cmp cx,[bp-6]
 jae .col_best
 mov ax,[bp-4]
 add ax,cx
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 push cx
 mov si,CLEAR
 mov bl,1
 call bit_set
 pop cx
 inc cx
 jmp .col_mark_loop
.col_best:
 mov ax,[bp-6]
 cmp al,[ST_BEST_LEN]
 jbe .col_advance
 mov [ST_BEST_LEN],al
 mov byte [ST_BEST_HORIZ],0
 mov ax,[bp-4]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov [ST_BEST_START],al
.col_advance:
 mov ax,[bp-6]
 add [bp-4],ax
 jmp .col_y
.col_skip1:
 inc word [bp-4]
 jmp .col_y
.col_next:
 inc word [bp-2]
 cmp word [bp-2],8
 jb .col_x
 xor al,al
 cmp byte [ST_BEST_LEN],3
 jb .done
 mov al,1
.done:
 add sp,8
 pop bp
 ret

; match_at: AL = Index -> AL = 1 wenn Zelle Teil eines Dreiers.
match_at:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Index
 xor ax,ax
 push ax                         ; [bp-4] Farbe
 push ax                         ; [bp-6] Zaehler
 mov al,[bp-2]
 call is_crate
 test al,al
 jnz .no
 mov al,[bp-2]
 call cell_color
 cmp al,255
 je .no
 mov [bp-4],ax
 ; waagerecht zaehlen
 mov word [bp-6],1
 mov ax,[bp-2]
 and al,7
 mov [ST_TMP1],al                ; x
.left:
 cmp byte [ST_TMP1],0
 je .right_init
 dec byte [ST_TMP1]
 mov ax,[bp-2]
 and al,0xf8
 xor ah,ah
 xor bh,bh
 mov bl,[ST_TMP1]
 add ax,bx
 mov [ST_TMP2],al
 call is_crate
 test al,al
 jnz .right_init
 mov al,[ST_TMP2]
 call cell_color
 cmp ax,[bp-4]
 jne .right_init
 inc word [bp-6]
 jmp .left
.right_init:
 mov ax,[bp-2]
 and al,7
 mov [ST_TMP1],al
.right:
 cmp byte [ST_TMP1],7
 jae .check_h
 inc byte [ST_TMP1]
 mov ax,[bp-2]
 and al,0xf8
 xor ah,ah
 xor bh,bh
 mov bl,[ST_TMP1]
 add ax,bx
 mov [ST_TMP2],al
 call is_crate
 test al,al
 jnz .check_h
 mov al,[ST_TMP2]
 call cell_color
 cmp ax,[bp-4]
 jne .check_h
 inc word [bp-6]
 jmp .right
.check_h:
 cmp word [bp-6],3
 jae .yes
 ; senkrecht zaehlen
 mov word [bp-6],1
 mov ax,[bp-2]
 shr al,1
 shr al,1
 shr al,1
 mov [ST_TMP1],al                ; y
.up:
 cmp byte [ST_TMP1],0
 je .down_init
 dec byte [ST_TMP1]
 mov al,[ST_TMP1]
 xor ah,ah
 shl ax,1
 shl ax,1
 shl ax,1
 mov bx,[bp-2]
 and bx,7
 add ax,bx
 mov [ST_TMP2],al
 call is_crate
 test al,al
 jnz .down_init
 mov al,[ST_TMP2]
 call cell_color
 cmp ax,[bp-4]
 jne .down_init
 inc word [bp-6]
 jmp .up
.down_init:
 mov ax,[bp-2]
 shr al,1
 shr al,1
 shr al,1
 mov [ST_TMP1],al
.down:
 cmp byte [ST_TMP1],7
 jae .check_v
 inc byte [ST_TMP1]
 mov al,[ST_TMP1]
 xor ah,ah
 shl ax,1
 shl ax,1
 shl ax,1
 mov bx,[bp-2]
 and bx,7
 add ax,bx
 mov [ST_TMP2],al
 call is_crate
 test al,al
 jnz .check_v
 mov al,[ST_TMP2]
 call cell_color
 cmp ax,[bp-4]
 jne .check_v
 inc word [bp-6]
 jmp .down
.check_v:
 cmp word [bp-6],3
 jae .yes
.no:
 xor al,al
 jmp .done
.yes:
 mov al,1
.done:
 add sp,6
 pop bp
 ret

; swap_values: ST_SWAP_A/B Werte und Stern-Bits tauschen (Kisten bleiben).
swap_values:
 mov al,[ST_SWAP_A]
 call get_cell
 mov [ST_TMP1],al
 mov al,[ST_SWAP_B]
 call get_cell
 mov [ST_TMP2],al
 mov al,[ST_SWAP_A]
 mov bl,[ST_TMP2]
 call set_cell
 mov al,[ST_SWAP_B]
 mov bl,[ST_TMP1]
 call set_cell
 mov al,[ST_SWAP_A]
 mov si,STARS
 call bit_test
 mov [ST_TMP1],al
 mov al,[ST_SWAP_B]
 mov si,STARS
 call bit_test
 mov [ST_TMP2],al
 mov al,[ST_SWAP_A]
 mov bl,[ST_TMP2]
 mov si,STARS
 call bit_set
 mov al,[ST_SWAP_B]
 mov bl,[ST_TMP1]
 mov si,STARS
 call bit_set
 ret

; find_move: sucht einen gueltigen Tausch, setzt ST_HINT_A (255 = keiner)
; und ST_SWAP_A/B auf den gefundenen Zug.
find_move:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Index i
 push ax                         ; [bp-4] Nachbar j
 mov byte [ST_HINT_A],255
 mov word [bp-2],0
.loop_i:
 cmp word [bp-2],64
 jae .done
 mov ax,[bp-2]
 mov [ST_SWAP_A],al
 call is_crate
 test al,al
 jnz .next_i
 ; rechter Nachbar
 mov ax,[bp-2]
 and al,7
 cmp al,7
 jae .try_down
 mov ax,[bp-2]
 inc ax
 mov [bp-4],ax
 call .try_pair
 cmp byte [ST_HINT_A],255
 jne .done
.try_down:
 cmp word [bp-2],56
 jae .next_i
 mov ax,[bp-2]
 add ax,8
 mov [bp-4],ax
 call .try_pair
 cmp byte [ST_HINT_A],255
 jne .done
.next_i:
 inc word [bp-2]
 jmp .loop_i
.done:
 add sp,4
 pop bp
 ret
.try_pair:
 mov ax,[bp-4]
 mov [ST_SWAP_B],al
 call is_crate
 test al,al
 jnz .pair_no
 mov al,[ST_SWAP_A]
 call get_cell
 cmp al,5
 jae .pair_yes                   ; Spezialstein ist immer ein Zug
 mov al,[ST_SWAP_B]
 call get_cell
 cmp al,5
 jae .pair_yes
 call swap_values
 mov al,[ST_SWAP_A]
 call match_at
 mov [ST_TMP3],al
 mov al,[ST_SWAP_B]
 call match_at
 or al,[ST_TMP3]
 mov [ST_TMP3],al
 call swap_values                ; zuruecktauschen
 cmp byte [ST_TMP3],0
 je .pair_no
.pair_yes:
 mov al,[ST_SWAP_A]
 mov [ST_HINT_A],al
.pair_no:
 ret

; shuffle_board: normale Steine per Zufallstausch mischen, bis kein
; Start-Treffer vorliegt und ein Zug moeglich ist (max. 100 Versuche).
shuffle_board:
 or byte [ST_DIRTY],DIRTY_BOARD  ; gemischt: alle Zellen neu
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Versuch
 push ax                         ; [bp-4] Tauschzaehler
 mov word [bp-2],0
.attempt:
 cmp word [bp-2],100
 jae .done
 mov word [bp-4],0
.swaps:
 cmp word [bp-4],128
 jae .check
 inc word [bp-4]
 mov bl,64
 call rand_below
 mov [ST_SWAP_A],al
 call is_crate
 test al,al
 jnz .swaps
 mov al,[ST_SWAP_A]
 call get_cell
 cmp al,5
 jae .swaps                      ; Spezialsteine bleiben liegen
 mov bl,64
 call rand_below
 mov [ST_SWAP_B],al
 call is_crate
 test al,al
 jnz .swaps
 mov al,[ST_SWAP_B]
 call get_cell
 cmp al,5
 jae .swaps
 call swap_values
 jmp .swaps
.check:
 call find_matches
 test al,al
 jnz .retry
 call find_move
 cmp byte [ST_HINT_A],255
 jne .done
.retry:
 inc word [bp-2]
 jmp .attempt
.done:
 add sp,4
 pop bp
 ret

; ------------------------------------------------------------ Aufloesung
; near_clear: AL = Index -> AL = 1 wenn Zelle oder Nachbar in CLEAR.
near_clear:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Index
 mov al,[bp-2]
 mov si,CLEAR
 call bit_test
 test al,al
 jnz .yes
 mov ax,[bp-2]
 and al,7
 mov [ST_TMP3],al                ; x
 mov ax,[bp-2]
 shr al,1
 shr al,1
 shr al,1
 mov [ST_TMP4],al                ; y
 cmp byte [ST_TMP3],0
 je .right
 mov ax,[bp-2]
 dec ax
 mov si,CLEAR
 call bit_test
 test al,al
 jnz .yes
.right:
 cmp byte [ST_TMP3],7
 jae .up
 mov ax,[bp-2]
 inc ax
 mov si,CLEAR
 call bit_test
 test al,al
 jnz .yes
.up:
 cmp byte [ST_TMP4],0
 je .down
 mov ax,[bp-2]
 sub ax,8
 mov si,CLEAR
 call bit_test
 test al,al
 jnz .yes
.down:
 cmp byte [ST_TMP4],7
 jae .no
 mov ax,[bp-2]
 add ax,8
 mov si,CLEAR
 call bit_test
 test al,al
 jnz .yes
.no:
 xor al,al
 jmp .done
.yes:
 mov al,1
.done:
 add sp,2
 pop bp
 ret

; expand_specials: Raketen/Kronen in oder neben CLEAR ausloesen, Ketten
; ueber TRIG-Maske abarbeiten, bis sich nichts mehr aendert.
expand_specials:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Index
 push ax                         ; [bp-4] geaendert
 mov si,TRIG
 call mask_clear
.again:
 mov word [bp-4],0
 mov word [bp-2],0
.loop:
 cmp word [bp-2],64
 jae .check_again
 mov ax,[bp-2]
 call is_crate
 test al,al
 jnz .next
 mov ax,[bp-2]
 call get_cell
 cmp al,5
 jb .next
 mov [ST_TMP1],al                ; Spezialwert
 mov ax,[bp-2]
 mov si,TRIG
 call bit_test
 test al,al
 jnz .next
 mov ax,[bp-2]
 call near_clear
 test al,al
 jz .next
 mov ax,[bp-2]
 mov si,TRIG
 mov bl,1
 call bit_set
 mov word [bp-4],1
 cmp byte [ST_TMP1],10
 jb .row
 cmp byte [ST_TMP1],15
 jb .col
 ; Krone: 3x3 raeumen
 mov ax,[bp-2]
 and al,7
 mov [ST_TMP3],al
 mov ax,[bp-2]
 shr al,1
 shr al,1
 shr al,1
 mov [ST_TMP4],al
 mov byte [ST_TMP5],0            ; dy+1
.crown_y:
 cmp byte [ST_TMP5],3
 jae .next
 mov byte [ST_TMP6],0            ; dx+1
.crown_x:
 cmp byte [ST_TMP6],3
 jae .crown_y_next
 mov al,[ST_TMP3]
 add al,[ST_TMP6]
 dec al
 cmp al,8
 jae .crown_x_next               ; unsigned: -1 wird 255
 mov [ST_TMP7],al
 mov al,[ST_TMP4]
 add al,[ST_TMP5]
 dec al
 cmp al,8
 jae .crown_x_next
 xor ah,ah
 shl ax,1
 shl ax,1
 shl ax,1
 xor bh,bh
 mov bl,[ST_TMP7]
 add ax,bx
 mov si,CLEAR
 mov bl,1
 call bit_set
.crown_x_next:
 inc byte [ST_TMP6]
 jmp .crown_x
.crown_y_next:
 inc byte [ST_TMP5]
 jmp .crown_y
.row:
 mov ax,[bp-2]
 and al,0xf8
 mov [ST_TMP3],al
 xor cx,cx
.row_loop:
 cmp cx,8
 jae .next
 xor ah,ah
 mov al,[ST_TMP3]
 add ax,cx
 push cx
 mov si,CLEAR
 mov bl,1
 call bit_set
 pop cx
 inc cx
 jmp .row_loop
.col:
 mov ax,[bp-2]
 and al,7
 mov [ST_TMP3],al
 xor cx,cx
.col_loop:
 cmp cx,8
 jae .next
 mov ax,cx
 shl ax,1
 shl ax,1
 shl ax,1
 xor bh,bh
 mov bl,[ST_TMP3]
 add ax,bx
 push cx
 mov si,CLEAR
 mov bl,1
 call bit_set
 pop cx
 inc cx
 jmp .col_loop
.next:
 inc word [bp-2]
 jmp .loop
.check_again:
 cmp word [bp-4],0
 jne .again
 add sp,4
 pop bp
 ret

; apply_clear: CLEAR-Zellen werten, Kisten/Sterne/Ziele buchen,
; Schwerkraft und Nachschub von oben. ST_CASCADE = Punkte-Multiplikator.
apply_clear:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Index / x
 push ax                         ; [bp-4] y
 push ax                         ; [bp-6] Schreib-y
 ; Kisten treffen (direkt oder Nachbar einer geraeumten Zelle)
 mov word [bp-2],0
.crate_loop:
 cmp word [bp-2],64
 jae .gems
 mov ax,[bp-2]
 call is_crate
 test al,al
 jz .crate_next
 mov ax,[bp-2]
 call near_clear
 test al,al
 jz .crate_next
 mov ax,[bp-2]
 mov si,CRATES
 xor bl,bl
 call bit_set
 mov ax,[bp-2]
 call mark_cell                  ; Kiste weg: Zelle neu zeichnen
 add word [ST_SCORE],50
 cmp byte [ST_GOAL_TYPE],1
 jne .crate_next
 inc byte [ST_GOAL_PROG]
.crate_next:
 inc word [bp-2]
 jmp .crate_loop
.gems:
 mov word [bp-2],0
.gem_loop:
 cmp word [bp-2],64
 jae .gravity
 mov ax,[bp-2]
 mov si,CLEAR
 call bit_test
 test al,al
 jz .gem_next
 mov ax,[bp-2]
 call cell_color
 cmp al,255
 je .star
 mov [ST_TMP1],al
 xor ah,ah
 mov al,[ST_CASCADE]
 mov bx,10
 mul bx
 add [ST_SCORE],ax
 cmp byte [ST_GOAL_TYPE],0
 jne .star
 mov al,[ST_TMP1]
 cmp al,[ST_GOAL_COL]
 jne .star
 inc byte [ST_GOAL_PROG]
.star:
 mov ax,[bp-2]
 mov si,STARS
 call bit_test
 test al,al
 jz .gem_next
 mov ax,[bp-2]
 mov si,STARS
 xor bl,bl
 call bit_set
 add word [ST_SCORE],100
 cmp byte [ST_GOAL_TYPE],2
 jne .gem_next
 inc byte [ST_GOAL_PROG]
.gem_next:
 inc word [bp-2]
 jmp .gem_loop
 ; Geaenderte Zellen vormerken: je Spalte von oben bis zur
 ; untersten geraeumten Zelle (Schwerkraft/Nachschub). Kaskaden
 ; sammeln ihre Zellen so in ST_DIRTY_MASK, der Rest des Bretts
 ; bleibt stehen.
 mov word [bp-2],0               ; x
.mark_x:
 cmp word [bp-2],8
 jae .gravity
 mov word [bp-6],0xffff          ; unterste geraeumte Zeile
 mov word [bp-4],0               ; y
.mark_y:
 cmp word [bp-4],8
 jae .mark_col
 mov ax,[bp-4]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov si,CLEAR
 call bit_test
 test al,al
 jz .mark_y_next
 mov ax,[bp-4]
 mov [bp-6],ax
.mark_y_next:
 inc word [bp-4]
 jmp .mark_y
.mark_col:
 cmp word [bp-6],0xffff
 je .mark_x_next
 mov word [bp-4],0
.mark_cell_loop:
 mov ax,[bp-4]
 cmp ax,[bp-6]
 ja .mark_x_next
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 call mark_cell
 inc word [bp-4]
 jmp .mark_cell_loop
.mark_x_next:
 inc word [bp-2]
 jmp .mark_x
.gravity:
 mov word [bp-2],0               ; x
.col_loop:
 cmp word [bp-2],8
 jae .done
 mov word [bp-6],7               ; Schreib-y
 mov word [bp-4],7               ; Lese-y
.read_loop:
 cmp word [bp-4],0
 jl .refill
 mov ax,[bp-4]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov [ST_TMP1],al                ; Quellindex
 mov si,CLEAR
 call bit_test
 test al,al
 jnz .read_next                  ; geraeumt: ueberspringen
 mov ax,[bp-6]
 cmp ax,[bp-4]
 je .keep
 ; Wert, Stern- und Kisten-Bit ans Ziel kopieren
 mov al,[ST_TMP1]
 call get_cell
 mov [ST_TMP2],al
 mov al,[ST_TMP1]
 mov si,STARS
 call bit_test
 mov [ST_TMP3],al
 mov al,[ST_TMP1]
 call is_crate
 mov [ST_TMP4],al
 mov ax,[bp-6]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov [ST_TMP5],al                ; Zielindex
 mov bl,[ST_TMP2]
 call set_cell
 mov al,[ST_TMP5]
 mov bl,[ST_TMP3]
 mov si,STARS
 call bit_set
 mov al,[ST_TMP5]
 mov bl,[ST_TMP4]
 mov si,CRATES
 call bit_set
.keep:
 dec word [bp-6]
.read_next:
 dec word [bp-4]
 jmp .read_loop
.refill:
 cmp word [bp-6],0
 jl .col_next
 mov ax,[bp-6]
 shl ax,1
 shl ax,1
 shl ax,1
 add ax,[bp-2]
 mov [ST_TMP1],al
 mov bl,5
 call rand_below
 mov bl,al
 mov al,[ST_TMP1]
 call set_cell
 mov al,[ST_TMP1]
 mov si,STARS
 xor bl,bl
 call bit_set
 mov al,[ST_TMP1]
 mov si,CRATES
 xor bl,bl
 call bit_set
 dec word [bp-6]
 jmp .refill
.col_next:
 inc word [bp-2]
 jmp .col_loop
.done:
 add sp,6
 pop bp
 ret

; in_best_run: AL = Index -> AL = 1 wenn Zelle im laengsten Lauf liegt.
in_best_run:
 mov [ST_TMP3],al
 cmp byte [ST_BEST_HORIZ],0
 je .vert
 mov al,[ST_TMP3]
 shr al,1
 shr al,1
 shr al,1
 mov [ST_TMP4],al
 mov al,[ST_BEST_START]
 shr al,1
 shr al,1
 shr al,1
 cmp al,[ST_TMP4]
 jne .no
 mov al,[ST_TMP3]
 and al,7
 mov [ST_TMP4],al
 mov al,[ST_BEST_START]
 and al,7
 cmp [ST_TMP4],al
 jb .no
 add al,[ST_BEST_LEN]
 cmp [ST_TMP4],al
 jae .no
 jmp .yes
.vert:
 mov al,[ST_TMP3]
 and al,7
 mov [ST_TMP4],al
 mov al,[ST_BEST_START]
 and al,7
 cmp al,[ST_TMP4]
 jne .no
 mov al,[ST_TMP3]
 shr al,1
 shr al,1
 shr al,1
 mov [ST_TMP4],al
 mov al,[ST_BEST_START]
 shr al,1
 shr al,1
 shr al,1
 cmp [ST_TMP4],al
 jb .no
 add al,[ST_BEST_LEN]
 cmp [ST_TMP4],al
 jae .no
.yes:
 mov al,1
 ret
.no:
 xor al,al
 ret

; resolve: Kaskaden abarbeiten, Spezialsteine bei 4er/5er erzeugen.
resolve:
 mov byte [ST_CASCADE],1
.loop:
 cmp byte [ST_CASCADE],20
 ja .done
 call find_matches
 test al,al
 jz .done
 mov byte [ST_CREATE_IDX],255
 cmp byte [ST_BEST_LEN],4
 jb .expand
 ; Erzeugungszelle: Tauschzelle im Lauf bevorzugen, sonst zweite Zelle
 mov al,[ST_BEST_START]
 cmp byte [ST_BEST_HORIZ],0
 je .vert_step
 inc al
 jmp .default_idx
.vert_step:
 add al,8
.default_idx:
 mov [ST_CREATE_IDX],al
 mov al,[ST_SWAP_A]
 call in_best_run
 test al,al
 jz .try_b
 mov al,[ST_SWAP_A]
 mov [ST_CREATE_IDX],al
 jmp .create_val
.try_b:
 mov al,[ST_SWAP_B]
 call in_best_run
 test al,al
 jz .create_val
 mov al,[ST_SWAP_B]
 mov [ST_CREATE_IDX],al
.create_val:
 cmp byte [ST_BEST_LEN],5
 jae .crown
 mov al,[ST_CREATE_IDX]
 call cell_color
 cmp byte [ST_BEST_HORIZ],0
 je .row_rocket
 add al,10                       ; waagerechter Lauf -> Spaltenrakete
 jmp .store_val
.row_rocket:
 add al,5                        ; senkrechter Lauf -> Zeilenrakete
 jmp .store_val
.crown:
 mov al,CROWN
.store_val:
 mov [ST_CREATE_VAL],al
.expand:
 call expand_specials
 call apply_clear
 cmp byte [ST_CREATE_IDX],255
 je .next_cascade
 mov al,[ST_CREATE_IDX]
 mov bl,[ST_CREATE_VAL]
 call set_cell
 mov al,[ST_CREATE_IDX]
 mov si,CRATES
 xor bl,bl
 call bit_set
 mov al,[ST_CREATE_IDX]
 mov si,STARS
 xor bl,bl
 call bit_set
.next_cascade:
 mov byte [ST_FLASH],6
 call beep_hit
 inc byte [ST_CASCADE]
 jmp .loop
.done:
 ret

after_move:
 mov byte [ST_SELECTED],255
 or byte [ST_DIRTY],DIRTY_HUD    ; Zuege/Punkte/Ziel haben sich geaendert
 mov al,[ST_GOAL_PROG]
 cmp al,[ST_GOAL_TGT]
 jae .win
 cmp byte [ST_MOVES],0
 je .over
 call find_move
 cmp byte [ST_HINT_A],255
 jne .done
 call shuffle_board
 mov byte [ST_MSG],1
 mov byte [ST_MSG_TTL],45
 or byte [ST_DIRTY],DIRTY_BOTTOM
 call beep_good
.done:
 ret
.win:
 mov byte [ST_STATE],GS_WIN
 or byte [ST_DIRTY],DIRTY_FULL
 call beep_good
 ret
.over:
 mov byte [ST_STATE],GS_OVER
 or byte [ST_DIRTY],DIRTY_FULL
 call beep_bad
 ret

; try_swap: ST_SWAP_A/B sind Nachbarn. Ungueltiger Tausch kostet nichts.
try_swap:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Wert A
 push ax                         ; [bp-4] Wert B
 mov al,[ST_SWAP_A]              ; Auswahlrahmen dort loeschen
 call mark_cell
 mov al,[ST_SWAP_B]
 call mark_cell
 mov al,[ST_SWAP_A]
 call is_crate
 test al,al
 jnz .invalid
 mov al,[ST_SWAP_B]
 call is_crate
 test al,al
 jnz .invalid
 mov al,[ST_SWAP_A]
 call get_cell
 mov [bp-2],ax
 mov al,[ST_SWAP_B]
 call get_cell
 mov [bp-4],ax
 cmp byte [bp-2],CROWN
 je .crown
 cmp byte [bp-4],CROWN
 je .crown
 cmp byte [bp-2],5
 jae .rocket
 cmp byte [bp-4],5
 jae .rocket
 ; normaler Tausch
 call swap_values
 call find_matches
 test al,al
 jnz .valid
 call swap_values                ; zuruecknehmen
 jmp .invalid
.valid:
 dec byte [ST_MOVES]
 or byte [ST_DIRTY],DIRTY_HUD
 call resolve
 call after_move
 jmp .done
.rocket:
 dec byte [ST_MOVES]
 or byte [ST_DIRTY],DIRTY_HUD
 call swap_values
 mov si,CLEAR
 call mask_clear
 mov al,[ST_SWAP_A]
 mov si,CLEAR
 mov bl,1
 call bit_set
 mov al,[ST_SWAP_B]
 mov si,CLEAR
 mov bl,1
 call bit_set
 mov byte [ST_CASCADE],1
 call expand_specials
 call apply_clear
 call resolve
 call after_move
 jmp .done
.crown:
 dec byte [ST_MOVES]
 or byte [ST_DIRTY],DIRTY_HUD
 mov si,CLEAR
 call mask_clear
 mov al,[ST_SWAP_A]
 mov si,CLEAR
 mov bl,1
 call bit_set
 mov al,[ST_SWAP_B]
 mov si,CLEAR
 mov bl,1
 call bit_set
 cmp byte [bp-2],CROWN
 jne .crown_color_b
 cmp byte [bp-4],CROWN
 je .crown_all
 mov al,[bp-4]
 jmp .crown_color
.crown_color_b:
 mov al,[bp-2]
.crown_color:
 call color_of
 mov [ST_TMP1],al
 xor cx,cx
.crown_loop:
 cmp cx,64
 jae .crown_apply
 mov ax,cx
 push cx
 call cell_color
 pop cx
 cmp al,[ST_TMP1]
 jne .crown_next
 mov ax,cx
 push cx
 mov si,CLEAR
 mov bl,1
 call bit_set
 pop cx
.crown_next:
 inc cx
 jmp .crown_loop
.crown_all:
 xor cx,cx
.all_loop:
 cmp cx,64
 jae .crown_apply
 mov ax,cx
 push cx
 mov si,CLEAR
 mov bl,1
 call bit_set
 pop cx
 inc cx
 jmp .all_loop
.crown_apply:
 mov byte [ST_CASCADE],1
 call expand_specials
 call apply_clear
 call resolve
 call after_move
 jmp .done
.invalid:
 mov byte [ST_SELECTED],255
 mov byte [ST_MSG],2
 mov byte [ST_MSG_TTL],30
 or byte [ST_DIRTY],DIRTY_BOTTOM
 call beep_bad
.done:
 add sp,4
 pop bp
 ret

; select_cell: AL = angeklickte/Cursor-Zelle auswaehlen oder tauschen.
select_cell:
 mov [ST_TMP1],al
 push ax
 mov al,[ST_CURSOR]              ; alter Cursorrahmen weg
 call mark_cell
 cmp byte [ST_SELECTED],255
 je .marked
 mov al,[ST_SELECTED]            ; alter Auswahlrahmen weg
 call mark_cell
.marked:
 pop ax
 call mark_cell                  ; Zielzelle (Rahmen neu)
 cmp byte [ST_SELECTED],255
 je .select
 cmp al,[ST_SELECTED]
 je .deselect
 ; Nachbar? Differenz 1 in gleicher Zeile oder 8
 mov al,[ST_TMP1]
 sub al,[ST_SELECTED]
 cmp al,1
 je .check_row
 cmp al,255                      ; -1
 je .check_row
 cmp al,8
 je .swap
 cmp al,248                      ; -8
 je .swap
 jmp .select
.check_row:
 mov al,[ST_TMP1]
 shr al,1
 shr al,1
 shr al,1
 mov [ST_TMP2],al
 mov al,[ST_SELECTED]
 shr al,1
 shr al,1
 shr al,1
 cmp al,[ST_TMP2]
 jne .select
.swap:
 mov al,[ST_SELECTED]
 mov [ST_SWAP_A],al
 mov al,[ST_TMP1]
 mov [ST_SWAP_B],al
 mov [ST_CURSOR],al
 call try_swap
 ret
.select:
 mov al,[ST_TMP1]
 call is_crate
 test al,al
 jnz .crate
 mov al,[ST_TMP1]
 mov [ST_SELECTED],al
 mov [ST_CURSOR],al
 ret
.crate:
 mov byte [ST_MSG],2
 mov byte [ST_MSG_TTL],30
 or byte [ST_DIRTY],DIRTY_BOTTOM
 call beep_bad
 ret
.deselect:
 mov byte [ST_SELECTED],255
 ret

; --------------------------------------------------------------------- Eingabe
; Annahme spaeterer PC/GEOS-Versionen: CX=Zeichen (CL), DX=Flags
; (DL Bit 7 = Taste losgelassen).
; ACHTUNG (Johannes' Test + GeoWecker-Erfahrung): GeoWorks 1.2.8
; liefert Druck UND Loslassen beide als Zeichen, DL-Bit7 traegt nicht.
; Ohne Entprellung wirkt jede Taste doppelt: P/H schalten die Pause
; an und beim Loslassen gleich wieder aus, Leertaste/Eingabe hebt
; die Auswahl sofort wieder auf (bzw. waehlt nach Titel/Sieg eine
; Zelle aus), der Cursor springt zwei Felder, T/R laufen zweimal.
; Daher wie GeoWecker: dieselbe Taste (nach Grossschreibung, Pfeile
; 90h..93h unveraendert) innerhalb von 35 Hundertsteln nur einmal
; annehmen. Eine andere Taste geht sofort durch, bewusstes
; Wiederholen nach mehr als 0,35 s ebenfalls.
kbd_char:
 test dl,0x80
 jnz .done                       ; Loslassen ignorieren, falls markiert
 mov al,cl
 cmp al,'a'
 jb .upper
 cmp al,'z'
 ja .upper
 sub al,32
.upper:
%if USE_DOS_TIME
 mov bl,al                       ; Zeichen sichern
 push bx
 call now_cs                     ; ST_TMPW3 = jetzt (Hundertstel)
 pop bx
 cmp bl,[ST_LASTKEY]
 jne .key_accept
 mov ax,[ST_TMPW3]
 sub ax,[ST_LASTKEY_CS]
 mov dx,[ST_TMPW3+2]
 sbb dx,[ST_LASTKEY_CS+2]
 jnz .key_accept                 ; >655 Hundertstel oder Mitternacht
 cmp ax,35
 jb .done                        ; Loslass-Echo derselben Taste
.key_accept:
 mov [ST_LASTKEY],bl
 mov ax,[ST_TMPW3]
 mov [ST_LASTKEY_CS],ax
 mov ax,[ST_TMPW3+2]
 mov [ST_LASTKEY_CS+2],ax
 mov al,bl
%endif
 cmp al,0x93                     ; VC_LEFT (wie Schnecke-App)
 je .left
 cmp al,0x92                     ; VC_RIGHT
 je .right
 cmp al,0x90                     ; VC_UP
 je .up
 cmp al,0x91                     ; VC_DOWN
 je .down
 cmp al,'A'
 je .left
 cmp al,'J'
 je .left
 cmp al,'D'
 je .right
 cmp al,'L'
 je .right
 cmp al,'W'
 je .up
 cmp al,'I'                      ; IJKL wie dokumentiert: I hoch,
 je .up                          ; J links, K runter, L rechts
 cmp al,'S'                      ; (frueher fehlte I, K ging hoch)
 je .down
 cmp al,'K'
 je .down
 cmp al,' '
 je .action
 cmp al,13
 je .action
 cmp al,'P'
 je .pause
 cmp al,'H'
 je .pause
 cmp al,'R'
 je .restart
 cmp al,'T'
 je .hint
 jmp .done
.left:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 mov al,[ST_CURSOR]
 and al,7
 jz .done                        ; am Rand: nichts aendert sich
 mov al,[ST_CURSOR]
 call mark_cell
 dec byte [ST_CURSOR]
 jmp .redraw
.right:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 mov al,[ST_CURSOR]
 and al,7
 cmp al,7
 jae .done
 mov al,[ST_CURSOR]
 call mark_cell
 inc byte [ST_CURSOR]
 jmp .redraw
.up:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 cmp byte [ST_CURSOR],8
 jb .done
 mov al,[ST_CURSOR]
 call mark_cell
 sub byte [ST_CURSOR],8
 jmp .redraw
.down:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 cmp byte [ST_CURSOR],56
 jae .done
 mov al,[ST_CURSOR]
 call mark_cell
 add byte [ST_CURSOR],8
 jmp .redraw
.action:
 cmp byte [ST_STATE],GS_PLAY
 je .select
 call start_play
 jmp .redraw
.select:
 mov al,[ST_CURSOR]
 call select_cell
 jmp .redraw
.pause:
 cmp byte [ST_STATE],GS_PLAY
 je .pause_on
 cmp byte [ST_STATE],GS_PAUSE
 jne .done
 mov byte [ST_STATE],GS_PLAY
 or byte [ST_DIRTY],DIRTY_FULL   ; Overlay weg: Brett darunter neu
 jmp .redraw
.pause_on:
 mov byte [ST_STATE],GS_PAUSE
 or byte [ST_DIRTY],DIRTY_FULL
 jmp .redraw
.restart:
 cmp byte [ST_STATE],GS_TITLE
 je .restart_game
 call setup_level
 jmp .redraw
.restart_game:
 call reset_game
 mov byte [ST_STATE],GS_PLAY
 jmp .redraw
.hint:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 cmp byte [ST_MSG],3             ; alten Tipp-Rahmen loeschen
 jne .hint_find
 mov al,[ST_HINT_A]
 cmp al,255
 je .hint_old_b
 call mark_cell
.hint_old_b:
 mov al,[ST_HINT_B]
 cmp al,255
 je .hint_find
 call mark_cell
.hint_find:
 mov al,[ST_CURSOR]
 call mark_cell
 cmp byte [ST_SELECTED],255
 je .hint_search
 mov al,[ST_SELECTED]
 call mark_cell
.hint_search:
 call find_move
 cmp byte [ST_HINT_A],255
 je .redraw
 mov al,[ST_SWAP_B]
 mov [ST_HINT_B],al              ; B ueberlebt Textpuffer (s. ST_TBUF)
 mov al,[ST_HINT_A]
 mov [ST_CURSOR],al
 mov [ST_SELECTED],al
 call mark_cell
 mov al,[ST_HINT_B]
 call mark_cell
 mov byte [ST_MSG],3
 mov byte [ST_MSG_TTL],60
 or byte [ST_DIRTY],DIRTY_BOTTOM
.redraw:
 call redraw_window
.done:
 retf

%if USE_DOS_TIME
; now_cs: ST_TMPW3 (dd, FCh..FFh) = Hundertstel seit Mitternacht aus
; der DOS-Uhr (INT 21h AH=2Ch: CH=Std CL=Min DH=Sek DL=Hundertstel),
; Rechnung wie GeoWeckers compute_now_cs. ST_TMPW3/ST_TMPW4 sind
; Logik-Scratch und beim Tastendruck frei (Spiel ruht). Erhaelt
; BX/CX/DX, zerstoert AX.
now_cs:
 push bx
 push cx
 push dx
 mov ah,0x2c
 int 0x21
 push dx                         ; Sekunde/Hundertstel sichern
 xor ah,ah
 mov al,ch                       ; Stunde
 mov bx,60
 mul bx                          ; AX = Stunde*60
 xor ch,ch                       ; CX = Minute
 add ax,cx
 mov bx,60
 mul bx                          ; DX:AX = Sekunden seit Mitternacht
 mov bx,100
 push dx
 mul bx                          ; AX = low*100, DX = Uebertrag
 mov [ST_TMPW3],ax
 mov cx,dx
 pop ax                          ; AX = high
 mul bx                          ; AX = high*100
 add ax,cx
 mov [ST_TMPW3+2],ax
 pop dx                          ; DH=Sekunde, DL=Hundertstel
 xor ah,ah
 mov al,dh
 mov bx,100
 mul bx
 add [ST_TMPW3],ax
 adc word [ST_TMPW3+2],0
 xor ah,ah
 mov al,dl
 add [ST_TMPW3],ax
 adc word [ST_TMPW3+2],0
 pop dx
 pop cx
 pop bx
 ret
%endif

; Annahme: CX=x, DX=y der Auswahl in Fensterpixeln.
start_select:
 cmp byte [ST_STATE],GS_PLAY
 je .click
 call start_play
 jmp .redraw
.click:
 push bp
 mov bp,sp
 push cx                         ; [bp-2] x Pixel
 push dx                         ; [bp-4] y Pixel
 mov ax,[bp-2]
 mov cx,256
 mul cx
 mov cx,[ST_W]
 cmp cx,0
 je .click_done
 div cx                          ; AX = logisch x
 cmp ax,BOARD_X
 jb .click_done
 cmp ax,BOARD_X+192
 jae .click_done
 sub ax,BOARD_X
 mov bx,CELL
 xor dx,dx
 div bx                          ; AX = Spalte
 mov [ST_TMP1],al
 mov ax,[bp-4]
 mov cx,256
 mul cx
 mov cx,[ST_H]
 cmp cx,0
 je .click_done
 div cx                          ; AX = logisch y
 cmp ax,BOARD_Y
 jb .click_done
 cmp ax,BOARD_Y+192
 jae .click_done
 sub ax,BOARD_Y
 mov bx,CELL
 xor dx,dx
 div bx                          ; AX = Zeile
 shl ax,1
 shl ax,1
 shl ax,1
 xor bh,bh
 mov bl,[ST_TMP1]
 add ax,bx
 push ax
 mov al,[ST_CURSOR]
 call mark_cell                  ; alter Cursorrahmen weg
 pop ax
 mov [ST_CURSOR],al
 call select_cell
.click_done:
 add sp,4
 pop bp
.redraw:
 call redraw_window
 retf
set_color:                        ; AL = Palettenindex (Flaeche)
 push ax
 push bx
 push cx
 push dx
 push si
 push bp
 push di
 xor ah,ah
 mov di,[ST_GSTATE]        ; GState-Handle frisch laden
 KCALL 355                       ; GrSetAreaColor
 pop di
 pop bp
 pop si
 pop dx
 pop cx
 pop bx
 pop ax
 ret

set_line_color:                   ; AL = Palettenindex (Linie)
 push ax
 push bx
 push cx
 push dx
 push si
 push bp
 push di
 xor ah,ah
 mov di,[ST_GSTATE]        ; GState-Handle frisch laden
 KCALL 346                       ; GrSetLineColor
 pop di
 pop bp
 pop si
 pop dx
 pop cx
 pop bx
 pop ax
 ret

fill_rect:                        ; AX=x BX=y CX=Breite DX=Hoehe (Bildschirm)
 push bp
 push si
 push di
 add cx,ax
 add dx,bx
 mov di,[ST_GSTATE]        ; GState-Handle frisch laden
 KCALL 336                       ; GrFillRect
 pop di
 pop si
 pop bp
 ret

draw_frame:                       ; AX=x BX=y CX=Breite DX=Hoehe (Bildschirm)
 push bp
 push si
 push di
 add cx,ax
 add dx,bx
 mov di,[ST_GSTATE]        ; GState-Handle frisch laden
 KCALL 316                       ; GrDrawRect
 pop di
 pop si
 pop bp
 ret

draw_ellipse:                     ; AX=x BX=y CX=Breite DX=Hoehe (Bildschirm)
 push bp
 push si
 push di
 add cx,ax
 add dx,bx
 mov di,[ST_GSTATE]        ; GState-Handle frisch laden
 KCALL 324                       ; GrDrawEllipse
 pop di
 pop si
 pop bp
 ret

; Logische Koordinate (0..255) auf Fenster skalieren.
map_x:                            ; AX logisch -> AX Bildschirm
 push bx
 push dx
 mul word [ST_W]                 ; DX:AX = AX*W
 mov al,ah
 mov ah,dl                       ; AX = Produkt/256
 pop dx
 pop bx
 ret

map_y:                            ; AX logisch -> AX Bildschirm
 push bx
 push dx
 mul word [ST_H]
 mov al,ah
 mov ah,dl
 pop dx
 pop bx
 ret

; Gefuelltes Rechteck in logischen Koordinaten:
; AX=x BX=y CX=Breite DX=Hoehe, Farbe vorher gesetzt.
fill_lrect:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Breite
 push dx                         ; [bp-8] Hoehe
 mov ax,[bp-6]
 call map_x
 cmp ax,1
 jae .w_ok
 mov ax,1
.w_ok:
 push ax                         ; [bp-10] Bildschirmbreite
 mov ax,[bp-8]
 call map_y
 cmp ax,1
 jae .h_ok
 mov ax,1
.h_ok:
 push ax                         ; [bp-12] Bildschirmhoehe
 mov ax,[bp-2]
 call map_x
 push ax                         ; [bp-14] Bildschirm-x
 mov ax,[bp-4]
 call map_y
 mov bx,ax
 pop ax
 mov cx,[bp-10]
 mov dx,[bp-12]
 call fill_rect
 add sp,12               ; 7 Lokale, x schon per pop entfernt
 pop bp
 ret

; Rahmen in logischen Koordinaten, Linienfarbe vorher gesetzt.
frame_lrect:
 push bp
 mov bp,sp
 push ax
 push bx
 push cx
 push dx
 mov ax,[bp-6]
 call map_x
 cmp ax,2
 jae .w_ok
 mov ax,2
.w_ok:
 push ax
 mov ax,[bp-8]
 call map_y
 cmp ax,2
 jae .h_ok
 mov ax,2
.h_ok:
 push ax
 mov ax,[bp-2]
 call map_x
 push ax
 mov ax,[bp-4]
 call map_y
 mov bx,ax
 pop ax
 mov cx,[bp-10]
 mov dx,[bp-12]
 call draw_frame
 add sp,12               ; 7 Lokale, x schon per pop entfernt
 pop bp
 ret

; Ellipse in logischen Koordinaten, Linienfarbe vorher gesetzt.
ellipse_lrect:
 push bp
 mov bp,sp
 push ax
 push bx
 push cx
 push dx
 mov ax,[bp-6]
 call map_x
 cmp ax,2
 jae .w_ok
 mov ax,2
.w_ok:
 push ax
 mov ax,[bp-8]
 call map_y
 cmp ax,2
 jae .h_ok
 mov ax,2
.h_ok:
 push ax
 mov ax,[bp-2]
 call map_x
 push ax
 mov ax,[bp-4]
 call map_y
 mov bx,ax
 pop ax
 mov cx,[bp-10]
 mov dx,[bp-12]
 call draw_ellipse
 add sp,12               ; 7 Lokale, x schon per pop entfernt
 pop bp
 ret

; ------------------------------------------------- Systemschrift Berkeley
; Alle Texte laufen ueber einen Puffer im DGROUP (ST_TBUF, s. dort),
; damit eine Zeile aus Beschriftung und Zahlen in einem GrDrawText
; mit echter proportionaler Schrift gesetzt wird. DS zeigt ohnehin
; aufs DGROUP, der Puffer braucht also keinen Segmentwechsel.
; Umlaute im GEOS-Zeichensatz (MacRoman-artig): ue=9Fh, ae=8Ah,
; oe=9Ah, UE=86h, sz=0A7h - nicht Latin-1! Im DOSBox-Test geprueft
; (0FCh ergab dort ein Komma-Glyphen).

; Punktgroesse aus der Fenstergroesse: Breite und Hoehe begrenzen
; sie, damit HUD- und Fusszeile nie ueberlaufen. Rueckgabe AX.
font_pt:
 push bx
 push dx
 mov ax,[ST_W]
 xor dx,dx
 mov bx,22
 div bx                          ; AX = W/22
 push ax
 mov ax,[ST_H]
 xor dx,dx
 mov bx,24
 div bx                          ; AX = H/24
 pop bx
 cmp ax,bx
 jbe .clamp
 mov ax,bx                       ; kleinerer Wert gewinnt
.clamp:
 cmp ax,9
 jae .lo_ok
 mov ax,9
.lo_ok:
 cmp ax,26
 jbe .done
 mov ax,26
.done:
 pop dx
 pop bx
 ret

tbuf_reset:
 mov byte [ST_TBUF],0
 ret

; Zeichen AL an den Puffer haengen (max. 30 Zeichen + NUL).
; Erhaelt alle Register ausser AX.
tbuf_char:
 push bx
 push si
 mov bx,ST_TBUF
.scan:
 cmp byte [bx],0
 je .store
 inc bx
 jmp .scan
.store:
 cmp bx,ST_TBUF+30
 jae .done                       ; Puffer voll: Zeichen verwerfen
 mov [bx],al
 mov byte [bx+1],0
.done:
 pop si
 pop bx
 ret

; ASCIIZ-Text SI (Codesegment) an den Puffer haengen. Erhaelt SI.
tbuf_str:
 push si
.loop:
 mov al,[cs:si]
 test al,al
 jz .done
 inc si
 call tbuf_char
 jmp .loop
.done:
 pop si
 ret

; Zahl AX (0..9999, ohne fuehrende Nullen) an den Puffer haengen.
tbuf_num:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Rest
 xor ax,ax
 push ax                         ; [bp-4] schon Ziffer gedruckt
 mov bx,1000
 call .digit
 mov bx,100
 call .digit
 mov bx,10
 call .digit
 mov ax,[bp-2]
 add al,'0'
 call tbuf_char
 add sp,4
 pop bp
 ret
.digit:                           ; BX = Stelle
 push bx
 mov ax,[bp-2]
 xor dx,dx
 div bx                          ; AX = Ziffer, DX = Rest
 mov [bp-2],dx
 cmp ax,0
 jne .print
 cmp word [bp-4],0
 je .skip                        ; fuehrende Null auslassen
.print:
 mov word [bp-4],1
 add al,'0'
 call tbuf_char
.skip:
 pop bx
 ret

; Puffertext zeichnen: AX=x, BX=y (Bildschirm, y = Textoberkante),
; CL=Farbe, DL=Punktgroesse (0 = font_pt). Erhaelt alle Register.
draw_text_screen:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Farbe
 push dx                         ; [bp-8] Punktgroesse
 cmp byte [bp-8],0
 jne .pt_ok
 call font_pt
 mov [bp-8],ax
.pt_ok:
 mov al,[bp-6]                   ; Textfarbe setzen
 xor ah,ah
 mov di,[ST_GSTATE]              ; GState-Handle frisch laden
 KCALL 359                       ; GrSetTextColor
 mov cx,FONT_BERKELEY            ; Berkeley, Font-ID 0202h
 mov dx,[bp-8]                   ; ganze Punktgroesse
 xor ax,ax                       ; AH = Bruchteil 0
 mov di,[ST_GSTATE]
 KCALL 366                       ; GrSetFont
 mov ax,[bp-2]
 mov bx,[bp-4]
 mov si,ST_TBUF                  ; DS:SI = Puffer im DGROUP
 xor cx,cx                       ; CX=0: NUL-terminiert
 mov di,[ST_GSTATE]
 KCALL 330                       ; GrDrawText
 add sp,8
 pop bp
 ret

; Puffertext an logischer Position: AX=x, BX=y (Textoberkante),
; CL=Farbe, DL=Punktgroesse (0 = font_pt). Erhaelt alle Register.
draw_text:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x logisch
 push bx                         ; [bp-4] y logisch
 push cx                         ; [bp-6] Farbe
 push dx                         ; [bp-8] Punktgroesse
 mov ax,[bp-2]
 call map_x
 push ax                         ; [bp-10] x Bildschirm
 mov ax,[bp-4]
 call map_y
 mov bx,ax
 pop ax
 mov cx,[bp-6]
 mov dx,[bp-8]
 call draw_text_screen
 add sp,8
 pop bp
 ret

; Puffertext zentriert: BX=y logisch (Textoberkante), CL=Farbe,
; DL=Punktgroesse (0 = font_pt, 1 = Titelgroesse). Die Breite wird
; geschaetzt (ca. 0,55 em je Zeichen, Berkeley-Mischsatz), weil das
; SDK keine Textbreiten-Abfrage belegt. Erhaelt alle Register.
draw_text_centered:
 push bp
 mov bp,sp
 push bx                         ; [bp-2] y logisch
 push cx                         ; [bp-4] Farbe
 push dx                         ; [bp-6] Punktgroesse
 cmp byte [bp-6],1
 je .title_pt
 cmp byte [bp-6],0
 jne .pt_ok
 call font_pt
 mov [bp-6],ax
 jmp .pt_ok
.title_pt:
 call font_pt
 mov bx,ax
 shr ax,1
 add ax,bx                       ; Titel: 1,5-fache Groesse
 mov [bp-6],ax
.pt_ok:
 xor bx,bx                       ; Zeichen zaehlen
.count:
 cmp byte [ST_TBUF+bx],0
 je .width
 inc bx
 jmp .count
.width:
 mov ax,bx
 mul word [bp-6]                 ; Laenge * Punktgroesse
 mov bx,11
 mul bx
 mov bx,20
 xor dx,dx
 div bx                          ; AX = geschaetzte Breite (0,55 em/Zeichen)
 mov bx,[ST_W]
 sub bx,ax
 jnc .x_ok
 xor bx,bx                       ; zu breit: linksbuendig statt negativ
.x_ok:
 shr bx,1                        ; x = (W - Breite) / 2
 push bx
 mov ax,[bp-2]
 call map_y
 mov bx,ax
 pop ax
 mov cx,[bp-4]
 mov dx,[bp-6]
 call draw_text_screen
 add sp,6
 pop bp
 ret

; Statische Zeile zentriert: SI=Text, BX=y logisch, CL=Farbe, DL=pt.
text_line_centered:
 call tbuf_reset
 call tbuf_str
 jmp draw_text_centered

; -------------------------------------------------------------------- Sprites
; grect: Rechteck relativ zur Zelle in ST_TMPW3/ST_TMPW4 (logisch).
; AX=rel x, BX=rel y, CX=Breite, DX=Hoehe, Farbe vorher gesetzt.
grect:
 add ax,[ST_TMPW3]
 add bx,[ST_TMPW4]
 jmp fill_lrect

; draw_sprite: Rechteckliste im Codesegment zeichnen.
; SI = Tabelle: Anzahl, dann je Eintrag x,y,Breite,Hoehe,Farbe
; (relativ zur Zelle in ST_TMPW3/ST_TMPW4). Farbbyte < 16 ist ein
; Slot der Farbpalette in ST_TMP2-Palette (s. draw_gem), >= 16 ist
; ein absoluter Palettenindex minus 16. ST_TMP1 = Palettenindex
; der Stein-Farbe (0..4) fuer die Slots 0=dunkel, 1=Haupt, 2=hell.
draw_sprite:
 push bp
 mov bp,sp
 push si                         ; [bp-2] Tabellenzeiger
 xor ax,ax
 push ax                         ; [bp-4] noch zu zeichnen
 mov al,[cs:si]
 mov [bp-4],ax
 inc word [bp-2]
.loop:
 cmp word [bp-4],0
 je .done
 dec word [bp-4]
 mov si,[bp-2]
 mov al,[cs:si+4]                ; Farbbyte
 cmp al,16
 jae .absolute
 ; Slot ueber Palette der Stein-Farbe aufloesen (3 Byte je Farbe)
 push si
 xor ah,ah                       ; AX = Slot 0..2
 xor bh,bh
 mov bl,[ST_TMP1]               ; Farbe 0..4 (von draw_gem gesetzt)
 mov si,bx
 shl bx,1
 add bx,si                       ; BX = Farbe*3
 add bx,ax
 mov si,bx
 mov al,[cs:gem_palettes+si]
 pop si
 jmp .color
.absolute:
 sub al,16
.color:
 call set_color                  ; erhaelt alle Register
 mov si,[bp-2]
 xor ah,ah
 mov al,[cs:si]                  ; x
 xor bh,bh
 mov bl,[cs:si+1]                ; y
 xor ch,ch
 mov cl,[cs:si+2]                ; Breite
 xor dh,dh
 mov dl,[cs:si+3]                ; Hoehe
 add word [bp-2],5
 call grect
 jmp .loop
.done:
 add sp,4
 pop bp
 ret

; draw_gem: AX=Zellen-x, BX=Zellen-y (logisch), ST_TMP1=Wert,
; ST_TMP2=Bit0 Kiste, Bit1 Stern. Eigene feine Formen je Farbe
; (auch ohne Farbwahrnehmung unterscheidbar): Kreis, Quadrat,
; Dreieck, Raute, Kreuz - jeweils mit dunkler Kontur, Facette
; und Glanzlicht aus den Tabellen unten.
draw_gem:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Wert
 push bx                         ; [bp-4] Overlays (Bit0 Kiste, Bit1 Stern)
 mov [ST_TMPW3],ax
 mov [ST_TMPW4],bx
 mov al,[ST_TMP1]
 mov [bp-2],ax
 mov al,[ST_TMP2]
 mov [bp-4],ax
 mov ax,[bp-2]
 cmp al,CROWN
 je .crown
 call color_of
 mov [ST_TMP1],al                ; Farbe fuer Paletten-Slots
 xor bh,bh
 mov bl,al
 shl bx,1
 mov si,[cs:gem_sprites+bx]
 call draw_sprite
 ; Raketen-Markierung: feine Rakete in Wirkrichtung
 cmp byte [bp-2],5
 jb .overlays
 cmp byte [bp-2],10
 jae .rocket_col
 mov si,spr_rocket_row
 call draw_sprite
 jmp .overlays
.rocket_col:
 mov si,spr_rocket_col
 call draw_sprite
 jmp .overlays
.crown:
 mov byte [ST_TMP1],0
 mov si,spr_crown
 call draw_sprite
.overlays:
 test byte [bp-4],1
 jz .star
 mov si,spr_crate                ; Kiste: Holzrahmen, Kreuz, Naegel
 call draw_sprite
.star:
 test byte [bp-4],2
 jz .done
 mov si,spr_star                 ; Stern oben rechts
 call draw_sprite
.done:
 add sp,4
 pop bp
 ret

; Zelle zeichnen: AL = Index
draw_cell:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Index
 xor ax,ax
 push ax                         ; [bp-4] x
 push ax                         ; [bp-6] y
 mov ax,[bp-2]
 and al,7
 xor ah,ah
 mov bx,CELL
 mul bx
 add ax,BOARD_X
 mov [bp-4],ax
 mov ax,[bp-2]
 shr al,1
 shr al,1
 shr al,1
 xor ah,ah
 mov bx,CELL
 mul bx
 add ax,BOARD_Y
 mov [bp-6],ax
 ; Dezentes Schachmuster: Schwarz / dunkles Blau
 mov ax,[bp-2]
 and al,7
 mov [ST_TMP3],al
 mov ax,[bp-2]
 shr al,1
 shr al,1
 shr al,1
 add al,[ST_TMP3]
 and al,1
 jz .bg_dark
 mov al,COL_BLUE
 jmp .bg_set
.bg_dark:
 mov al,COL_BLACK
.bg_set:
 call set_color
 mov ax,[bp-4]
 mov bx,[bp-6]
 mov cx,CELL
 mov dx,CELL
 call fill_lrect
 mov ax,[bp-2]
 call get_cell
 mov [ST_TMP1],al
 mov byte [ST_TMP2],0
 mov ax,[bp-2]
 call is_crate
 test al,al
 jz .no_crate
 or byte [ST_TMP2],1
.no_crate:
 mov ax,[bp-2]
 mov si,STARS
 call bit_test
 test al,al
 jz .no_star
 or byte [ST_TMP2],2
.no_star:
 mov ax,[bp-4]
 mov bx,[bp-6]
 call draw_gem
 add sp,6
 pop bp
 ret

; Rahmen um eine Zelle: AL = Index, AH = Farbe, BL = Einrueckung
draw_cell_frame:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Index/Farbe
 push bx                         ; [bp-4] Einrueckung
 mov al,[bp-1]                   ; Farbe (AH des Eingangs)
 call set_line_color
 mov ax,[bp-2]
 and al,7
 xor ah,ah
 mov bx,CELL
 mul bx
 add ax,BOARD_X
 add ax,[bp-4]
 push ax                         ; [bp-6] x
 mov ax,[bp-2]
 shr al,1
 shr al,1
 shr al,1
 xor ah,ah
 mov bx,CELL
 mul bx
 add ax,BOARD_Y
 add ax,[bp-4]
 mov bx,ax
 pop ax
 mov cx,CELL
 mov dx,CELL
 sub cx,[bp-4]
 sub cx,[bp-4]
 sub dx,[bp-4]
 sub dx,[bp-4]
 call frame_lrect
 add sp,4                ; x schon per pop entfernt
 pop bp
 ret

draw_board:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Index
 ; Goldrahmen ums Brett, doppelt mit Eckstiften
 mov al,COL_YELLOW
 call set_line_color
 mov ax,BOARD_X-3
 mov bx,BOARD_Y-3
 mov cx,198
 mov dx,198
 call frame_lrect
 mov al,COL_BROWN
 call set_line_color
 mov ax,BOARD_X-5
 mov bx,BOARD_Y-5
 mov cx,202
 mov dx,202
 call frame_lrect
 mov al,COL_YELLOW
 call set_color
 mov ax,BOARD_X-6
 mov bx,BOARD_Y-6
 mov cx,4
 mov dx,4
 call fill_lrect
 mov ax,BOARD_X+194
 mov bx,BOARD_Y-6
 mov cx,4
 mov dx,4
 call fill_lrect
 mov ax,BOARD_X-6
 mov bx,BOARD_Y+194
 mov cx,4
 mov dx,4
 call fill_lrect
 mov ax,BOARD_X+194
 mov bx,BOARD_Y+194
 mov cx,4
 mov dx,4
 call fill_lrect
.loop:
 cmp word [bp-2],64
 jae .frames
 mov ax,[bp-2]
 call draw_cell
 inc word [bp-2]
 jmp .loop
.frames:
 call draw_frames
 add sp,2
 pop bp
 ret

; Nur die in ST_DIRTY_MASK vorgemerkten Zellen neu zeichnen.
draw_dirty_cells:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Index
.loop:
 cmp word [bp-2],64
 jae .done
 mov ax,[bp-2]
 mov si,ST_DIRTY_MASK
 call bit_test
 test al,al
 jz .next
 mov ax,[bp-2]
 call draw_cell
.next:
 inc word [bp-2]
 jmp .loop
.done:
 add sp,2
 pop bp
 ret

; Cursor-, Auswahl- und Tipp-Rahmen (nur im Spielzustand).
draw_frames:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 mov al,[ST_CURSOR]
 mov ah,COL_WHITE
 mov bl,1
 call draw_cell_frame
 cmp byte [ST_SELECTED],255
 je .hint
 mov al,[ST_SELECTED]
 mov ah,COL_YELLOW
 xor bl,bl
 call draw_cell_frame
 mov al,[ST_SELECTED]
 mov ah,COL_YELLOW
 mov bl,2
 call draw_cell_frame
.hint:
 cmp byte [ST_MSG],3
 jne .done
 cmp byte [ST_HINT_B],255
 je .done
 mov al,[ST_HINT_B]
 mov ah,COL_LGREEN
 mov bl,1
 call draw_cell_frame
.done:
 ret

; Trefferblitz: gelber Fensterrand, solange ST_FLASH > 0, danach
; mit Hintergrundfarbe loeschen. Nur der Rand wird neu gezeichnet.
draw_flash_border:
 cmp byte [ST_FLASH],0
 je .erase
 mov al,COL_YELLOW
 jmp .frame
.erase:
 mov al,COL_BLUE
.frame:
 call set_line_color
 xor ax,ax
 xor bx,bx
 mov cx,255
 mov dx,255
 call frame_lrect
 ret

; Kopfzeile: Level/Zuege/Punkte als feste Felder, Zielzeile und
; Fortschrittsbalken. Berkeley-Systemschrift, Textoberkanten
; y=2/16 (logisch; GrDrawText-y ist die Oberkante, im DOSBox-Test
; geprueft), Punktgroesse aus font_pt - kein Ueberlauf bei
; "Ziel: Rot 3/15" und Co., auch im kleinen Fenster.
draw_hud:
 mov al,COL_BLACK
 call set_color
 xor ax,ax
 xor bx,bx
 mov cx,256
 mov dx,34
 call fill_lrect
 call tbuf_reset
 mov si,str_level
 call tbuf_str
 xor ah,ah
 mov al,[ST_LEVEL]
 call tbuf_num
 mov ax,4
 mov bx,2
 mov cl,COL_WHITE
 xor dl,dl
 call draw_text
 call tbuf_reset
 mov si,str_zuege
 call tbuf_str
 xor ah,ah
 mov al,[ST_MOVES]
 call tbuf_num
 mov ax,92
 mov bx,2
 mov cl,COL_WHITE
 xor dl,dl
 call draw_text
 call tbuf_reset
 mov si,str_punkte
 call tbuf_str
 mov ax,[ST_SCORE]
 cmp ax,9999
 jbe .score_ok
 mov ax,9999
.score_ok:
 call tbuf_num
 mov ax,168
 mov bx,2
 mov cl,COL_WHITE
 xor dl,dl
 call draw_text
 ; Zielzeile
 call tbuf_reset
 mov si,str_ziel
 call tbuf_str
 cmp byte [ST_GOAL_TYPE],1
 je .goal_crates
 cmp byte [ST_GOAL_TYPE],2
 je .goal_stars
 xor bh,bh
 mov bl,[ST_GOAL_COL]
 shl bx,1
 mov si,[cs:color_names+bx]
 call tbuf_str
 jmp .goal_num
.goal_crates:
 mov si,str_kisten
 call tbuf_str
 jmp .goal_num
.goal_stars:
 mov si,str_sterne
 call tbuf_str
.goal_num:
 mov al,' '
 call tbuf_char
 xor ah,ah
 mov al,[ST_GOAL_PROG]
 call tbuf_num
 mov al,'/'
 call tbuf_char
 xor ah,ah
 mov al,[ST_GOAL_TGT]
 call tbuf_num
 mov ax,4
 mov bx,16
 mov cl,COL_YELLOW
 xor dl,dl
 call draw_text
 ; Fortschrittsbalken
 mov al,COL_DGRAY
 call set_color
 xor ax,ax
 mov bx,29
 mov cx,256
 mov dx,3
 call fill_lrect
 xor ah,ah
 mov al,[ST_GOAL_PROG]
 mov cx,256
 mul cx
 xor bh,bh
 mov bl,[ST_GOAL_TGT]
 cmp bx,0
 je .done
 div bx
 cmp ax,256
 jbe .progress
 mov ax,256
.progress:
 mov cx,ax
 mov al,COL_LGREEN
 call set_color
 xor ax,ax
 mov bx,29
 mov dx,3
 call fill_lrect
.done:
 ret

; Fusszeile: Hilfe oder Meldung, zentriert in Systemschrift.
draw_bottom:
 mov al,COL_BLACK
 call set_color
 xor ax,ax
 mov bx,236
 mov cx,256
 mov dx,20
 call fill_lrect
 cmp byte [ST_MSG],1
 je .msg_shuffle
 cmp byte [ST_MSG],2
 je .msg_invalid
 cmp byte [ST_MSG],3
 je .msg_hint
 mov si,str_help_bottom
 jmp .line
.msg_shuffle:
 mov si,str_gemischt
 jmp .line
.msg_invalid:
 mov si,str_ungueltig
 jmp .line
.msg_hint:
 mov si,str_tipp
.line:
 mov bx,239                      ; Textoberkante
 mov cl,COL_WHITE
 xor dl,dl
 call text_line_centered
 ret

; Titel/Pause/Sieg/Niederlage: Kasten mit Doppelrahmen, Texte
; zentriert, Titel in 1,5-facher Punktgroesse (DL=1).
draw_overlay:
 mov al,COL_BLACK
 call set_color
 mov ax,34
 mov bx,74
 mov cx,188
 mov dx,108
 call fill_lrect
 mov al,COL_YELLOW
 call set_line_color
 mov ax,34
 mov bx,74
 mov cx,188
 mov dx,108
 call frame_lrect
 mov al,COL_BROWN
 call set_line_color
 mov ax,37
 mov bx,77
 mov cx,182
 mov dx,102
 call frame_lrect
 cmp byte [ST_STATE],GS_TITLE
 je .title
 cmp byte [ST_STATE],GS_PAUSE
 je .pause
 cmp byte [ST_STATE],GS_WIN
 je .win
 mov si,str_over
 mov bx,86
 mov cl,COL_WHITE
 mov dl,1
 call text_line_centered
 call .score_line
 mov si,str_nochmal
 mov bx,142
 mov cl,COL_WHITE
 xor dl,dl
 call text_line_centered
 ret
.title:
 mov si,str_title
 mov bx,86
 mov cl,COL_YELLOW
 mov dl,1
 call text_line_centered
 mov si,str_help1
 mov bx,112
 mov cl,COL_WHITE
 xor dl,dl
 call text_line_centered
 mov si,str_help2
 mov bx,128
 mov cl,COL_WHITE
 xor dl,dl
 call text_line_centered
 mov si,str_start
 mov bx,150
 mov cl,COL_LGREEN
 xor dl,dl
 call text_line_centered
 ret
.pause:
 mov si,str_pause
 mov bx,86
 mov cl,COL_WHITE
 mov dl,1
 call text_line_centered
 mov si,str_help2
 mov bx,112
 mov cl,COL_WHITE
 xor dl,dl
 call text_line_centered
 mov si,str_help3
 mov bx,128
 mov cl,COL_WHITE
 xor dl,dl
 call text_line_centered
 mov si,str_weiter_p
 mov bx,150
 mov cl,COL_LGREEN
 xor dl,dl
 call text_line_centered
 ret
.win:
 cmp byte [ST_LEVEL],10
 jae .campaign
 mov si,str_win
 mov cl,COL_WHITE
 jmp .win_title
.campaign:
 mov si,str_crown_won
 mov cl,COL_YELLOW
.win_title:
 mov bx,86
 mov dl,1
 call text_line_centered
 call .score_line
 mov si,str_weiter
 mov bx,142
 mov cl,COL_LGREEN
 xor dl,dl
 call text_line_centered
 ret
.score_line:
 call tbuf_reset
 mov si,str_punkte
 call tbuf_str
 mov ax,[ST_SCORE]
 cmp ax,9999
 jbe .score_ok
 mov ax,9999
.score_ok:
 call tbuf_num
 mov bx,116
 mov cl,COL_WHITE
 xor dl,dl
 call draw_text_centered
 ret

; Voller Aufbau: nur bei Expose/Resize/Zustandswechsel. Alles
; andere laeuft ueber die Dirty-Bits in redraw_window.
draw_all:
 call update_bounds
 ; Koeniglicher Hintergrund
 mov al,COL_BLUE
 call set_color
 xor ax,ax
 xor bx,bx
 mov cx,256
 mov dx,256
 call fill_lrect
 call draw_board
 call draw_hud
 call draw_bottom
 cmp byte [ST_FLASH],0
 je .no_flash
 call draw_flash_border
.no_flash:
 cmp byte [ST_STATE],GS_PLAY
 je .done
 call draw_overlay
.done:
 mov byte [ST_DIRTY],0
 mov si,ST_DIRTY_MASK
 call mask_clear
 ret

; ----------------------------------------------------------------------- Daten
; Level: Zuege, Zieltyp (0=Farbe,1=Kisten,2=Sterne), Zielwert, Farbe,
; Kisten, Sterne
levels:
 db 20,0,15,0,0,0
 db 20,0,20,1,0,0
 db 22,1,6,0,6,0
 db 22,2,5,0,0,7
 db 20,0,25,2,4,0
 db 24,1,10,0,10,0
 db 24,2,8,0,4,10
 db 22,0,30,3,6,0
 db 26,1,14,0,14,5
 db 26,2,10,0,8,12
; Farbpaletten je Stein-Farbe: dunkel (Kontur/Schatten), Haupt, hell
; (Facette). Sprite-Tabellen: Anzahl, dann x,y,Breite,Hoehe,Farbe;
; Farbe < 16 = Paletten-Slot, >= 16 = absoluter Index + 16.
gem_palettes:
 db COL_RED,COL_LRED,COL_WHITE       ; rot: Kreis
 db COL_BLUE,COL_LBLUE,COL_LCYAN     ; blau: Quadrat
 db COL_GREEN,COL_LGREEN,COL_YELLOW  ; gruen: Dreieck
 db COL_BROWN,COL_YELLOW,COL_WHITE   ; gelb: Raute
 db COL_MAGENTA,COL_LMAGENTA,COL_WHITE ; lila: Kreuz
gem_sprites:
 dw spr_circle,spr_square,spr_triangle,spr_diamond,spr_cross
spr_circle: db 15  ; Kreis mit Kontur, Facette, Glanz
 db 8,2,8,2,0
 db 5,4,14,2,0
 db 3,6,18,12,0
 db 5,18,14,2,0
 db 8,20,8,2,0
 db 8,4,8,2,1
 db 5,6,14,12,1
 db 8,18,8,2,1
 db 13,13,5,5,0
 db 10,18,6,2,0
 db 6,6,5,3,2
 db 5,9,3,3,2
 db 7,6,2,2,31
 db 16,4,1,3,31
 db 15,5,3,1,31
spr_square: db 11  ; Quadrat mit Fase und Innenfacette
 db 3,3,18,18,0
 db 4,4,16,16,1
 db 4,4,16,2,2
 db 4,4,2,16,2
 db 4,18,16,2,0
 db 18,4,2,16,0
 db 8,8,6,6,2
 db 10,10,3,3,1
 db 6,6,2,2,31
 db 16,5,1,3,31
 db 15,6,3,1,31
spr_triangle: db 27  ; Dreieck, feine Stufen, Licht/Schatten
 db 11,2,2,2,0
 db 10,4,4,2,0
 db 9,6,6,2,0
 db 8,8,8,2,0
 db 7,10,10,2,0
 db 6,12,12,2,0
 db 5,14,14,2,0
 db 4,16,16,2,0
 db 3,18,18,3,0
 db 11,4,2,2,1
 db 10,6,4,2,1
 db 9,8,6,2,1
 db 8,10,8,2,1
 db 7,12,10,2,1
 db 6,14,12,2,1
 db 5,16,14,2,1
 db 4,18,16,2,1
 db 10,6,2,2,2
 db 9,8,2,2,2
 db 8,10,2,2,2
 db 7,12,2,2,2
 db 6,14,2,2,2
 db 13,10,2,2,0
 db 14,12,2,2,0
 db 15,14,2,2,0
 db 16,16,2,2,0
 db 11,5,1,2,31
spr_diamond: db 24  ; Raute mit Facettenlinie
 db 11,1,2,2,0
 db 9,3,6,2,0
 db 7,5,10,2,0
 db 5,7,14,2,0
 db 3,9,18,6,0
 db 5,15,14,2,0
 db 7,17,10,2,0
 db 9,19,6,2,0
 db 11,21,2,2,0
 db 11,3,2,2,1
 db 9,5,6,2,1
 db 7,7,10,2,1
 db 5,9,14,6,1
 db 7,15,10,2,1
 db 9,17,6,2,1
 db 11,19,2,2,1
 db 9,5,5,3,2
 db 6,9,4,3,2
 db 12,13,5,4,0
 db 10,17,4,2,0
 db 5,11,14,1,0
 db 10,6,2,2,31
 db 16,4,1,3,31
 db 15,5,3,1,31
spr_cross: db 11  ; Kreuz mit hellem Kern
 db 8,2,8,20,0
 db 2,8,20,8,0
 db 9,3,6,18,1
 db 3,9,18,6,1
 db 9,3,6,3,2
 db 3,9,3,6,2
 db 9,18,6,3,0
 db 18,9,3,6,0
 db 9,9,6,6,2
 db 11,11,2,2,31
 db 10,5,2,2,31
spr_crown: db 16  ; Krone: Spitzen, Kugeln, Juwelen
 db 3,6,4,9,30
 db 10,3,4,12,30
 db 17,6,4,9,30
 db 3,4,4,3,30
 db 10,1,4,3,30
 db 17,4,4,3,30
 db 6,6,1,8,22
 db 13,3,1,11,22
 db 20,6,1,8,22
 db 3,14,18,7,30
 db 3,19,18,2,22
 db 3,14,18,1,31
 db 4,8,1,5,31
 db 5,15,3,3,26
 db 10,15,4,3,20
 db 16,15,3,3,25
spr_rocket_row: db 12  ; Zeilenrakete: Flamme, Fenster, Spitze
 db 0,10,3,4,22
 db 1,11,2,2,30
 db 4,5,4,4,20
 db 4,15,4,4,20
 db 4,8,13,1,16
 db 4,15,13,1,16
 db 4,9,13,6,31
 db 4,9,13,2,23
 db 12,10,3,4,25
 db 13,10,1,2,31
 db 17,7,3,10,20
 db 20,10,3,4,20
spr_rocket_col: db 12  ; Spaltenrakete
 db 10,21,4,3,22
 db 11,21,2,2,30
 db 5,16,4,4,20
 db 15,16,4,4,20
 db 8,4,1,13,16
 db 15,4,1,13,16
 db 9,4,6,13,31
 db 9,4,2,13,23
 db 10,9,4,3,25
 db 10,10,2,1,31
 db 7,1,10,3,20
 db 10,0,4,3,20
spr_crate: db 34  ; Kiste: Holzmaserung, Kreuzbalken, Naegel
 db 1,1,22,3,22
 db 1,20,22,3,22
 db 1,1,3,22,22
 db 20,1,3,22,22
 db 1,1,22,1,30
 db 1,22,22,1,16
 db 5,2,1,1,16
 db 11,2,1,1,16
 db 17,2,1,1,16
 db 5,21,1,1,16
 db 11,21,1,1,16
 db 17,21,1,1,16
 db 2,6,1,1,16
 db 2,12,1,1,16
 db 2,17,1,1,16
 db 21,6,1,1,16
 db 21,12,1,1,16
 db 21,17,1,1,16
 db 4,4,3,2,22
 db 6,6,3,2,22
 db 8,8,2,2,22
 db 17,4,3,2,22
 db 15,6,3,2,22
 db 14,8,2,2,22
 db 4,18,3,2,22
 db 6,16,3,2,22
 db 8,14,2,2,22
 db 17,18,3,2,22
 db 15,16,3,2,22
 db 14,14,2,2,22
 db 2,2,1,1,23
 db 21,2,1,1,23
 db 2,21,1,1,23
 db 21,21,1,1,23
spr_star: db 7  ; Stern oben rechts
 db 19,0,2,9,30
 db 15,3,10,2,30
 db 16,1,2,2,30
 db 22,1,2,2,30
 db 16,6,2,2,30
 db 22,6,2,2,30
 db 19,3,2,2,31
color_names:
 dw str_rot,str_blau,str_gruen,str_gelb,str_lila
; Texte in Mischsatz fuer die Berkeley-Systemschrift. Umlaute als
; GEOS-Zeichensatz-Bytes: ue=9Fh (Zuege/Gruen/gruener).
str_rot:    db "Rot",0
str_blau:   db "Blau",0
str_gruen:  db "Gr",0x9f,"n",0
str_gelb:   db "Gelb",0
str_lila:   db "Lila",0
str_level:  db "Level ",0
str_zuege:  db "Z",0x9f,"ge ",0
str_punkte: db "Punkte ",0
str_ziel:   db "Ziel: ",0
str_kisten: db "Kisten",0
str_sterne: db "Sterne",0
str_title:  db "Kronenreich",0
str_help1:  db "3 gleiche in Reihe",0
str_help2:  db "Klick / WASD + Leertaste",0
str_help3:  db "T = Tipp    R = Neustart",0
str_help_bottom: db "Tauschen: Klick / Leertaste",0
str_start:  db "Leertaste: Start",0
str_pause:  db "Pause",0
str_weiter_p: db "P: weiter",0
str_win:    db "Level geschafft!",0
str_crown_won: db "Krone gewonnen!",0
str_weiter: db "Leertaste: weiter",0
str_over:   db "Keine Z",0x9f,"ge mehr",0
str_nochmal: db "Leertaste: nochmal",0
str_gemischt: db "Kein Zug - Feld gemischt",0
str_ungueltig: db "Das geht nicht",0
str_tipp:   db "Tipp: gr",0x9f,"ner Rahmen",0

G1_FINISH
