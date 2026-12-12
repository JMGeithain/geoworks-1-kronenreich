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
;   324 GrDrawEllipse, 336 GrFillRect, 346 GrSetLineColor,
;   355 GrSetAreaColor, 440 GrGetWinBounds, 446/447 GrBegin/EndUpdate,
;   489 ObjCallSuperNoLock.
; Nicht im SDK belegt, als Annahme markiert (siehe README):
;   - periodische Selbstnachricht MSG_GAME_TICK per ObjMessage an den
;     eigenen Prozess (Handle:0) mit MF_FORCE_QUEUE=4000h (USE_POLL_LOOP)
;   - Tastatur-/Mausnachrichten 007Bh/00C3h mit den Parametern spaeterer
;     PC/GEOS-Versionen (CX=Zeichen bzw. CX/DX=Position, Pfeile 1Ch..1Fh)
;   - PC-Lautsprecher-Piepton ueber PIT/Port 61h (USE_SPEAKER_BEEP)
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
%define MSG_GAME_TICK   0x0b02
%define MF_FORCE_QUEUE  0x4000
%define GATE_X2         99      ; nur fuer text_signed aus dem Vorgaenger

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

; Zustand im DGROUP ab 88h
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
%define ST_TX       0xa4        ; dw Textcursor x (Bildschirm)
%define ST_TY       0xa6        ; dw Textcursor y (Bildschirm)
%define ST_TCOL     0xa8        ; db Textfarbe
%define ST_TSCALE   0xa9        ; db Textskalierung
%define ST_TMP1     0xaa        ; db Arbeitsbyte
%define ST_TMP2     0xab        ; db Arbeitsbyte
%define ST_TMPW     0xac        ; dw Arbeitswort
%define ST_TMPW2    0xae        ; dw Arbeitswort
%define BOARD       0xb0        ; 32 Byte: 64 Zellen als Nibbles
%define CRATES      0xd0        ; 8 Byte Bitmaske Kisten
%define STARS       0xd8        ; 8 Byte Bitmaske Sterne
%define CLEAR       0xe0        ; 8 Byte Bitmaske zu raeumende Zellen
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
 cmp byte [ST_MAGIC],0xa5
 je .ready
 mov byte [ST_MAGIC],0xa5
 mov word [ST_WIN],0
 mov byte [ST_POLL],0
 mov word [ST_W],480
 mov word [ST_H],540
 mov word [ST_RNG],0x2a6d
 call reset_game
.ready:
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
 cmp byte [ST_POLL],0
 je .done
 cmp word [ST_WIN],0
 je .done
 cmp byte [ST_MSG_TTL],0
 je .flash
 dec byte [ST_MSG_TTL]
 jnz .flash
 mov byte [ST_MSG],0
.flash:
 cmp byte [ST_FLASH],0
 je .redraw
 dec byte [ST_FLASH]
.redraw:
 call redraw_window
 mov ax,4                        ; ca. 15 Ticks/s bei 60 Ticks/s (Annahme)
 KCALL 184                       ; TimerSleep
 cmp byte [ST_POLL],0
 je .done
 cmp word [ST_WIN],0
 je .done
 call queue_tick
.done:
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

redraw_window:
 cmp word [ST_WIN],0
 je .done
 mov di,[ST_WIN]
 KCALL 211
 mov [ST_GSTATE],di
 call draw_all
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
 call beep_good
.done:
 ret
.win:
 mov byte [ST_STATE],GS_WIN
 call beep_good
 ret
.over:
 mov byte [ST_STATE],GS_OVER
 call beep_bad
 ret

; try_swap: ST_SWAP_A/B sind Nachbarn. Ungueltiger Tausch kostet nichts.
try_swap:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Wert A
 push ax                         ; [bp-4] Wert B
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
 call resolve
 call after_move
 jmp .done
.rocket:
 dec byte [ST_MOVES]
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
 call beep_bad
.done:
 add sp,4
 pop bp
 ret

; select_cell: AL = angeklickte/Cursor-Zelle auswaehlen oder tauschen.
select_cell:
 mov [ST_TMP1],al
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
 call beep_bad
 ret
.deselect:
 mov byte [ST_SELECTED],255
 ret

; --------------------------------------------------------------------- Eingabe
; Annahme: CX=Zeichen (CL), DX=Flags (DL Bit 7 = losgelassen).
kbd_char:
 test dl,0x80
 jnz .done
 mov al,cl
 cmp al,0x1c
 je .left
 cmp al,0x1d
 je .right
 cmp al,0x1e
 je .up
 cmp al,0x1f
 je .down
 cmp al,'a'
 jb .upper
 cmp al,'z'
 ja .upper
 sub al,32
.upper:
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
 cmp al,'K'
 je .up
 cmp al,'S'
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
 jz .redraw
 dec byte [ST_CURSOR]
 jmp .redraw
.right:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 mov al,[ST_CURSOR]
 and al,7
 cmp al,7
 jae .redraw
 inc byte [ST_CURSOR]
 jmp .redraw
.up:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 cmp byte [ST_CURSOR],8
 jb .redraw
 sub byte [ST_CURSOR],8
 jmp .redraw
.down:
 cmp byte [ST_STATE],GS_PLAY
 jne .done
 cmp byte [ST_CURSOR],56
 jae .redraw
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
 jmp .redraw
.pause_on:
 mov byte [ST_STATE],GS_PAUSE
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
 call find_move
 cmp byte [ST_HINT_A],255
 je .redraw
 mov al,[ST_HINT_A]
 mov [ST_CURSOR],al
 mov [ST_SELECTED],al
 mov byte [ST_MSG],3
 mov byte [ST_MSG_TTL],60
.redraw:
 call redraw_window
.done:
 retf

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
 add sp,14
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
 add sp,14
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
 add sp,14
 pop bp
 ret

; Text an logischer Position setzen: AX=x BX=y (logisch)
text_pos:
 push bx
 call map_x
 mov [ST_TX],ax
 pop ax
 call map_y
 mov [ST_TY],ax
 ret

; Ein Zeichen an ST_TX/ST_TY, Farbe ST_TCOL, Skalierung ST_TSCALE.
text_char:                        ; AL = Zeichen (Grossbuchstaben/Ziffern)
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Zeichen / Glyphenindex
 xor ax,ax
 push ax                     ; [bp-4] Zeile
 xor ax,ax
 push ax                     ; [bp-6] Spalte
 push si
 mov al,[bp-2]
 cmp al,'A'
 jb .not_alpha
 cmp al,'Z'
 ja .not_alpha
 sub al,'A'
 jmp .index
.not_alpha:
 cmp al,'0'
 jb .punct
 cmp al,'9'
 ja .punct
 sub al,'0'
 add al,26
 jmp .index
.punct:
 cmp al,':'
 je .i37
 cmp al,'.'
 je .i38
 cmp al,'-'
 je .i39
 cmp al,'/'
 je .i40
 cmp al,'+'
 je .i41
 cmp al,'!'
 je .i42
 cmp al,'('
 je .i43
 cmp al,')'
 je .i44
 cmp al,'<'
 je .i45
 cmp al,'>'
 je .i46
 cmp al,'='
 je .i47
 mov al,36                       ; Leerzeichen / unbekannt
 jmp .index
.i37: mov al,37
 jmp .index
.i38: mov al,38
 jmp .index
.i39: mov al,39
 jmp .index
.i40: mov al,40
 jmp .index
.i41: mov al,41
 jmp .index
.i42: mov al,42
 jmp .index
.i43: mov al,43
 jmp .index
.i44: mov al,44
 jmp .index
.i45: mov al,45
 jmp .index
.i46: mov al,46
 jmp .index
.i47: mov al,47
.index:
 mov [bp-2],al
 mov al,[ST_TCOL]
 call set_color
.row:
 mov word [bp-6],0
.column:
 xor ah,ah
 mov al,[bp-2]
 mov si,ax
 shl si,1
 shl si,1
 shl si,1
 sub si,ax                       ; Index*7
 add si,[bp-4]
 mov al,[cs:glyphs+si]
 mov cx,[bp-6]
 mov ah,16
 shr ah,cl
 test al,ah
 jz .skip
 xor ah,ah
 mov al,[ST_TSCALE]
 mul word [bp-6]
 add ax,[ST_TX]
 push ax
 xor ah,ah
 mov al,[ST_TSCALE]
 mul word [bp-4]
 mov bx,ax
 add bx,[ST_TY]
 pop ax
 xor ch,ch
 mov cl,[ST_TSCALE]
 xor dh,dh
 mov dl,[ST_TSCALE]
 call fill_rect
.skip:
 inc word [bp-6]
 cmp word [bp-6],5
 jb .column
 inc word [bp-4]
 cmp word [bp-4],7
 jb .row
 xor ah,ah
 mov al,[ST_TSCALE]
 mov cx,6
 mul cx
 add [ST_TX],ax
 pop si
 add sp,6
 pop bp
 ret

text_str:                         ; SI = ASCIIZ-Text im Codesegment
 push si
.loop:
 mov al,[cs:si]
 test al,al
 jz .done
 inc si
 push si
 call text_char
 pop si
 jmp .loop
.done:
 pop si
 ret

; Zahl ohne fuehrende Nullen: AX = 0..9999
text_num:
 push bp
 mov bp,sp
 push ax                     ; [bp-2] Rest
 xor ax,ax
 push ax                     ; [bp-4] schon Ziffer gedruckt
 mov bx,1000
 call .digit
 mov bx,100
 call .digit
 mov bx,10
 call .digit
 mov ax,[bp-2]
 add al,'0'
 call text_char
 add sp,4
 pop bp
 ret
.digit:                           ; BX = Stelle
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
 call text_char
.skip:
 ret

; Vorzeichenbehaftetes Byte: AL = -128..127, GATE_X2 zeigt X2
text_signed:
 cmp al,GATE_X2
 je .x2
 cmp al,0
 jge .plus
 push ax
 mov al,'-'
 call text_char
 pop ax
 neg al
 xor ah,ah
 call text_num
 ret
.plus:
 push ax
 mov al,'+'
 call text_char
 pop ax
 xor ah,ah
 call text_num
 ret
.x2:
 mov si,str_x2
 call text_str
 ret

; -------------------------------------------------------------------- Sprites
; Soldat: AX=Mitte x, BX=oben y (logisch), ST_TMP1=Helmfarbe,
; ST_TMP2=Beinfarbe. Eigene einfache 2D-Zeichnung.

; -------------------------------------------------------------------- Sprites
; grect: Rechteck relativ zur Zelle in ST_TMPW3/ST_TMPW4 (logisch).
; AX=rel x, BX=rel y, CX=Breite, DX=Hoehe, Farbe vorher gesetzt.
grect:
 add ax,[ST_TMPW3]
 add bx,[ST_TMPW4]
 jmp fill_lrect

; draw_gem: AX=Zellen-x, BX=Zellen-y (logisch), ST_TMP1=Wert,
; ST_TMP2=Bit0 Kiste, Bit1 Stern. Eigene Formen je Farbe (auch ohne
; Farbwahrnehmung unterscheidbar): Kreis, Quadrat, Dreieck, Raute, Kreuz.
draw_gem:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 mov [ST_TMPW3],ax
 mov [ST_TMPW4],bx
 mov al,[ST_TMP1]
 cmp al,CROWN
 je .crown
 call color_of
 xor bh,bh
 mov bl,al
 mov al,[cs:gem_colors+bx]
 call set_color
 mov al,[ST_TMP1]
 call color_of
 cmp al,0
 je .circle
 cmp al,1
 je .square
 cmp al,2
 je .triangle
 cmp al,3
 je .diamond
 ; Kreuz (Farbe 4)
 mov ax,9
 mov bx,3
 mov cx,6
 mov dx,18
 call grect
 mov ax,3
 mov bx,9
 mov cx,18
 mov dx,6
 call grect
 jmp .highlight
.circle:
 mov ax,7
 mov bx,3
 mov cx,10
 mov dx,3
 call grect
 mov ax,4
 mov bx,6
 mov cx,16
 mov dx,12
 call grect
 mov ax,7
 mov bx,18
 mov cx,10
 mov dx,3
 call grect
 jmp .highlight
.square:
 mov ax,4
 mov bx,4
 mov cx,16
 mov dx,16
 call grect
 jmp .highlight
.triangle:
 mov ax,10
 mov bx,4
 mov cx,4
 mov dx,4
 call grect
 mov ax,8
 mov bx,8
 mov cx,8
 mov dx,4
 call grect
 mov ax,6
 mov bx,12
 mov cx,12
 mov dx,4
 call grect
 mov ax,4
 mov bx,16
 mov cx,16
 mov dx,4
 call grect
 jmp .highlight
.diamond:
 mov ax,10
 mov bx,2
 mov cx,4
 mov dx,4
 call grect
 mov ax,6
 mov bx,6
 mov cx,12
 mov dx,4
 call grect
 mov ax,3
 mov bx,10
 mov cx,18
 mov dx,4
 call grect
 mov ax,6
 mov bx,14
 mov cx,12
 mov dx,4
 call grect
 mov ax,10
 mov bx,18
 mov cx,4
 mov dx,4
 call grect
.highlight:
 mov al,COL_WHITE
 call set_color
 mov ax,7
 mov bx,6
 mov cx,3
 mov dx,3
 call grect
 ; Raketen-Markierung: weisser Pfeil in Wirkrichtung
 cmp byte [ST_TMP1],5
 jb .overlays
 cmp byte [ST_TMP1],10
 jae .rocket_col
 mov ax,2                        ; Zeilenrakete: Pfeil waagerecht
 mov bx,11
 mov cx,17
 mov dx,3
 call grect
 mov ax,19
 mov bx,9
 mov cx,3
 mov dx,7
 call grect
 jmp .overlays
.rocket_col:
 mov ax,11                       ; Spaltenrakete: Pfeil senkrecht
 mov bx,2
 mov cx,3
 mov dx,17
 call grect
 mov ax,9
 mov bx,19
 mov cx,7
 mov dx,3
 call grect
 jmp .overlays
.crown:
 mov al,COL_YELLOW
 call set_color
 mov ax,4
 mov bx,7
 mov cx,4
 mov dx,8
 call grect
 mov ax,10
 mov bx,5
 mov cx,4
 mov dx,10
 call grect
 mov ax,16
 mov bx,7
 mov cx,4
 mov dx,8
 call grect
 mov ax,4
 mov bx,14
 mov cx,16
 mov dx,6
 call grect
 mov al,COL_RED
 call set_color
 mov ax,10
 mov bx,16
 mov cx,4
 mov dx,3
 call grect
.overlays:
 test byte [ST_TMP2],1
 jz .star
 ; Kiste: brauner Rahmen mit Diagonalen, Stein bleibt sichtbar
 mov al,COL_BROWN
 call set_color
 mov ax,1
 mov bx,1
 mov cx,22
 mov dx,3
 call grect
 mov ax,1
 mov bx,20
 mov cx,22
 mov dx,3
 call grect
 mov ax,1
 mov bx,1
 mov cx,3
 mov dx,22
 call grect
 mov ax,20
 mov bx,1
 mov cx,3
 mov dx,22
 call grect
 mov ax,4
 mov bx,4
 mov cx,4
 mov dx,3
 call grect
 mov ax,16
 mov bx,17
 mov cx,4
 mov dx,3
 call grect
 mov ax,16
 mov bx,4
 mov cx,4
 mov dx,3
 call grect
 mov ax,4
 mov bx,17
 mov cx,4
 mov dx,3
 call grect
.star:
 test byte [ST_TMP2],2
 jz .done
 mov al,COL_YELLOW
 call set_color
 mov ax,18
 mov bx,1
 mov cx,2
 mov dx,6
 call grect
 mov ax,16
 mov bx,3
 mov cx,6
 mov dx,2
 call grect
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
 ; Schachbrett-Hintergrund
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
 mov al,COL_DGRAY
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
 add sp,6
 pop bp
 ret

draw_board:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                         ; [bp-2] Index
 ; Goldrahmen ums Brett
 mov al,COL_YELLOW
 call set_line_color
 mov ax,BOARD_X-3
 mov bx,BOARD_Y-3
 mov cx,198
 mov dx,198
 call frame_lrect
 mov ax,BOARD_X-5
 mov bx,BOARD_Y-5
 mov cx,202
 mov dx,202
 call frame_lrect
.loop:
 cmp word [bp-2],64
 jae .frames
 mov ax,[bp-2]
 call draw_cell
 inc word [bp-2]
 jmp .loop
.frames:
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
 mov al,[ST_SWAP_B]
 mov ah,COL_LGREEN
 mov bl,1
 call draw_cell_frame
.done:
 add sp,2
 pop bp
 ret

draw_hud:
 mov al,COL_BLACK
 call set_color
 xor ax,ax
 xor bx,bx
 mov cx,256
 mov dx,34
 call fill_lrect
 mov byte [ST_TCOL],COL_WHITE
 mov ax,4
 mov bx,3
 call text_pos
 mov si,str_level
 call text_str
 xor ah,ah
 mov al,[ST_LEVEL]
 call text_num
 mov ax,62
 mov bx,3
 call text_pos
 mov si,str_zuege
 call text_str
 xor ah,ah
 mov al,[ST_MOVES]
 call text_num
 mov ax,132
 mov bx,3
 call text_pos
 mov si,str_punkte
 call text_str
 mov ax,[ST_SCORE]
 cmp ax,9999
 jbe .score_ok1
 mov ax,9999
.score_ok1:
 call text_num
 ; Zielzeile
 mov ax,4
 mov bx,15
 call text_pos
 mov byte [ST_TCOL],COL_YELLOW
 mov si,str_ziel
 call text_str
 cmp byte [ST_GOAL_TYPE],1
 je .goal_crates
 cmp byte [ST_GOAL_TYPE],2
 je .goal_stars
 xor bh,bh
 mov bl,[ST_GOAL_COL]
 shl bx,1
 mov si,[cs:color_names+bx]
 call text_str
 jmp .goal_num
.goal_crates:
 mov si,str_kisten
 call text_str
 jmp .goal_num
.goal_stars:
 mov si,str_sterne
 call text_str
.goal_num:
 mov al,' '
 call text_char
 xor ah,ah
 mov al,[ST_GOAL_PROG]
 call text_num
 mov al,'/'
 call text_char
 xor ah,ah
 mov al,[ST_GOAL_TGT]
 call text_num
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

draw_bottom:
 mov al,COL_BLACK
 call set_color
 xor ax,ax
 mov bx,236
 mov cx,256
 mov dx,20
 call fill_lrect
 mov byte [ST_TCOL],COL_WHITE
 mov ax,28
 mov bx,241
 call text_pos
 cmp byte [ST_MSG],1
 je .msg_shuffle
 cmp byte [ST_MSG],2
 je .msg_invalid
 cmp byte [ST_MSG],3
 je .msg_hint
 mov si,str_help_bottom
 call text_str
 ret
.msg_shuffle:
 mov si,str_gemischt
 call text_str
 ret
.msg_invalid:
 mov si,str_ungueltig
 call text_str
 ret
.msg_hint:
 mov si,str_tipp
 call text_str
 ret

draw_overlay:
 mov al,COL_BLACK
 call set_color
 mov ax,38
 mov bx,78
 mov cx,180
 mov dx,100
 call fill_lrect
 mov al,COL_YELLOW
 call set_line_color
 mov ax,38
 mov bx,78
 mov cx,180
 mov dx,100
 call frame_lrect
 mov byte [ST_TCOL],COL_WHITE
 cmp byte [ST_STATE],GS_TITLE
 je .title
 cmp byte [ST_STATE],GS_PAUSE
 je .pause
 cmp byte [ST_STATE],GS_WIN
 je .win
 mov ax,66
 mov bx,92
 call text_pos
 mov si,str_over
 call text_str
 mov ax,86
 mov bx,114
 call text_pos
 mov si,str_punkte
 call text_str
 mov ax,[ST_SCORE]
 cmp ax,9999
 jbe .score_ok2
 mov ax,9999
.score_ok2:
 call text_num
 mov ax,58
 mov bx,140
 call text_pos
 mov si,str_nochmal
 call text_str
 ret
.title:
 mov ax,76
 mov bx,88
 call text_pos
 mov byte [ST_TCOL],COL_YELLOW
 mov si,str_title
 call text_str
 mov byte [ST_TCOL],COL_WHITE
 mov ax,62
 mov bx,108
 call text_pos
 mov si,str_help1
 call text_str
 mov ax,54
 mov bx,124
 call text_pos
 mov si,str_help2
 call text_str
 mov ax,74
 mov bx,148
 call text_pos
 mov si,str_start
 call text_str
 ret
.pause:
 mov ax,106
 mov bx,88
 call text_pos
 mov si,str_pause
 call text_str
 mov ax,54
 mov bx,108
 call text_pos
 mov si,str_help2
 call text_str
 mov ax,50
 mov bx,124
 call text_pos
 mov si,str_help3
 call text_str
 mov ax,92
 mov bx,148
 call text_pos
 mov si,str_weiter_p
 call text_str
 ret
.win:
 cmp byte [ST_LEVEL],10
 jae .campaign
 mov ax,62
 mov bx,92
 call text_pos
 mov si,str_win
 call text_str
 jmp .win_score
.campaign:
 mov ax,66
 mov bx,92
 call text_pos
 mov byte [ST_TCOL],COL_YELLOW
 mov si,str_crown_won
 call text_str
 mov byte [ST_TCOL],COL_WHITE
.win_score:
 mov ax,86
 mov bx,114
 call text_pos
 mov si,str_punkte
 call text_str
 mov ax,[ST_SCORE]
 cmp ax,9999
 jbe .score_ok3
 mov ax,9999
.score_ok3:
 call text_num
 mov ax,66
 mov bx,140
 call text_pos
 mov si,str_weiter
 call text_str
 ret

draw_all:
 mov di,[ST_GSTATE]
 KCALL 440                       ; GrGetWinBounds -> AX,BX,CX,DX
 sub cx,ax
 sub dx,bx
 cmp cx,200
 jb .fallback_w
 cmp cx,2048
 ja .fallback_w
 mov [ST_W],cx
 jmp .width_ok
.fallback_w:
 mov word [ST_W],480
.width_ok:
 cmp dx,240
 jb .fallback_h
 cmp dx,2048
 ja .fallback_h
 mov [ST_H],dx
 jmp .height_ok
.fallback_h:
 mov word [ST_H],540
.height_ok:
 mov ax,[ST_W]
 mov cx,300
 xor dx,dx
 div cx
 cmp ax,1
 jae .scale_lo
 mov ax,1
.scale_lo:
 cmp ax,3
 jbe .scale_hi
 mov ax,3
.scale_hi:
 mov [ST_TSCALE],al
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
 mov al,COL_YELLOW
 call set_line_color
 xor ax,ax
 xor bx,bx
 mov cx,255
 mov dx,255
 call frame_lrect
.no_flash:
 cmp byte [ST_STATE],GS_PLAY
 je .done
 call draw_overlay
.done:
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
gem_colors: db COL_LRED,COL_LBLUE,COL_LGREEN,COL_YELLOW,COL_MAGENTA
color_names:
 dw str_rot,str_blau,str_gruen,str_gelb,str_lila
str_rot:    db "ROT",0
str_blau:   db "BLAU",0
str_gruen:  db "GRUEN",0
str_gelb:   db "GELB",0
str_lila:   db "LILA",0
str_level:  db "LEVEL ",0
str_zuege:  db "ZUEGE ",0
str_punkte: db "PUNKTE ",0
str_ziel:   db "ZIEL: ",0
str_kisten: db "KISTEN",0
str_sterne: db "STERNE",0
str_title:  db "KRONENREICH",0
str_help1:  db "3 GLEICHE IN REIHE",0
str_help2:  db "KLICK ODER WASD + LEER",0
str_help3:  db "T = TIPP  R = NEUSTART",0
str_help_bottom: db "TAUSCHEN: KLICK ODER LEERTASTE",0
str_start:  db "LEERTASTE START",0
str_pause:  db "PAUSE",0
str_weiter_p: db "P WEITER",0
str_win:    db "LEVEL GESCHAFFT!",0
str_crown_won: db "KRONE GEWONNEN!",0
str_weiter: db "LEERTASTE WEITER",0
str_over:   db "KEINE ZUEGE MEHR",0
str_nochmal: db "LEERTASTE NOCHMAL",0
str_gemischt: db "KEIN ZUG - FELD GEMISCHT",0
str_ungueltig: db "DAS GEHT NICHT",0
str_tipp:   db "TIPP: GRUENER RAHMEN",0
str_x2:     db "X2",0

; Eigene 5x7-Zeichen (erzeugt mit tools/gen_font.py, hier eingebettet,
; damit der Build keine zusaetzlichen Include-Pfade braucht)
; Erzeugt von tools/gen_font.py - eigene 5x7-Zeichen, nicht von Hand aendern.
; Reihenfolge: A-Z 0-9 Leerzeichen : . - / + ! ( ) < > =
glyphs:
 db 14,17,17,31,17,17,17 ; A
 db 30,17,17,30,17,17,30 ; B
 db 14,17,16,16,16,17,14 ; C
 db 28,18,17,17,17,18,28 ; D
 db 31,16,16,30,16,16,31 ; E
 db 31,16,16,30,16,16,16 ; F
 db 14,17,16,23,17,17,15 ; G
 db 17,17,17,31,17,17,17 ; H
 db 14,4,4,4,4,4,14 ; I
 db 7,2,2,2,2,18,12 ; J
 db 17,18,20,24,20,18,17 ; K
 db 16,16,16,16,16,16,31 ; L
 db 17,27,21,21,17,17,17 ; M
 db 17,25,21,19,17,17,17 ; N
 db 14,17,17,17,17,17,14 ; O
 db 30,17,17,30,16,16,16 ; P
 db 14,17,17,17,21,18,13 ; Q
 db 30,17,17,30,20,18,17 ; R
 db 15,16,16,14,1,1,30 ; S
 db 31,4,4,4,4,4,4 ; T
 db 17,17,17,17,17,17,14 ; U
 db 17,17,17,17,17,10,4 ; V
 db 17,17,17,21,21,21,10 ; W
 db 17,10,4,4,4,10,17 ; X
 db 17,10,4,4,4,4,4 ; Y
 db 31,1,2,4,8,16,31 ; Z
 db 14,17,19,21,25,17,14 ; 0
 db 4,12,4,4,4,4,14 ; 1
 db 14,17,1,6,8,16,31 ; 2
 db 31,2,4,2,1,17,14 ; 3
 db 2,6,10,18,31,2,2 ; 4
 db 31,16,30,1,1,17,14 ; 5
 db 6,8,16,30,17,17,14 ; 6
 db 31,1,2,4,8,8,8 ; 7
 db 14,17,17,14,17,17,14 ; 8
 db 14,17,17,15,1,2,12 ; 9
 db 0,0,0,0,0,0,0 ; space
 db 0,4,4,0,4,4,0 ; :
 db 0,0,0,0,0,6,6 ; .
 db 0,0,0,14,0,0,0 ; -
 db 1,2,2,4,8,8,16 ; /
 db 0,4,4,14,4,4,0 ; +
 db 4,4,4,4,4,0,4 ; !
 db 2,4,8,8,8,4,2 ; (
 db 8,4,2,2,2,4,8 ; )
 db 2,4,8,16,8,4,2 ; <
 db 8,4,2,1,2,4,8 ; >
 db 0,0,31,0,31,0,0 ; =
G1_FINISH
