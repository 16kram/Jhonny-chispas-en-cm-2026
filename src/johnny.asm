; =====================================================================
;  JOHNNY CHISPAS — versión en código máquina Z80 para ZX Spectrum 48K
;  Juego original en BASIC: Esteban Porqueras (Petabyte Soft, 2008)
;  Conversión a ensamblador Z80: 2026
;
;  Carga en 32768, entrada en 32768 (RANDOMIZE USR 32768).
;  Controles: O izquierda, P derecha, Q saltar.
;  En el título, teclas 1-9 empiezan en esa pantalla (extra de la
;  conversión para practicar; cualquier otra tecla empieza en la 1ª).
;  Tecla T en el título: modo TEST invencible ON/OFF (para probar
;  pantallas sin que enemigos, agua ni temperatura quiten vidas).
;  ENTER (o botón MUSICA en el HTML): música ON/OFF en título
;  y partida. Melodía original en bucle, por defecto ON.
;  Tecla R durante la partida: reinicia y vuelve al título
;  (conserva el modo TEST elegido; vidas/puntos/pantalla se
;  reinician al empezar de nuevo desde el título).
; =====================================================================

        device zxspectrum48
        org 32768

MUS_SLICE_JUEGO equ 3       ; rodaja de melodía en partida (unidades de 10 ms)
PASO_FRAMES equ 2               ; frames entre ticks (25 ticks/s); enemigos/temperatura cada 3 ticks

inicio:
        di
        ld sp,0xff00
        im 1
        ei
        call borde_negro
        ld a,1
        ld (musica_on),a        ; música ON por defecto al arrancar
        call musica_reiniciar
        jp titulo

; ---------------------------------------------------------------------
; Utilidades de pantalla
; ---------------------------------------------------------------------

; Espera B frames (interrupción IM1 de la ROM)
espera_frames:
        halt
        djnz espera_frames
        ret

; Borra bitmap y atributos
cls:
        ld hl,16384
        ld de,16385
        ld bc,6143
        ld (hl),0
        ldir
        ld hl,22528
        ld de,22529
        ld bc,767
        ld (hl),0
        ldir
        ret

; B=fila, C=columna -> HL=dirección bitmap, DE=dirección atributo
; Conserva BC.
dir_pantalla:
        ld a,b
        and 0x18
        or 0x40
        ld h,a
        ld a,b
        and 7
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a                 ; (fila&7)*32
        or c
        ld l,a
        push hl
        push bc
        ld h,0
        ld l,b
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; fila*32
        ld de,22528
        add hl,de
        ld e,c
        ld d,0
        add hl,de
        ex de,hl                ; DE=atributo
        pop bc
        pop hl                  ; HL=bitmap
        ret

; Dibuja una celda: B=fila C=columna A=glifo E=atributo. Conserva BC.
dibujar_celda:
        ld (attr_tmp),a         ; guardamos glifo en attr_tmp+1 vía truco:
        ld a,e
        ld (attr_tmp2),a
        ld a,(attr_tmp)
        push bc
        ld h,0
        ld l,a
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,glifos
        add hl,de
        push hl                 ; puntero al glifo
        call dir_pantalla       ; HL=bitmap DE=atributo
        ld a,(attr_tmp2)
        ld (de),a
        pop de                  ; DE=puntero glifo
        ld a,8
.dc_bucle:
        push af
        ld a,(de)
        ld (hl),a
        inc de
        inc h
        pop af
        dec a
        jr nz,.dc_bucle
        pop bc
        ret

; Dibuja un mapa: HL=puntero, A=número de filas, B=fila inicial
dibujar_mapa:
        ld (mapa_ptr),hl
        ld (mapa_filas),a
        ld a,b
        ld (mapa_fila),a
.dm_fila:
        ld a,(mapa_fila)
        ld b,a
        ld c,0
.dm_col:
        ld hl,(mapa_ptr)
        ld a,(hl)
        inc hl
        ld e,(hl)
        inc hl
        ld (mapa_ptr),hl
        push bc
        call dibujar_celda
        pop bc
        inc c
        ld a,c
        cp 32
        jr nz,.dm_col
        ld hl,mapa_fila
        inc (hl)
        ld hl,mapa_filas
        dec (hl)
        jr nz,.dm_fila
        ret

; B=fila C=columna -> HL=puntero a la celda en mapa_ram (glifo,attr)
; Fuera del mapa devuelve celda_fuera (pared). Conserva BC.
celda_mapa:
        ld a,b
        cp 19
        jr nc,.fuera
        ld a,c
        cp 32
        jr nc,.fuera
        push bc
        ld h,0
        ld l,b
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; fila*64
        ld e,c
        ld d,0
        sla e
        rl d                    ; columna*2
        add hl,de
        ld de,mapa_ram
        add hl,de
        pop bc
        ret
.fuera:
        ld hl,celda_fuera
        ret

; B=fila C=columna -> carry=1 si es pared (INK 2, como ATTR en BASIC)
es_pared:
        call celda_mapa
        inc hl
        ld a,(hl)
        and 7
        cp 2
        jr z,.si
        or a                    ; carry=0
        ret
.si:
        scf
        ret

; Redibuja una celda desde mapa_ram: B=fila C=columna. Conserva BC.
redibujar_celda:
        call celda_mapa
        ld a,(hl)
        inc hl
        ld e,(hl)
        jp dibujar_celda

; Borra una zona redibujando el fondo: B=fila C=columna D=ancho E=alto
borrar_zona:
        ld a,b
        ld (zona_fila),a
        ld a,c
        ld (zona_col),a
        ld a,d
        ld (zona_ancho),a
        ld a,e
        ld (zona_alto),a
.bz_fila:
        ld a,(zona_col)
        ld c,a
        ld a,(zona_ancho)
        ld (zona_cuenta),a
.bz_col:
        ld a,(zona_fila)
        ld b,a
        push bc
        call redibujar_celda
        pop bc
        inc c
        ld hl,zona_cuenta
        dec (hl)
        jr nz,.bz_col
        ld hl,zona_fila
        inc (hl)
        ld hl,zona_alto
        dec (hl)
        jr nz,.bz_fila
        ret

; Dibuja sprite XOR (OVER 1 del BASIC):
; HL=lista de glifos, B=fila C=columna D=ancho E=alto A=atributo
dibujar_sprite:
        ld (spr_ptr),hl
        ld (spr_attr),a
        ld a,b
        ld (spr_fila),a
        ld a,c
        ld (spr_col),a
        ld a,d
        ld (spr_ancho),a
        ld a,e
        ld (spr_alto),a
.ds_fila:
        ld a,(spr_col)
        ld c,a
        ld a,(spr_ancho)
        ld (spr_cuenta),a
.ds_col:
        ld a,(spr_fila)
        ld b,a
        push bc
        ld hl,(spr_ptr)
        ld a,(hl)
        inc hl
        ld (spr_ptr),hl
        ld (spr_glifo),a
        call dir_pantalla       ; HL=bitmap DE=atributo
        ld a,(spr_attr)
        ld (de),a
        push hl
        ld a,(spr_glifo)
        ld h,0
        ld l,a
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,glifos
        add hl,de
        ex de,hl                ; DE=glifo
        pop hl                  ; HL=bitmap
        ld a,8
.ds_linea:
        push af
        ld a,(de)
        xor (hl)
        ld (hl),a
        inc de
        inc h
        pop af
        dec a
        jr nz,.ds_linea
        pop bc
        inc c
        ld hl,spr_cuenta
        dec (hl)
        jr nz,.ds_col
        ld hl,spr_fila
        inc (hl)
        ld hl,spr_alto
        dec (hl)
        jr nz,.ds_fila
        ret

; Borra la zona que ocupa un sprite píxel redibujando el fondo:
; B=ypix C=xpix D=ancho(celdas) E=alto(celdas)
borrar_zona_pixel:
        ld a,c : and 7 : jr z,.bzp_ancho
        inc d
.bzp_ancho:
        ld a,b : and 7 : jr z,.bzp_alto
        inc e
.bzp_alto:
        ld a,b : srl a : srl a : srl a : ld b,a
        ld a,c : srl a : srl a : srl a : ld c,a
        ; recorta a la zona de mapa (19 filas, 32 columnas)
        ld a,b : add a,e : cp 20 : jr c,.bzp_cols
        ld a,19 : sub b : ld e,a
.bzp_cols:
        ld a,c : add a,d : cp 33 : jr c,.bzp_ok
        ld a,32 : sub c : ld d,a
.bzp_ok:
        jp borrar_zona

; Dirección bitmap de una línea píxel: A=y (0-191), C=columna byte
; -> HL=dirección. Conserva BC.
dir_linea_pixel:
        push bc
        ld b,a
        and 0xc0
        srl a : srl a : srl a
        or 0x40
        ld h,a
        ld a,b
        and 0x38
        add a,a : add a,a
        or c
        ld l,a
        ld a,b
        and 7
        add a,h
        ld h,a
        pop bc
        ret

; Dibuja sprite XOR píxel a píxel:
; HL=lista de glifos, B=ypix, C=xpix, D=ancho(celdas), E=alto, A=attr
dibujar_sprite_pixel:
        ld (pspr_ptr),hl
        ld (pspr_attr),a
        ld a,b : ld (pspr_y),a
        ld a,c : ld (pspr_x),a
        ld a,d : ld (pspr_ancho),a
        ld a,e : ld (pspr_alto),a
        ; atributos de las celdas cubiertas
        ld a,(pspr_y) : srl a : srl a : srl a : ld (pspr_fila),a
        ld a,(pspr_alto) : ld (pspr_cuenta),a
        ld a,(pspr_y) : and 7 : jr z,.dsp_attr_fila
        ld hl,pspr_cuenta : inc (hl)
.dsp_attr_fila:
        ld a,(pspr_x) : srl a : srl a : srl a : ld (pspr_col),a
        ld a,(pspr_ancho) : ld (pspr_cuenta2),a
        ld a,(pspr_x) : and 7 : jr z,.dsp_attr_col
        ld hl,pspr_cuenta2 : inc (hl)
.dsp_attr_col:
        ld a,(pspr_fila) : cp 24 : jr nc,.dsp_attr_sig
        ld a,(pspr_col) : cp 32 : jr nc,.dsp_attr_sig
        ld a,(pspr_fila) : ld b,a
        ld a,(pspr_col) : ld c,a
        call dir_pantalla       ; DE=atributo
        ld a,(pspr_attr) : ld (de),a
.dsp_attr_sig:
        ld hl,pspr_col : inc (hl)
        ld hl,pspr_cuenta2 : dec (hl)
        jr nz,.dsp_attr_col
        ld hl,pspr_fila : inc (hl)
        ld hl,pspr_cuenta : dec (hl)
        jr nz,.dsp_attr_fila
        ; bitmap: por celda del sprite, 8 líneas desplazadas
        xor a : ld (pspr_cy),a
.dsp_celda_y:
        xor a : ld (pspr_cx),a
.dsp_celda_x:
        ld hl,(pspr_ptr)
        ld a,(hl) : inc hl : ld (pspr_ptr),hl
        ld h,0 : ld l,a
        add hl,hl : add hl,hl : add hl,hl
        ld de,glifos
        add hl,de
        ld (pspr_glifo),hl
        xor a : ld (pspr_linea),a
.dsp_linea:
        ld hl,(pspr_glifo)
        ld a,(pspr_linea) : ld e,a : ld d,0
        add hl,de
        ld a,(hl) : ld (pspr_byte),a
        ; y = pspr_y + cy*8 + linea ; columna byte = x/8 + cx
        ld a,(pspr_cy) : add a,a : add a,a : add a,a
        ld hl,pspr_y : add a,(hl)
        ld hl,pspr_linea : add a,(hl)
        cp 192 : jr nc,.dsp_sig_linea
        ld (pspr_ypix),a
        ld a,(pspr_x) : srl a : srl a : srl a
        ld hl,pspr_cx : add a,(hl)
        cp 32 : jr nc,.dsp_sig_linea
        ld c,a
        ld a,(pspr_ypix)
        call dir_linea_pixel    ; HL=pantalla
        ld a,(pspr_x) : and 7 : ld (pspr_shift),a
        or a
        jr z,.dsp_sin_shift
        ; primer byte: glifo >> shift
        ld a,(pspr_byte)
        ld b,a
        ld a,(pspr_shift) : ld e,a
.dsp_shift1:
        srl b
        dec e
        jr nz,.dsp_shift1
        ld a,b
        xor (hl)
        ld (hl),a
        ; segundo byte: glifo << (8-shift), si cabe
        ld a,(pspr_x) : srl a : srl a : srl a
        ld e,a
        ld a,(pspr_cx) : add a,e : cp 31 : jr nc,.dsp_sig_linea
        inc hl
        ld a,(pspr_byte)
        ld b,a
        ld a,8 : ld e,a
        ld a,(pspr_shift) : ld d,a
        ld a,e : sub d : ld e,a
.dsp_shift2:
        sla b
        dec e
        jr nz,.dsp_shift2
        ld a,b
        xor (hl)
        ld (hl),a
        jr .dsp_sig_linea
.dsp_sin_shift:
        ld a,(pspr_byte)
        xor (hl)
        ld (hl),a
.dsp_sig_linea:
        ld hl,pspr_linea : inc (hl)
        ld a,(pspr_linea) : cp 8 : jp c,.dsp_linea
        ld hl,pspr_cx : inc (hl)
        ld a,(pspr_cx) : ld b,a : ld a,(pspr_ancho) : cp b : jp nz,.dsp_celda_x
        ld hl,pspr_cy : inc (hl)
        ld a,(pspr_cy) : ld b,a : ld a,(pspr_alto) : cp b : jp nz,.dsp_celda_y
        ret

; Imprime texto ASCII terminado en 0: HL=cadena B=fila C=columna A=attr
imprimir_texto:
        ld (txt_ptr),hl
        ld (txt_attr),a
        ld a,b
        ld (txt_fila),a
        ld a,c
        ld (txt_col),a
.it_bucle:
        ld hl,(txt_ptr)
        ld a,(hl)
        or a
        ret z
        inc hl
        ld (txt_ptr),hl
        call imprimir_codigo
        ld hl,txt_col
        inc (hl)
        jr .it_bucle

; Imprime un código ASCII: A=código, fila/columna en txt_fila/txt_col,
; atributo en txt_attr.
imprimir_codigo:
        sub 32
        ret c
        cp 96
        ret nc
        ld e,a
        ld d,0
        ld hl,tabla_fuente
        add hl,de
        ld a,(hl)               ; A=glifo
        ld e,a
        ld a,(txt_attr)
        ld d,a                  ; D=atributo, E=glifo
        ld a,(txt_fila)
        ld b,a
        ld a,(txt_col)
        ld c,a
        ld a,e                  ; A=glifo
        ld e,d                  ; E=atributo
        jp dibujar_celda

; ---------------------------------------------------------------------
; Teclado y sonido
; ---------------------------------------------------------------------

; A=1 si hay alguna tecla pulsada, A=0 si no
tecla_pulsada:
        ld bc,0xfefe
        call .fila
        ret nz
        ld bc,0xfdfe
        call .fila
        ret nz
        ld bc,0xfbfe
        call .fila
        ret nz
        ld bc,0xf7fe
        call .fila
        ret nz
        ld bc,0xeffe
        call .fila
        ret nz
        ld bc,0xdffe
        call .fila
        ret nz
        ld bc,0xbffe
        call .fila
        ret nz
        ld bc,0x7ffe
        call .fila
        ret nz
        xor a
        ret
.fila:
        in a,(c)
        and 0x1f
        cp 0x1f
        jr z,.ninguna
        ld a,1
        or a                    ; NZ
        ret
.ninguna:
        xor a                   ; Z
        ret

; Espera a que se suelten todas las teclas
espera_soltar:
        call tecla_pulsada
        or a
        jr nz,espera_soltar
        ret

; Teclas 1-9 en el título: devuelve A=0..8 o A=255 si ninguna
tecla_digito:
        ld bc,0xf7fe            ; fila 1-5
        in a,(c)
        ld d,a
        ld b,5
        ld e,0
.td1:
        bit 0,d
        jr z,.td_ok
        srl d
        inc e
        djnz .td1
        ld bc,0xeffe            ; fila 6-0: bit4=6 bit3=7 bit2=8 bit1=9
        in a,(c)
        ld d,a
        ld e,5
        bit 4,d
        jr z,.td_ok
        inc e
        bit 3,d
        jr z,.td_ok
        inc e
        bit 2,d
        jr z,.td_ok
        inc e
        bit 1,d
        jr z,.td_ok
        ld a,255
        ret
.td_ok:
        ld a,e
        ret

; Borde negro: puerto 254 y BORDCR (23624), que es de donde la
; rutina BEEPER de la ROM toma el color de borde al pitar; sin
; ponerlo a 0, el primer pitido dejaba el borde blanco.
borde_negro:
        xor a
        ld (23624),a            ; BORDCR: borde y papel inferior negros
        out (254),a
        ret

; Pitido con la rutina BEEPER de la ROM: HL=periodo, DE=ciclos
pitido:
        call 0x03b5
        jr borde_negro          ; restaura borde negro tras el pitido

pitido_corto:
        ld hl,528
        ld de,12
        jr pitido
pitido_bombilla:
        ld hl,388
        ld de,20
        jr pitido
pitido_puerta:
        ld hl,634
        ld de,30
        call pitido
        ld hl,388
        ld de,40
        jr pitido

; Aviso de termómetro casi al máximo: doble pitido agudo.
; Es un efecto, suena aunque la música esté OFF (ENTER solo
; controla las melodías); no bloquea el juego (~60 ms).
pitido_alarma:
        ld hl,264               ; ~C6, agudo y distinto de la melodía
        ld de,32
        call pitido
        ld hl,264
        ld de,32
        jr pitido

; Llamar tras actualizar la temperatura. Desde J>=17 (máximo
; >20) pita intermitente, cada vez más seguido al acercarse:
; J=17 cada 16 pasos, 18 cada 10, 19 cada 6, 20 cada 3
; (paso de enemigo/temperatura = 6 frames en píxel).
aviso_temperatura:
        ld hl,(temp)
        ld a,h
        cp 17
        jr c,.at_frio
        ld a,(temp_aviso_cont)
        or a
        jr z,.at_pita
        dec a
        ld (temp_aviso_cont),a
        ret
.at_pita:
        ld hl,(temp)
        ld a,h
        cp 20
        ld a,3
        jr nc,.at_intervalo
        cp 19
        ld a,6
        jr nc,.at_intervalo
        cp 18
        ld a,10
        jr nc,.at_intervalo
        ld a,16
.at_intervalo:
        ld (temp_aviso_cont),a
        jp pitido_alarma
.at_frio:
        xor a
        ld (temp_aviso_cont),a  ; al enfriar, el próximo aviso es inmediato
        ret

; ---------------------------------------------------------------------
; Dos melodías originales de Johnny Chispas: título alegre en
; Do mayor (tema presentativo) y partida más llevadera en La
; menor con notas largas. ENTER alterna ambas según contexto.
; Melodía del título (tema alegre en Do mayor,
; 8 compases de 4/4, corchea = 200 ms, ~150 bpm; compuesta para
; este juego, no es Manic Miner ni Jet Set Willy).
; Suena en el título y durante la partida por rodajas cortas con la
; rutina BEEPER de la ROM, ocupando el tiempo de espera de cada
; bucle, así que no bloquea el scroll ni ralentiza el juego.
; ENTER activa/desactiva la música (botón MUSICA en el HTML).
; Por defecto ON al arrancar; R la conserva como esté.
; Tabla: dw periodo BEEPER, db ciclos/10ms, db duración (10 ms).
; ---------------------------------------------------------------------
tabla_melodia_titulo:
        dw 806 : db 5,20  ; C5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 467 : db 9,20  ; A5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 806 : db 5,20  ; C5 x1
        dw 715 : db 6,20  ; D5 x1
        dw 596 : db 7,20  ; F5 x1
        dw 467 : db 9,20  ; A5 x1
        dw 596 : db 7,20  ; F5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 715 : db 6,20  ; D5 x1
        dw 856 : db 5,20  ; B4 x1
        dw 806 : db 5,20  ; C5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 467 : db 9,20  ; A5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 715 : db 6,20  ; D5 x1
        dw 634 : db 7,40  ; E5 x2
        dw 715 : db 6,40  ; D5 x2
        dw 806 : db 5,80  ; C5 x4
        dw 1086 : db 4,20  ; G4 x1
        dw 806 : db 5,20  ; C5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 467 : db 9,20  ; A5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 596 : db 7,20  ; F5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 715 : db 6,20  ; D5 x1
        dw 596 : db 7,20  ; F5 x1
        dw 467 : db 9,20  ; A5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 596 : db 7,20  ; F5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 715 : db 6,20  ; D5 x1
        dw 856 : db 5,20  ; B4 x1
        dw 806 : db 5,20  ; C5 x1
        dw 715 : db 6,20  ; D5 x1
        dw 634 : db 7,20  ; E5 x1
        dw 528 : db 8,20  ; G5 x1
        dw 467 : db 9,40  ; A5 x2
        dw 528 : db 8,40  ; G5 x2
        dw 634 : db 7,20  ; E5 x1
        dw 715 : db 6,20  ; D5 x1
        dw 856 : db 5,20  ; B4 x1
        dw 715 : db 6,20  ; D5 x1
        dw 806 : db 5,80  ; C5 x4
        dw 0xffff               ; fin: repetir desde el principio

; Melodía de partida: original, en La menor, negra = 480 ms,
; bucle de 8 compases pensado para acompañar sin cansar.
tabla_melodia_juego:
        dw 964 : db 4,48  ; A4 x1 negra(s)
        dw 806 : db 5,48  ; C5 x1 negra(s)
        dw 634 : db 7,48  ; E5 x1 negra(s)
        dw 806 : db 5,48  ; C5 x1 negra(s)
        dw 1223 : db 3,48  ; F4 x1 negra(s)
        dw 964 : db 4,48  ; A4 x1 negra(s)
        dw 806 : db 5,48  ; C5 x1 negra(s)
        dw 964 : db 4,48  ; A4 x1 negra(s)
        dw 1086 : db 4,48  ; G4 x1 negra(s)
        dw 856 : db 5,48  ; B4 x1 negra(s)
        dw 715 : db 6,48  ; D5 x1 negra(s)
        dw 856 : db 5,48  ; B4 x1 negra(s)
        dw 634 : db 7,48  ; E5 x1 negra(s)
        dw 715 : db 6,48  ; D5 x1 negra(s)
        dw 806 : db 5,48  ; C5 x1 negra(s)
        dw 856 : db 5,48  ; B4 x1 negra(s)
        dw 964 : db 4,48  ; A4 x1 negra(s)
        dw 806 : db 5,48  ; C5 x1 negra(s)
        dw 634 : db 7,48  ; E5 x1 negra(s)
        dw 528 : db 8,48  ; G5 x1 negra(s)
        dw 596 : db 7,48  ; F5 x1 negra(s)
        dw 634 : db 7,48  ; E5 x1 negra(s)
        dw 715 : db 6,48  ; D5 x1 negra(s)
        dw 856 : db 5,48  ; B4 x1 negra(s)
        dw 806 : db 5,48  ; C5 x1 negra(s)
        dw 715 : db 6,48  ; D5 x1 negra(s)
        dw 634 : db 7,48  ; E5 x1 negra(s)
        dw 715 : db 6,48  ; D5 x1 negra(s)
        dw 856 : db 5,48  ; B4 x1 negra(s)
        dw 715 : db 6,48  ; D5 x1 negra(s)
        dw 964 : db 4,96  ; A4 x2 negra(s)
        dw 0xffff

; Pone la melodía del título si no estaba ya (contexto 0)
musica_poner_titulo:
        ld a,(musica_contexto)
        or a
        ret z
        xor a
        ld (musica_contexto),a
        ld hl,tabla_melodia_titulo
        jr musica_poner_tabla

; Pone la melodía de partida si no estaba ya (contexto 1); al pasar
; de pantalla o morir no se reinicia, sigue donde iba.
musica_poner_juego:
        ld a,(musica_contexto)
        cp 1
        ret z
        ld a,1
        ld (musica_contexto),a
        ld hl,tabla_melodia_juego
musica_poner_tabla:
        ld (musica_tabla),hl
        ld (musica_ptr),hl
        jp musica_cargar_nota

musica_reiniciar:
        ld hl,tabla_melodia_titulo
        ld (musica_tabla),hl
        ld (musica_ptr),hl
        xor a
        ld (musica_contexto),a
        jr musica_cargar_nota

; Carga la nota apuntada por musica_ptr y avanza el puntero
musica_cargar_nota:
        ld hl,(musica_ptr)
        ld e,(hl) : inc hl
        ld d,(hl) : inc hl
        ld a,d
        cp 0xff
        jr nz,.mcn_ok
        ld hl,(musica_tabla)    ; fin de la melodía: bucle
        ld (musica_ptr),hl
        jr musica_cargar_nota
.mcn_ok:
        ld (musica_periodo),de
        ld a,(hl) : inc hl
        ld (musica_ciclos10),a
        ld a,(hl) : inc hl
        ld (musica_restan),a
        ld (musica_ptr),hl
        ret

; Espera del título: rodaja de melodía o espera de 5 frames
musica_espera_titulo:
        ld a,(musica_on)
        or a
        jr nz,.met_musica
        ld b,5
        jp espera_frames
.met_musica:
        ld a,9                  ; rodaja de 90 ms
        jp musica_paso

; Espera de partida: rodaja de melodía o espera de PASO_FRAMES
musica_espera_juego:
        ld a,(musica_on)
        or a
        jr nz,.mej_musica
        ld b,PASO_FRAMES
        jp espera_frames
.mej_musica:
        ld a,MUS_SLICE_JUEGO
        jp musica_paso

; Espera del modo atracción: rodaja corta o 1 frame
musica_espera_atract:
        ld a,(musica_on)
        or a
        jr nz,.mea_musica
        halt                    ; sin música: 1 frame aquí y otro en el bucle
.mea_musica:
        ld a,2                  ; rodaja de 20 ms
        jp musica_paso

; Toca una rodaja de la nota actual: A = duración en unidades de
; 10 ms. Al final de cada nota deja un pequeño silencio (staccato).
musica_paso:
        ld (musica_slice),a
        ld a,(musica_restan)
        cp 3
        jr c,.mp_silencio       ; cola de la nota: respiro
        ; DE = ciclos10 * slice
        ld a,(musica_ciclos10)
        ld e,a
        ld d,0
        ld a,(musica_slice)
        ld b,a
        ld hl,0
.mp_mult:
        add hl,de
        djnz .mp_mult
        ex de,hl                ; DE = ciclos de la rodaja
        ld hl,(musica_periodo)
        call pitido             ; BEEPER ROM + borde negro
        jr .mp_avanza
.mp_silencio:
        ld a,(musica_slice)
        srl a                   ; frames de 20 ms
        or a
        jr nz,.mp_espera
        inc a
.mp_espera:
        ld b,a
        call espera_frames
.mp_avanza:
        ld a,(musica_restan)
        ld hl,musica_slice
        sub (hl)
        jp z,musica_cargar_nota
        jp c,musica_cargar_nota
        ld (musica_restan),a
        ret

; ENTER: alterna la música. Devuelve A=1 si ha cambiado, A=0 si no.
; Detección de flanco para no alternar mientras se mantiene pulsada.
tecla_enter_toggle:
        ld bc,0xbffe            ; fila ENTER-LKJH, bit0=ENTER
        in a,(c)
        bit 0,a
        jr nz,.tet_suelta
        ld a,(musica_enter_prev)
        or a
        jr nz,.tet_no           ; ya estaba pulsada: no repetir
        ld a,1
        ld (musica_enter_prev),a
        ld a,(musica_on)
        xor 1
        ld (musica_on),a
        ld a,1
        ret
.tet_suelta:
        xor a
        ld (musica_enter_prev),a
.tet_no:
        xor a
        ret

txt_musica_on:  db "ENTER:MUSICA ON ",0
txt_musica_off: db "ENTER:MUSICA OFF",0
txt_musica_juego_on:  db "MUSICA ON ",0
txt_musica_juego_off: db "MUSICA OFF",0

; Indicador de música en el título (fila 20)
dibujar_estado_musica:
        ld a,(musica_on)
        or a
        ld hl,txt_musica_off
        jr z,.dem_dibuja
        ld hl,txt_musica_on
.dem_dibuja:
        ld b,20
        ld c,8
        ld a,5                  ; INK 5
        jp imprimir_texto

; Indicador breve de música en partida (fila 21, derecha)
dibujar_estado_musica_juego:
        ld a,(musica_on)
        or a
        ld hl,txt_musica_juego_off
        jr z,.demj_dibuja
        ld hl,txt_musica_juego_on
.demj_dibuja:
        ld b,21
        ld c,22
        ld a,5                  ; INK 5
        jp imprimir_texto

; ---------------------------------------------------------------------
; Pantalla de título (líneas 900-999 del BASIC)
; ---------------------------------------------------------------------
titulo:
        call borde_negro
        call musica_poner_titulo
        call espera_soltar
        call cls
        ld hl,mapa_titulo
        ld a,22
        ld b,0
        call dibujar_mapa
        ld hl,0
        ld (scroll_pos),hl
        xor a
        ld (titulo_frame),a
        ld (test_msg_cont),a
        call dibujar_estado_test
        call dibujar_estado_musica
.ti_bucle:
        ; mensaje TEST OFF breve: se borra al agotarse el contador
        ld a,(test_msg_cont)
        or a
        jr z,.ti_sin_msg
        dec a
        ld (test_msg_cont),a
        jr nz,.ti_sin_msg
        call dibujar_estado_test
.ti_sin_msg:
        call musica_espera_titulo
        ; ¿ENTER? activa/desactiva la música sin empezar la partida
        call tecla_enter_toggle
        or a
        jr z,.ti_sin_enter
        call dibujar_estado_musica
        call espera_soltar
        jp .ti_bucle
.ti_sin_enter:
        ; ¿tecla T? alterna modo test invencible
        ld bc,0xfbfe            ; fila QWERT, bit4=T
        in a,(c)
        bit 4,a
        jr nz,.ti_sin_t
        ld a,(test_mode)
        xor 1
        ld (test_mode),a
        or a
        jr nz,.ti_test_on
        ld a,20                 ; TEST OFF visible ~2 s y desaparece
        ld (test_msg_cont),a
        jr .ti_test_dibuja
.ti_test_on:
        xor a
        ld (test_msg_cont),a
.ti_test_dibuja:
        call dibujar_estado_test
        call pitido_corto
        call espera_soltar
        jp .ti_bucle
.ti_sin_t:
        ; ¿tecla 1-9?
        call tecla_digito
        cp 255
        jr z,.ti_sin_digito
        ld (pant),a
        ld a,5                  ; 5 vidas
        ld (vidas),a
        jp partida
.ti_sin_digito:
        call tecla_pulsada
        or a
        jr z,.ti_scroll
        xor a
        ld (pant),a
        ld a,5                  ; 5 vidas
        ld (vidas),a
        jp partida
.ti_scroll:
        ; dibuja 22 caracteres del scroll en fila 19, columna 5, INK 3
        ld hl,(scroll_pos)
        ld de,texto_scroll
        add hl,de
        ld (txt_ptr),hl
        ld a,3
        ld (txt_attr),a
        ld a,19
        ld (txt_fila),a
        ld a,5
        ld (txt_col),a
        ld b,22
.ti_scroll_col:
        push bc
        ld hl,(txt_ptr)
        ld a,(hl)
        or a
        jr nz,.ti_scroll_char
        ld a,32
.ti_scroll_char:
        inc hl
        ld (txt_ptr),hl
        call imprimir_codigo
        ld hl,txt_col
        inc (hl)
        pop bc
        djnz .ti_scroll_col
        ; animación de Johnny en el título (frame 1 y 4 del BASIC)
        ld a,(titulo_frame)
        inc a
        cp 7
        jr c,.ti_frame_ok
        xor a
.ti_frame_ok:
        ld (titulo_frame),a
        cp 1
        jp z,.ti_anim1
        cp 4
        jp z,.ti_anim4
        jp .ti_avanza
.ti_anim1:
        ld b,0
        ld c,23
        ld d,2
        ld e,2
        call borrar_zona_titulo
        ld hl,spr_johnny_der0
        ld b,0
        ld c,23
        ld d,2
        ld e,2
        ld a,6
        call dibujar_sprite
        ld b,0
        ld c,7
        ld d,2
        ld e,2
        call borrar_zona_titulo
        ld hl,spr_johnny_izq0
        ld b,0
        ld c,7
        ld d,2
        ld e,2
        ld a,6
        call dibujar_sprite
        ; rayos: "..." y "///" con el charset de tiles (248) en el
        ; BASIC original (línea 950); con la fuente de texto salían
        ; como puntos y barras literales
        ld hl,spr_rayos_izq
        ld b,19
        ld c,2
        ld d,3
        ld e,1
        ld a,4
        call dibujar_sprite
        ld hl,spr_rayos_der
        ld b,19
        ld c,27
        ld d,3
        ld e,1
        ld a,4
        call dibujar_sprite
        jr .ti_avanza
.ti_anim4:
        ld b,0
        ld c,23
        ld d,2
        ld e,2
        call borrar_zona_titulo
        ld hl,spr_johnny_der1
        ld b,0
        ld c,23
        ld d,2
        ld e,2
        ld a,6
        call dibujar_sprite
        ld b,0
        ld c,7
        ld d,2
        ld e,2
        call borrar_zona_titulo
        ld hl,spr_johnny_izq1
        ld b,0
        ld c,7
        ld d,2
        ld e,2
        ld a,6
        call dibujar_sprite
        ld hl,txt_espacios
        ld b,19
        ld c,2
        ld a,4
        call imprimir_texto
        ld hl,txt_espacios
        ld b,19
        ld c,27
        ld a,4
        call imprimir_texto
.ti_avanza:
        ld a,(titulo_frame)
        and 1
        jp nz,.ti_bucle         ; scroll a mitad de ritmo que la animación
        ld hl,(scroll_pos)
        inc hl
        ld (scroll_pos),hl
        ld de,328               ; fin del texto (350-22)
        or a
        sbc hl,de
        jp c,.ti_bucle
        ; modo atracción: muestra las 9 pantallas (líneas 992-999)
        xor a
        ld (pant),a
.ti_atract:
        call cls
        call puntero_mapa_pantalla
        ld a,19
        ld b,0
        call dibujar_mapa
        call pitido_corto
        ; Espera contando frames reales (interrupción 50 Hz), no
        ; rodajas de melodía: antes 150 rodajas nominales de 20 ms
        ; se quedaban en ~2,5 s medidos y en el móvil pasaban aún
        ; más rápido (la rodaja BEEPER dura menos de lo nominal y
        ; con DI se pierden interrupciones, así que ni FRAMES
        ; avanza a 50 Hz durante la melodía). Cada vuelta hace
        ; HALT hasta la siguiente interrupción y, como la rodaja
        ; BEEPER se come el pulso de interrupción, cada vuelta
        ; dura ~2 frames (medido: 200 vueltas = 8 s). Con 100
        ; vueltas son ~4 s reales por pantalla (un segundo más),
        ; suene o no la música.
        ld b,100
.ti_atract_espera:
        push bc
        call musica_espera_atract
        halt                    ; sincroniza con el frame (50 Hz)
        call tecla_pulsada
        pop bc
        or a
        jp nz,titulo
        djnz .ti_atract_espera
        ld a,(pant)
        inc a
        ld (pant),a
        cp 9
        jr c,.ti_atract
        jp titulo

; Borra zona del título redibujando desde mapa_titulo: B,C,D,E como borrar_zona
borrar_zona_titulo:
        ld a,b
        ld (zona_fila),a
        ld a,c
        ld (zona_col),a
        ld a,d
        ld (zona_ancho),a
        ld a,e
        ld (zona_alto),a
.bzt_fila:
        ld a,(zona_col)
        ld c,a
        ld a,(zona_ancho)
        ld (zona_cuenta),a
.bzt_col:
        ld a,(zona_fila)
        ld b,a
        push bc
        ; celda en mapa_titulo: fila*64+col*2
        ld h,0
        ld l,b
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld e,c
        ld d,0
        sla e
        rl d
        add hl,de
        ld de,mapa_titulo
        add hl,de
        ld a,(hl)
        inc hl
        ld e,(hl)
        call dibujar_celda
        pop bc
        inc c
        ld hl,zona_cuenta
        dec (hl)
        jr nz,.bzt_col
        ld hl,zona_fila
        inc (hl)
        ld hl,zona_alto
        dec (hl)
        jr nz,.bzt_fila
        ret

spr_rayos_izq: db GLIFO_RAYO_IZQ,GLIFO_RAYO_IZQ,GLIFO_RAYO_IZQ
spr_rayos_der: db GLIFO_RAYO_DER,GLIFO_RAYO_DER,GLIFO_RAYO_DER
txt_espacios: db "   ",0
txt_test_on:  db "T:TEST ON ",0
txt_test_off: db "T:TEST OFF",0
txt_test_blank: db "          ",0

; Indicador del modo test en el título (fila 21): TEST ON visible
; mientras está activo; TEST OFF solo breve tras pulsar T para
; apagarlo (test_msg_cont>0); por defecto no sale nada.
dibujar_estado_test:
        ld a,(test_mode)
        or a
        jr nz,.det_on
        ld a,(test_msg_cont)
        or a
        ld hl,txt_test_blank
        jr z,.det_dibuja
        ld hl,txt_test_off
        jr .det_dibuja
.det_on:
        ld hl,txt_test_on
.det_dibuja:
        ld b,21
        ld c,11
        ld a,5                  ; INK 5
        jp imprimir_texto

; HL = puntero al tilemap de la pantalla actual
puntero_mapa_pantalla:
        ld a,(pant)
        add a,a
        ld e,a
        ld d,0
        ld hl,tabla_mapas
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        ret

tabla_mapas:
        dw mapa_pant0,mapa_pant1,mapa_pant2,mapa_pant3,mapa_pant4
        dw mapa_pant5,mapa_pant6,mapa_pant7,mapa_pant8

; ---------------------------------------------------------------------
; Partida
; ---------------------------------------------------------------------
partida:
        call borde_negro
        call musica_poner_juego
        call cargar_pantalla
.pa_bucle:
        call musica_espera_juego
        ; ¿ENTER? activa/desactiva la música sin interferir con O/P/Q/R
        call tecla_enter_toggle
        or a
        jr z,.pa_sin_enter
        call dibujar_estado_musica_juego
.pa_sin_enter:
        ; ¿tecla R? reiniciar: volver a la pantalla de inicio.
        ; titulo espera a que se suelte la tecla y el arranque desde
        ; el título reinicia vidas/puntos/pantalla; TEST se conserva.
        ld bc,0xfbfe            ; fila QWERT, bit3=R
        in a,(c)
        bit 3,a
        jp z,titulo
        call paso_juego
        ld a,(ganado)
        or a
        jp nz,final_juego
        ld a,(siguiente)
        or a
        jr z,.pa_no_siguiente
        ld a,(pant)
        inc a
        ld (pant),a
        cp 9
        jp nc,titulo
        jr partida
.pa_no_siguiente:
        ld a,(muerto)
        or a
        jr z,.pa_bucle
        ld a,(test_mode)
        or a
        jr z,.pa_muerte
        xor a                   ; modo test: nada mata, se sigue jugando
        ld (muerto),a
        jr .pa_bucle
.pa_muerte:
        jp muerte

; Prepara la pantalla actual: mapa mutable, parámetros, HUD y sprites
cargar_pantalla:
        call cls
        ; copia tilemap a mapa_ram (mutable: bombillas, puerta...)
        call puntero_mapa_pantalla
        ld de,mapa_ram
        ld bc,19*32*2
        ldir
        ; copia parámetros (32 bytes)
        ld a,(pant)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; pant*32
        ld de,params_pantallas
        add hl,de
        ld de,params_ram
        ld bc,32
        ldir
        ; desempaqueta variables (orden de params en generar_datos.py)
        ld hl,params_ram
        ld a,(hl) : ld (jy),a : inc hl
        ld a,(hl) : ld (jx),a : inc hl
        ld a,(hl) : ld (bl),a : inc hl
        ld a,(hl) : ld (puy),a : inc hl
        ld a,(hl) : ld (pux),a : inc hl
        ld a,(hl) : ld (temp_inc),a : inc hl
        ld a,(hl) : ld (e1_act),a : inc hl
        ld a,(hl) : ld (e1_q),a : inc hl
        ld a,(hl) : ld (e1_w),a : inc hl
        ld a,(hl) : ld (e1_iw),a : inc hl
        ld a,(hl) : ld (e1_dw),a : inc hl
        ld a,(hl) : ld (e1_z),a : inc hl
        ld a,(hl) : ld (e2_act),a : inc hl
        ld a,(hl) : ld (e2_k),a : inc hl
        ld a,(hl) : ld (e2_l),a : inc hl
        ld a,(hl) : ld (e2_uk),a : inc hl
        ld a,(hl) : ld (e2_dk),a : inc hl
        ld a,(hl) : ld (e3_act),a : inc hl
        ld a,(hl) : ld (e3_f),a : inc hl
        ld a,(hl) : ld (e3_g),a : inc hl
        ld a,(hl) : ld (e3_ce3),a : inc hl
        ld a,(hl) : ld (e3_ce3m),a : inc hl
        ld a,(hl) : ld (e4_act),a : inc hl
        ld a,(hl) : ld (e4_o),a : inc hl
        ld a,(hl) : ld (e4_p),a : inc hl
        ld a,(hl) : ld (e4_r),a : inc hl
        ld a,(hl) : ld (e4_u),a : inc hl
        ld a,(hl) : ld (e4_i),a : inc hl
        ld a,(hl) : ld (tipo_v),a
        ; estado inicial
        xor a
        ld (puntos),a
        ld (s),a
        ld (dir_h),a
        ld (cframe),a
        ld (puerta_abierta),a
        ld (muerto),a
        ld (ganado),a
        ld (siguiente),a
        ld (e3_b),a
        ld (e3_po),a
        ld (e2_splash),a
        ld (temp_aviso_cont),a
        ld (parpadeo),a
        ld (bomb_parp_fase),a
        ld a,50
        ld (bomb_parp_cont),a
        ld hl,2*256             ; temperatura J=2 (punto fijo 8.8)
        ld (temp),hl
        ; posiciones píxel a píxel desde las celdas iniciales
        ld a,(jx) : add a,a : add a,a : add a,a : ld (jpx),a
        ld a,(jy) : add a,a : add a,a : add a,a : ld (jpy),a
        xor a
        ld (vy),a : ld (grav_cont),a : ld (anim_cont),a
        ld (fase_enemigos),a
        ld a,1 : ld (en_suelo),a
        ld a,(e1_w) : add a,a : add a,a : add a,a : ld (e1_px),a
        ld a,(e2_k) : add a,a : add a,a : add a,a : ld (e2_py),a
        ld a,(e4_o) : add a,a : add a,a : add a,a : ld (e4_py),a
        ld a,(e3_g) : add a,a : add a,a : add a,a : ld (e5_px),a
        ; dibuja mapa y HUD
        ld hl,mapa_ram
        ld a,19
        ld b,0
        call dibujar_mapa
        ld hl,mapa_hud
        ld a,3
        ld b,19
        call dibujar_mapa
        ; nombre de la pantalla en fila 20, columna 4, INK 5
        ld a,(pant)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld e,a
        ld d,0
        add hl,de
        add hl,hl
        add hl,hl               ; pant*20
        ld de,nombres_pantallas
        add hl,de
        ld (txt_ptr),hl
        ld a,5
        ld (txt_attr),a
        ld a,20
        ld (txt_fila),a
        ld a,4
        ld (txt_col),a
        ld b,20
.cp_nombre:
        push bc
        ld hl,(txt_ptr)
        ld a,(hl)
        inc hl
        ld (txt_ptr),hl
        call imprimir_codigo
        ld hl,txt_col
        inc (hl)
        pop bc
        djnz .cp_nombre
        call marcadores
        call dibujar_sprites
        jp dibujar_johnny_pixel

; Marcadores: bombillas recogidas y vidas (línea 3910 del BASIC)
marcadores:
        ld b,20
        ld c,24
        ld a,GLIFO_BOMBILLA
        ld e,0x47               ; INK 7 BRIGHT 1
        call dibujar_celda
        ld a,(puntos)
        add a,GLIFO_DIGITO0
        ld b,20
        ld c,25
        ld e,0x47
        call dibujar_celda
        ; icono Johnny \a\b y vidas
        ld hl,spr_johnny_der0
        ld a,(hl)
        ld b,20
        ld c,28
        ld e,7
        call dibujar_celda
        ld hl,spr_johnny_der0+1
        ld a,(hl)
        ld b,20
        ld c,29
        ld e,7
        call dibujar_celda
        ld a,(vidas)
        add a,GLIFO_DIGITO0
        ld b,20
        ld c,30
        ld e,7
        jp dibujar_celda

; Termómetro: PLOT 12,J INK 2 del BASIC (línea 1140)
dibujar_temperatura:
        ld hl,(temp)
        ld a,h                  ; J entero 2..20
        ld e,a
        ld a,175
        sub e                   ; línea de píxel desde arriba
        ld (temp_linea),a
        srl a
        srl a
        srl a                   ; fila de carácter
        ld b,a
        ld c,1                  ; x=12 -> columna 1
        call dir_pantalla       ; HL=bitmap DE=atributo
        ld a,(temp+1)           ; J entero
        cp 17
        ld a,2                  ; INK 2 normal
        jr c,.dt_attr
        ld a,0xc2               ; casi al máximo: INK 2 FLASH
.dt_attr:
        ld (de),a
        ld a,(temp_linea)
        and 7
        add a,h
        ld h,a
        ld a,(hl)
        or 0x08                 ; píxel x=12
        ld (hl),a
        ret

; ---------------------------------------------------------------------
; Física píxel a píxel de Johnny
; Rectángulo de colisión: x+1..x+14, y+1..y+15 sobre tiles INK 2.
; ---------------------------------------------------------------------
; Carry=1 si el rectángulo candidato (cand_x,cand_y) toca pared
rect_colisiona:
        ld a,(cand_x) : inc a : srl a : srl a : srl a : ld (col_ini),a
        ld a,(cand_x) : add a,14 : srl a : srl a : srl a : ld (col_fin),a
        ld a,(cand_y) : inc a : srl a : srl a : srl a : ld (fil_ini),a
        ld a,(cand_y) : add a,15 : srl a : srl a : srl a : ld (fil_fin),a
        ld a,(fil_ini) : ld (fil_act),a
.rc_fila:
        ld a,(col_ini) : ld (col_act),a
.rc_col:
        ld a,(fil_act) : ld b,a
        ld a,(col_act) : ld c,a
        call es_pared
        ret c
        ld a,(col_act) : ld b,a : ld a,(col_fin) : cp b : jr z,.rc_sigfila
        ld hl,col_act : inc (hl) : jr .rc_col
.rc_sigfila:
        ld a,(fil_act) : ld b,a : ld a,(fil_fin) : cp b : jr z,.rc_libre
        ld hl,fil_act : inc (hl) : jr .rc_fila
.rc_libre:
        or a
        ret

; Carry=1 si hay suelo sólido justo bajo los pies (y+16)
hay_suelo:
        ld a,(jpy) : add a,16 : srl a : srl a : srl a : ld b,a
        ld a,(jpx) : inc a : srl a : srl a : srl a : ld (col_ini),a
        ld a,(jpx) : add a,14 : srl a : srl a : srl a : ld (col_fin),a
        ld a,(col_ini) : ld (col_act),a
.hs_col:
        ld a,(jpy) : add a,16 : srl a : srl a : srl a : ld b,a
        ld a,(col_act) : ld c,a
        call es_pared
        ret c
        ld a,(col_act) : ld b,a : ld a,(col_fin) : cp b : jr z,.hs_no
        ld hl,col_act : inc (hl) : jr .hs_col
.hs_no:
        or a
        ret

actualizar_celda_johnny:
        ld a,(jpx) : srl a : srl a : srl a : ld (jx),a
        ld a,(jpy) : srl a : srl a : srl a : ld (jy),a
        ret

; Mueve Johnny horizontalmente 3 píxeles/tick, de 1 en 1 con colisión.
; Entrada: dir_mov = -1 o +1
mover_horizontal:
        ld b,3
.mh_bucle:
        push bc
        ld a,(jpx) : ld hl,dir_mov : add a,(hl) : ld (cand_x),a
        cp 241
        jr nc,.mh_fin
        ld a,(jpy) : ld (cand_y),a
        call rect_colisiona
        jr c,.mh_fin
        ld a,(cand_x) : ld (jpx),a
        pop bc
        djnz .mh_bucle
        ret
.mh_fin:
        pop bc
        ret

; Movimiento vertical según vy (con signo), de 1 en 1 con colisión
mover_vertical:
        ld a,(vy) : or a : ret z
        bit 7,a
        jr nz,.mv_arriba
        ld b,a                  ; vy positivo: bajar vy píxeles
.mv_baja:
        push bc
        ld a,(jpx) : ld (cand_x),a
        ld a,(jpy) : inc a : ld (cand_y),a
        cp 137
        jr nc,.mv_toca_suelo
        call rect_colisiona
        jr c,.mv_toca_suelo
        ld a,(cand_y) : ld (jpy),a
        pop bc
        djnz .mv_baja
        ret
.mv_toca_suelo:
        pop bc
        ld a,1 : ld (en_suelo),a
        xor a : ld (vy),a
        ret
.mv_arriba:
        neg
        ld b,a
.mv_sube:
        push bc
        ld a,(jpx) : ld (cand_x),a
        ld a,(jpy) : dec a : ld (cand_y),a
        cp 255
        jr z,.mv_techo
        call rect_colisiona
        jr c,.mv_techo
        ld a,(cand_y) : ld (jpy),a
        pop bc
        djnz .mv_sube
        ret
.mv_techo:
        pop bc
        ld a,1 : ld (vy),a
        ret

; Acerca una posición píxel a su objetivo (celda*8) máx. 3 px/tick.
; HL=puntero posición, A=objetivo. Si el salto es grande (wrap del
; enemigo 2), teletransporta.
acercar_pixel:
        ld b,a
        ld a,(hl)
        cp b
        ret z
        jr c,.ap_sube
        sub b                   ; distancia hacia abajo
        cp 13
        jr nc,.ap_tele
        cp 4
        jr c,.ap_llega
        ld a,(hl) : sub 3 : ld (hl),a : ret
.ap_sube:
        ld a,b : sub (hl)
        cp 13
        jr nc,.ap_tele
        cp 4
        jr c,.ap_llega
        ld a,(hl) : add a,3 : ld (hl),a : ret
.ap_llega:
        ld (hl),b
        ret
.ap_tele:
        ld (hl),b
        ret

actualizar_enemigos_pixel:
        ld a,(e1_act) : or a : jr z,.ae_e2
        ld a,(e1_w) : add a,a : add a,a : add a,a
        ld hl,e1_px : call acercar_pixel
.ae_e2:
        ld a,(e2_act) : or a : jr z,.ae_e4
        ld a,(e2_splash) : or a : jr nz,.ae_e4  ; salpicando: quieta en el suelo
        ld a,(e2_k) : add a,a : add a,a : add a,a
        ld hl,e2_py : call acercar_pixel
.ae_e4:
        ld a,(e4_act) : or a : jr z,.ae_e5
        ld a,(e4_o) : add a,a : add a,a : add a,a
        ld hl,e4_py : call acercar_pixel
.ae_e5:
        ld a,(e3_act) : or a : ret z
        ld a,(tipo_v) : cp 1 : ret nz
        ld a,(e3_g) : add a,a : add a,a : add a,a
        ld hl,e5_px : jp acercar_pixel

; Colisión AABB Johnny (inset) con rectángulo enemigo:
; B=enemigo x, C=enemigo y, D=ancho, E=alto -> carry=1 si toca
toca_johnny:
        ld a,(jpx) : add a,14 : cp b : jr c,.tj_no : jr z,.tj_no
        ld a,b : add a,d : dec a : ld d,a
        ld a,(jpx) : inc a : cp d : jr nc,.tj_no
        ld a,(jpy) : add a,15 : cp c : jr c,.tj_no : jr z,.tj_no
        ld a,c : add a,e : dec a : ld e,a
        ld a,(jpy) : inc a : cp e : jr nc,.tj_no
        scf
        ret
.tj_no:
        or a
        ret

colisiones_enemigos_pixel:
        ld a,(e1_act) : or a : jr z,.ce_e2
        ld a,(e1_px) : ld b,a
        ld a,(e1_q) : add a,a : add a,a : add a,a : ld c,a
        ld d,16 : ld e,8
        call toca_johnny
        jr c,.ce_muerto
.ce_e2:
        ld a,(e2_act) : or a : jr z,.ce_e4
        ld a,(e2_splash) : or a : jr nz,.ce_e4  ; salpicando ya no mata
        ld a,(e2_l) : add a,a : add a,a : add a,a : ld b,a
        ld a,(e2_py) : ld c,a
        ld d,8 : ld e,8
        call toca_johnny
        jr c,.ce_muerto
.ce_e4:
        ld a,(e4_act) : or a : jr z,.ce_e5
        ld a,(jpy) : cp 128 : jr nc,.ce_muerto  ; cayó al agua
        ld a,(e4_p) : add a,a : add a,a : add a,a : ld b,a
        ld a,(e4_py) : ld c,a
        ld d,8 : ld e,8
        call toca_johnny
        jr c,.ce_muerto
.ce_e5:
        ld a,(e3_act) : or a : ret z
        ld a,(tipo_v) : cp 1 : jr nz,.ce_e6
        ld a,(e5_px) : ld b,a
        ld a,(e3_f) : add a,a : add a,a : add a,a : ld c,a
        ld d,16 : ld e,8
        call toca_johnny
        ret nc
.ce_muerto:
        ld a,1 : ld (muerto),a
        ret
.ce_e6:
        ld a,(tipo_v) : cp 2 : ret nz
        ; interruptor en celda (3,7), salida en (23,15)
        ld b,24 : ld c,56 : ld d,8 : ld e,8
        call toca_johnny
        jr nc,.ce_salida
        ld a,(e3_b) : or a : jr nz,.ce_salida
        ld a,1 : ld (e3_b),a
        call pitido_bombilla
        ld hl,spr_interruptor
        ld b,21 : ld c,14 : ld d,2 : ld e,1 : ld a,0x44
        call dibujar_sprite
.ce_salida:
        ld a,(e3_b) : or a : ret z
        ld b,184 : ld c,120 : ld d,8 : ld e,8
        call toca_johnny
        ret nc
        ld a,1 : ld (ganado),a
        ret

; ---------------------------------------------------------------------
; Paso de juego: tick cada 2 frames. Johnny píxel a píxel cada tick;
; enemigos (lógica de celda) y temperatura cada 3 ticks = 6 frames,
; como en la versión CM fiel.
; ---------------------------------------------------------------------
paso_juego:
        ld hl,parpadeo : inc (hl)   ; parpadeo rayos armarios
        call parpadeo_bombillas
        ; guarda posiciones dibujadas para borrarlas al final, justo
        ; antes de redibujar (evita presentar un frame sin sprites)
        ld a,(jpx) : ld (prev_jpx),a
        ld a,(jpy) : ld (prev_jpy),a
        ld a,(e1_px) : ld (prev_e1_px),a
        ld a,(e2_py) : ld (prev_e2_py),a
        ld a,(e4_py) : ld (prev_e4_py),a
        ld a,(e5_px) : ld (prev_e5_px),a
        ; suelo antes de moverse
        ld a,(vy) : bit 7,a : jr nz,.pj_horizontal
        call hay_suelo
        jr nc,.pj_sin_suelo
        ld a,1 : ld (en_suelo),a
        xor a : ld (vy),a
        jr .pj_horizontal
.pj_sin_suelo:
        xor a : ld (en_suelo),a
.pj_horizontal:
        xor a : ld (movio),a
        ld bc,0xdffe            ; P derecha
        in a,(c)
        bit 0,a
        jr nz,.pj_izquierda
        ld a,1 : ld (dir_mov),a
        xor a : ld (dir_h),a
        call mover_horizontal
        ld a,1 : ld (movio),a
.pj_izquierda:
        ld bc,0xdffe            ; O izquierda
        in a,(c)
        bit 1,a
        jr nz,.pj_anim
        ld a,255 : ld (dir_mov),a
        ld a,1 : ld (dir_h),a
        call mover_horizontal
        ld a,1 : ld (movio),a
.pj_anim:
        ld a,(movio) : or a : jr z,.pj_salto
        ld hl,anim_cont : inc (hl)
        ld a,(anim_cont) : cp 3 : jr c,.pj_salto
        xor a : ld (anim_cont),a
        call alternar_frame
.pj_salto:
        ld a,(en_suelo) : or a : jr z,.pj_vertical
        ld bc,0xfbfe            ; Q saltar
        in a,(c)
        bit 0,a
        jr nz,.pj_vertical
        ld a,251 : ld (vy),a    ; vy=-5 px/tick
        xor a : ld (en_suelo),a : ld (grav_cont),a
.pj_vertical:
        ld a,(en_suelo) : or a : jr nz,.pj_celda
        call mover_vertical
        ld a,(en_suelo) : or a : jr nz,.pj_celda
        ld hl,grav_cont : inc (hl)
        ld a,(grav_cont) : cp 2 : jr c,.pj_celda
        xor a : ld (grav_cont),a
        ld a,(vy) : cp 6 : jr z,.pj_celda
        inc a : ld (vy),a
.pj_celda:
        call actualizar_celda_johnny
        call recoger_bombilla
        ; puerta abierta: solape píxel con la columna de la puerta
        ld a,(puerta_abierta) : or a : jr z,.pj_enemigos
        ld a,(pux) : add a,a : add a,a : add a,a : ld b,a
        ld a,(puy) : add a,a : add a,a : add a,a : ld c,a
        ld d,8 : ld e,24
        call toca_johnny
        jr nc,.pj_enemigos
        ld a,1 : ld (siguiente),a
        call pitido_puerta
        ret
.pj_enemigos:
        ld a,(fase_enemigos) : or a : jr nz,.pj_pixel
        ; lógica de celda de enemigos + temperatura (cada 6 frames)
        ld hl,(temp)
        ld a,(temp_inc) : ld e,a : ld d,0
        add hl,de
        ld (temp),hl
        call dibujar_temperatura
        call aviso_temperatura  ; pitidos si casi al máximo
        ld hl,(temp)
        ld de,20*256+1
        or a
        sbc hl,de
        jr c,.pj_logica
        ld a,(test_mode)
        or a
        jr z,.pj_temp_mata
        ld hl,2*256             ; modo test: termómetro a cero
        ld (temp),hl
        jr .pj_logica
.pj_temp_mata:
        ld a,1 : ld (muerto),a
        call borrar_sprites
        jp dibujar_sprites
.pj_logica:
        call enemigo1
        call enemigo2
        call enemigo3
        call enemigo4
.pj_pixel:
        ld hl,fase_enemigos : inc (hl)
        ld a,(fase_enemigos) : cp 3 : jr c,.pj_actualiza
        xor a : ld (fase_enemigos),a
.pj_actualiza:
        call actualizar_enemigos_pixel
        call colisiones_enemigos_pixel
        call borrar_sprites
        jp dibujar_sprites


alternar_frame:
        ld a,(cframe)
        xor 1
        ld (cframe),a
        ret

; Carry=1 si bajo Johnny (jy+2, jx y jx+1) no hay pared
suelo_libre:
        ld a,(jy)
        add a,2
        ld b,a
        ld a,(jx)
        ld c,a
        call es_pared
        jr c,.sl_no
        inc c
        call es_pared
        jr c,.sl_no
        scf
        ret
.sl_no:
        or a
        ret

; Parpadeo ocasional de una bombilla encendida (falso contacto):
; cada ~3-5 s una bombilla encendida elegida al azar se apaga y
; enciende unas veces. Solo cambia el atributo en mapa_ram; no
; afecta a puntos, puerta ni colisiones.
parpadeo_bombillas:
        ld a,(bomb_parp_fase)
        or a
        jr nz,.pb_activo
        ld hl,bomb_parp_cont
        dec (hl)
        ret nz
        ld a,(puntos)
        or a
        jr nz,.pb_elegir
        ld a,25
        ld (bomb_parp_cont),a
        ret
.pb_elegir:
        ld a,r
        ld b,a
        ld a,(parpadeo)
        xor b
        ld (bomb_azar),a
        ld c,a
        ld a,(puntos)
        ld b,a
        ld a,c
.pb_mod:
        cp b
        jr c,.pb_mod_ok
        sub b
        jr .pb_mod
.pb_mod_ok:
        ld (bomb_parp_obj),a
        xor a
        ld (bomb_parp_vistas),a
        ld hl,mapa_ram
        ld b,0
.pb_fila:
        ld c,0
.pb_col:
        ld a,(hl)
        cp GLIFO_BOMBILLA
        jr nz,.pb_sig
        inc hl
        ld a,(hl)
        dec hl
        cp 0x46
        jr nz,.pb_sig
        ld a,(bomb_parp_vistas)
        ld e,a
        ld a,(bomb_parp_obj)
        cp e
        jr z,.pb_encontrada
        inc e
        ld a,e
        ld (bomb_parp_vistas),a
.pb_sig:
        inc hl
        inc hl
        inc c
        ld a,c
        cp 32
        jr nz,.pb_col
        inc b
        ld a,b
        cp 19
        jr nz,.pb_fila
        ld a,25
        ld (bomb_parp_cont),a
        ret
.pb_encontrada:
        inc hl
        ld (bomb_parp_ptr),hl
        ld a,b
        ld (bomb_parp_fila),a
        ld a,c
        ld (bomb_parp_col),a
        ld a,6
        ld (bomb_parp_fase),a
        ld a,3
        ld (bomb_parp_cont),a
        xor a                   ; se apaga (INK 0)
        jr .pb_aplica
.pb_activo:
        ld hl,bomb_parp_cont
        dec (hl)
        ret nz
        ld hl,bomb_parp_fase
        dec (hl)
        ld a,(hl)
        or a
        jr z,.pb_fin
        bit 0,a
        jr nz,.pb_encender
        ld a,3
        ld (bomb_parp_cont),a
        xor a
        jr .pb_aplica
.pb_encender:
        ld a,3
        ld (bomb_parp_cont),a
        ld a,0x46
        jr .pb_aplica
.pb_fin:
        ld a,(bomb_azar)
        and 63
        add a,75
        ld (bomb_parp_cont),a
        ld a,0x46               ; queda encendida
.pb_aplica:
        ld hl,(bomb_parp_ptr)
        ld (hl),a
        ld a,(bomb_parp_fila)
        ld b,a
        ld a,(bomb_parp_col)
        ld c,a
        jp redibujar_celda

; Bombilla sobre la cabeza (líneas 1130 y 3500 del BASIC).
; Al recogerla queda encendida en INK 6 BRIGHT y suma una sola vez:
; la detección exige INK 1, así que pasar de nuevo no vuelve a sumar.
recoger_bombilla:
        ld a,(jy)
        dec a
        ld b,a
        ld a,(jx)
        dec a
        ld c,a
        ld d,4                  ; columnas jx-1 .. jx+2
.rb_bucle:
        push bc
        push de
        call celda_mapa
        ld a,(hl)
        cp GLIFO_BOMBILLA
        jr nz,.rb_siguiente
        inc hl
        ld a,(hl)
        and 7
        cp 1
        jr nz,.rb_siguiente
        ; encontrada: queda encendida (mismo glifo, INK 6 BRIGHT)
        pop de
        pop bc
        push bc
        call celda_mapa
        inc hl
        ld (hl),0x46
        pop bc
        call redibujar_celda
        ld hl,puntos
        inc (hl)
        call marcadores
        call pitido_bombilla
        ld a,(puntos)
        ld b,a
        ld a,(bl)
        cp b
        jr nz,.rb_fin
        jr c,.rb_fin            ; puntos<bl (no debería pasar)
        ; abrir puerta: celdas (puy..puy+2, pux) en blanco INK 1
        ld a,1
        ld (puerta_abierta),a
        ld a,(puy)
        ld b,a
        ld d,3
.rb_puerta:
        push bc
        push de
        ld a,(pux)
        ld c,a
        push bc
        call celda_mapa
        ld (hl),GLIFO_BLANCO
        inc hl
        ld (hl),1
        pop bc
        call redibujar_celda
        pop de
        pop bc
        inc b
        dec d
        jr nz,.rb_puerta
        call pitido_puerta
.rb_fin:
        ret
.rb_siguiente:
        pop de
        pop bc
        inc c
        dec d
        jr nz,.rb_bucle
        ret

; --- Enemigo 1: patrulla horizontal (rutina 2500) ---
enemigo1:
        ld a,(e1_act)
        or a
        ret z
        ld a,(e1_z)
        or a
        jr nz,.e1_izquierda
        ld hl,e1_w
        inc (hl)
        ld a,(e1_dw)
        ld b,a
        ld a,(e1_w)
        cp b
        jr c,.e1_choque
        jr z,.e1_choque
        ld a,1
        ld (e1_z),a
.e1_izquierda:
        ld a,(e1_z)
        or a
        jr z,.e1_choque
        ld hl,e1_w
        dec (hl)
        ld a,(e1_iw)
        ld b,a
        ld a,(e1_w)
        cp b
        jr nc,.e1_choque
        xor a
        ld (e1_z),a
.e1_choque:
        ld a,(jy)
        inc a
        ld b,a
        ld a,(e1_q)
        cp b
        ret nz
        ld a,(jx)
        ld b,a
        ld a,(e1_w)
        sub b                   ; w-jx
        inc a                   ; en 0..2 si se tocan
        cp 3
        ret nc
        ld a,1
        ld (muerto),a
        ret

; --- Enemigo 2: caída vertical (rutina 2600) ---
enemigo2:
        ld a,(e2_act)
        or a
        ret z
        ld a,(e2_splash)
        or a
        jr z,.e2_cae
        dec a                   ; salpicando en el suelo (glifo \r)
        ld (e2_splash),a
        ret nz
        ld a,(e2_uk)            ; fin de salpicadura: gota arriba otra vez
        ld (e2_k),a
        add a,a : add a,a : add a,a
        ld (e2_py),a            ; teletransporte píxel (no subir flotando)
        ret
.e2_cae:
        ld hl,e2_k
        inc (hl)
        ld a,(e2_dk)
        ld b,a
        ld a,(e2_k)
        cp b
        jr c,.e2_choque
        jr z,.e2_choque
        ld a,12                 ; toca suelo: salpica 12 pasos, 4 frames x 3 pasos
        ld (e2_splash),a
        ld a,(e2_k) : add a,a : add a,a : add a,a
        ld (e2_py),a            ; salpicadura fija en el suelo, sin deslizar
        call pitido_corto
        ret
.e2_choque:
        ld a,(jx)
        ld b,a
        ld a,(e2_l)
        cp b
        jr z,.e2_fila
        dec a
        cp b
        ret nz
.e2_fila:
        ld a,(jy)
        ld b,a
        ld a,(e2_k)
        cp b
        jr z,.e2_muerto
        dec a
        cp b
        ret nz
.e2_muerto:
        ld a,1
        ld (muerto),a
        ret

; --- Enemigo 3/5/6 según tipo_v (rutinas 2700 / 8000 / 8100) ---
enemigo3:
        ld a,(e3_act)
        or a
        ret z
        ld a,(tipo_v)
        or a
        jr z,.e3_explosion
        cp 1
        jp z,enemigo5
        jp enemigo6
.e3_explosion:
        ld hl,e3_ce3
        dec (hl)
        ld a,(e3_ce3)
        cp 4
        jr nc,.e3_reinicia
        ; peligro si Johnny está cerca del contador
        ld a,(e3_f)
        sub 2
        ld b,a
        ld a,(jy)
        cp b
        jr c,.e3_reinicia
        jr z,.e3_reinicia
        ld a,(e3_f)
        add a,2
        ld b,a
        ld a,(jy)
        cp b
        jr nc,.e3_reinicia
        ld a,(e3_g)
        sub 4
        ld b,a
        ld a,(jx)
        cp b
        jr c,.e3_reinicia
        jr z,.e3_reinicia
        ld a,(e3_g)
        add a,4
        ld b,a
        ld a,(jx)
        cp b
        jr nc,.e3_reinicia
        ld a,1
        ld (muerto),a
.e3_reinicia:
        ld a,(e3_ce3)
        or a
        ret nz
        ld a,(e3_ce3m)
        ld (e3_ce3),a
        ret

; --- Enemigo 5: patrulla en la oficina (rutina 8000) ---
enemigo5:
        ld a,(e3_b)
        xor 1
        ld (e3_b),a
        ld a,(e3_po)
        or a
        jr nz,.e5_izquierda
        ld hl,e3_g
        inc (hl)
        ld a,(e3_ce3m)
        ld b,a
        ld a,(e3_g)
        cp b
        jr c,.e5_choque
        jr z,.e5_choque
        ld a,1
        ld (e3_po),a
.e5_izquierda:
        ld a,(e3_po)
        or a
        jr z,.e5_choque
        ld hl,e3_g
        dec (hl)
        ld a,(e3_ce3)
        ld b,a
        ld a,(e3_g)
        cp b
        jr nc,.e5_choque
        xor a
        ld (e3_po),a
.e5_choque:
        ld a,(jy)
        inc a
        ld b,a
        ld a,(e3_f)
        cp b
        ret nz
        ld a,(e3_g)
        ld b,a
        ld a,(jx)
        sub b
        inc a                   ; jx-g+1 en 0..3 si se tocan (x>g-2 y x<g+3)
        cp 4
        ret nc
        ld a,1
        ld (muerto),a
        ret

; --- Enemigo 6: láser y interruptor del cuarto de clima (rutina 8100) ---
enemigo6:
        ld a,(e3_g)
        cp 10
        jr nc,.e6_interruptor
        ld a,(e3_f)
        xor 1
        ld (e3_f),a
        ld a,(jy)
        cp 14
        jr c,.e6_interruptor
        ld a,(jx)
        cp 5
        jr c,.e6_interruptor
        cp 14
        jr nc,.e6_interruptor
        ld a,1
        ld (muerto),a
.e6_interruptor:
        ld a,(jy)
        cp 7
        jr nz,.e6_final
        ld a,(jx)
        cp 3
        jr nz,.e6_final
        ld a,(e3_b)
        or a
        jr nz,.e6_final
        ld a,1
        ld (e3_b),a
        call pitido_bombilla
        ld hl,spr_interruptor
        ld b,21
        ld c,14
        ld d,2
        ld e,1
        ld a,0x44
        call dibujar_sprite
.e6_final:
        ld a,(e3_b)
        or a
        jr z,.e6_avanza
        ld a,(jy)
        cp 15
        jr nz,.e6_avanza
        ld a,(jx)
        cp 23
        jr nz,.e6_avanza
        ld a,1
        ld (ganado),a
.e6_avanza:
        ld hl,e3_g
        inc (hl)
        ld a,(e3_g)
        cp 21
        ret c
        xor a
        ld (e3_g),a
        ret

; --- Enemigo 4: patrulla vertical en la cloaca (rutina 2800) ---
enemigo4:
        ld a,(e4_act)
        or a
        ret z
        ld a,(e4_r)
        or a
        jr nz,.e4_baja
        ld hl,e4_o
        dec (hl)
.e4_baja:
        ld a,(e4_r)
        or a
        jr z,.e4_limites
        ld hl,e4_o
        inc (hl)
.e4_limites:
        ld a,(e4_i)
        ld b,a
        ld a,(e4_o)
        cp b
        jr nc,.e4_limite2
        ld a,1
        ld (e4_r),a
.e4_limite2:
        ld a,(e4_u)
        ld b,a
        ld a,(e4_o)
        cp b
        jr c,.e4_choque
        jr z,.e4_choque
        xor a
        ld (e4_r),a
.e4_choque:
        ld a,(jy)
        cp 16
        jr c,.e4_columna
        ld a,1                  ; cayó al agua (y>15)
        ld (muerto),a
        ret
.e4_columna:
        ld a,(jx)
        ld b,a
        ld a,(e4_p)
        cp b
        jr z,.e4_fila
        dec a
        cp b
        ret nz
.e4_fila:
        ld a,(jy)
        ld b,a
        ld a,(e4_o)
        cp b
        jr z,.e4_muerto
        dec a
        cp b
        ret nz
.e4_muerto:
        ld a,1
        ld (muerto),a
        ret

; ---------------------------------------------------------------------
; Dibujo y borrado de sprites
; ---------------------------------------------------------------------
dibujar_johnny_pixel:
        ld a,(dir_h)
        or a
        jr nz,.djp_izq
        ld a,(cframe)
        or a
        ld hl,spr_johnny_der0
        jr z,.djp_dibuja
        ld hl,spr_johnny_der1
        jr .djp_dibuja
.djp_izq:
        ld a,(cframe)
        or a
        ld hl,spr_johnny_izq0
        jr z,.djp_dibuja
        ld hl,spr_johnny_izq1
.djp_dibuja:
        ld a,(jpy)
        ld b,a
        ld a,(jpx)
        ld c,a
        ld d,2
        ld e,2
        ld a,6
        jp dibujar_sprite_pixel

borrar_sprites:
        call borrar_flecha      ; flecha de salida (si puerta abierta)
        ld a,(prev_jpy)
        ld b,a
        ld a,(prev_jpx)
        ld c,a
        ld d,2
        ld e,2
        call borrar_zona_pixel
        call dibujar_johnny_pixel   ; Johnny visible cuanto antes
        ld a,(e1_act)
        or a
        jr z,.bs_e2
        ld a,(e1_q)
        add a,a : add a,a : add a,a
        ld b,a
        ld a,(prev_e1_px)
        ld c,a
        ld d,2
        ld e,1
        call borrar_zona_pixel
.bs_e2:
        ld a,(e2_act)
        or a
        jr z,.bs_e4
        ld a,(prev_e2_py)
        ld b,a
        ld a,(e2_l)
        dec a                   ; zona ancha: salpicadura de 3 celdas
        add a,a : add a,a : add a,a
        ld c,a
        ld d,3
        ld e,1
        call borrar_zona_pixel
.bs_e4:
        ld a,(e4_act)
        or a
        jr z,.bs_e3
        ld a,(prev_e4_py)
        ld b,a
        ld a,(e4_p)
        add a,a : add a,a : add a,a
        ld c,a
        ld d,1
        ld e,1
        call borrar_zona_pixel
.bs_e3:
        ld a,(e3_act)
        or a
        ret z
        ld a,(tipo_v)
        or a
        jr z,.bs_explosion
        cp 1
        jr z,.bs_enemigo5
        ; láser enemigo 6: fila 15, columnas 6-14
        ld b,15
        ld c,6
        ld d,9
        ld e,1
        jp borrar_zona
.bs_enemigo5:
        ld a,(e3_f)
        add a,a : add a,a : add a,a
        ld b,a
        ld a,(prev_e5_px)
        ld c,a
        ld d,2
        ld e,1
        jp borrar_zona_pixel
.bs_explosion:
        ; borrar siempre: si no, al reiniciarse ce3 los rayos quedaban
        ; estáticos en pantalla y tardaban un ciclo entero en irse
        ld a,(e3_f)
        ld b,a
        ld a,(e3_g)
        sub 2
        ld c,a
        ld d,2
        ld e,1
        call borrar_zona
        ld a,(e3_f)
        ld b,a
        ld a,(e3_g)
        add a,2
        ld c,a
        ld d,2
        ld e,1
        jp borrar_zona

; Glifo de la gota (enemigo 2) según su fase: cayendo alterna gota
; con forma de gota normal/estirada, cerca del suelo se aplana, y
; al salpicar pasa por 4 frames de gotitas (24x8, 3 celdas).
; Devuelve HL = sprite.
glifo_gota:
        ld a,(e2_splash)
        or a
        jr z,.gg_cae
        cp 10
        ld hl,spr_splash1       ; impacto: corona de gotitas (pasos 12-10)
        ret nc
        cp 7
        ld hl,spr_splash2       ; gotitas salen hacia fuera (9-7)
        ret nc
        cp 4
        ld hl,spr_splash3       ; gotitas caen lejos (6-4)
        ret nc
        ld hl,spr_splash4       ; charco final
        ret
.gg_cae:
        ld a,(e2_dk)
        ld b,a
        ld a,(e2_k)
        sub b                   ; distancia al suelo (negativa)
        cp -2
        jr c,.gg_alterna
        ld hl,spr_gota2         ; pegada al suelo: se aplana
        ret
.gg_alterna:
        ld a,(e2_k)
        and 1
        ld hl,spr_gota0         ; gota con forma de gota
        ret z
        ld hl,spr_gota1         ; gota estirada al caer
        ret

dibujar_sprites:
        ; enemigo 1
        ld a,(e1_act)
        or a
        jr z,.ds_e2
        ; cucaracha original sin animar: UDG originales según
        ; sentido de patrulla (z=0 derecha, z=1 izquierda)
        ld a,(e1_z)
        or a
        ld hl,spr_cuca_der0
        jr z,.ds_e1_dibuja
        ld hl,spr_cuca_izq0
.ds_e1_dibuja:
        ld a,(e1_q)
        add a,a : add a,a : add a,a
        ld b,a
        ld a,(e1_px)
        ld c,a
        ld d,2
        ld e,1
        ld a,3
        call dibujar_sprite_pixel
.ds_e2:
        ld a,(e2_act)
        or a
        jr z,.ds_e4
        call glifo_gota         ; HL = glifo según caída/salpicadura
        ld a,(e2_py)
        ld b,a
        ld a,(e2_splash)
        or a
        jr z,.ds_e2_gota
        ld a,(e2_l)             ; salpicadura: 3 celdas centradas
        dec a
        add a,a : add a,a : add a,a
        ld c,a
        ld d,3
        jr .ds_e2_dibuja
.ds_e2_gota:
        ld a,(e2_l)
        add a,a : add a,a : add a,a
        ld c,a
        ld d,1
.ds_e2_dibuja:
        ld e,1
        ld a,5
        call dibujar_sprite_pixel
.ds_e4:
        ld a,(e4_act)
        or a
        jr z,.ds_e3
        ld a,(e4_r)
        or a
        ld hl,spr_enemigo4a
        jr z,.ds_e4_dibuja
        ld hl,spr_enemigo4b
.ds_e4_dibuja:
        ld a,(e4_py)
        ld b,a
        ld a,(e4_p)
        add a,a : add a,a : add a,a
        ld c,a
        ld d,1
        ld e,1
        ld a,0x41
        call dibujar_sprite_pixel
.ds_e3:
        ld a,(e3_act)
        or a
        jp z,.ds_johnny
        ld a,(tipo_v)
        or a
        jr z,.ds_explosion
        cp 1
        jr z,.ds_enemigo5
        ; láser enemigo 6 si g<10
        ld a,(e3_g)
        cp 10
        jp nc,.ds_johnny
        ld a,(e3_f)
        or a
        ld hl,spr_peligro_b
        jr z,.ds_laser
        ld hl,spr_peligro_a
.ds_laser:
        ld (laser_sprite),hl
        ld c,6
        ld b,4
.ds_laser_bucle:
        push bc
        ld hl,(laser_sprite)
        ld b,15
        ld d,2
        ld e,1
        ld a,0x44
        call dibujar_sprite
        pop bc
        inc c
        inc c
        djnz .ds_laser_bucle
        ; última celda del láser (columna 14)
        ld hl,(laser_sprite)
        ld b,15
        ld c,14
        ld d,1
        ld e,1
        ld a,0x44
        call dibujar_sprite
        jr .ds_johnny
.ds_enemigo5:
        ld a,(e3_b)
        or a
        ld hl,spr_enemigo5a
        jr z,.ds_e5_dibuja
        ld hl,spr_enemigo5b
.ds_e5_dibuja:
        ld a,(e3_f)
        add a,a : add a,a : add a,a
        ld b,a
        ld a,(e5_px)
        ld c,a
        ld d,2
        ld e,1
        ld a,4
        call dibujar_sprite_pixel
        jr .ds_johnny
.ds_explosion:
        ld a,(e3_ce3)
        cp 4
        jp nc,.ds_johnny
        ld a,(parpadeo)         ; rayos intermitentes como el OVER 1
        bit 2,a                   ; del BASIC (parpadeo ~160 ms, no estáticos)
        jp nz,.ds_johnny
        ld hl,spr_explosion_izq
        ld a,(e3_f)
        ld b,a
        ld a,(e3_g)
        sub 2
        ld c,a
        ld d,2
        ld e,1
        ld a,4
        call dibujar_sprite
        ld hl,spr_explosion_der
        ld a,(e3_f)
        ld b,a
        ld a,(e3_g)
        add a,2
        ld c,a
        ld d,2
        ld e,1
        ld a,4
        call dibujar_sprite
.ds_johnny:
        jp dibujar_flecha       ; flecha de salida si puerta abierta

; Flecha de salida: al abrirse la puerta (columna 31) aparece una
; flecha amarilla brillante a su izquierda, en la fila central de
; la puerta, oscilando entre columnas 28 y 29 para llamar la
; atención. Solo con puerta abierta; al morir/cambiar de pantalla
; cargar_pantalla la reinicia. No es sólida ni afecta a colisiones.
borrar_flecha:
        ld a,(puerta_abierta)
        or a
        ret z
        ld a,(puy)
        inc a
        ld b,a
        ld c,28
        ld d,3
        ld e,1
        jp borrar_zona
dibujar_flecha:
        ld a,(puerta_abierta)
        or a
        ret z
        ld hl,spr_flecha
        ld a,(puy)
        inc a
        ld b,a
        ld a,(parpadeo)
        bit 3,a                 ; oscila cada ~0,32 s
        ld c,28
        jr z,.df_dibuja
        ld c,29
.df_dibuja:
        ld d,2
        ld e,1
        ld a,0x46               ; INK 6 BRIGHT 1 (amarillo)
        jp dibujar_sprite

; ---------------------------------------------------------------------
; Muerte, fin de juego y final (rutinas 3000, 8500 y 9000)
; ---------------------------------------------------------------------
muerte:
        ; Johnny parpadea en colores con pitidos
        ld b,7
        xor a
        ld (muerte_color),a
.mu_bucle:
        push bc
        ld a,(muerte_color)
        ld (attr_tmp2),a
        ; pone el atributo de las 4 celdas de Johnny
        ld a,(jy)
        ld b,a
        ld a,(jx)
        ld c,a
        call .mu_attr
        inc c
        call .mu_attr
        inc b
        call .mu_attr
        dec c
        call .mu_attr
        ld hl,806
        ld a,(muerte_color)
        ld e,a
        ld d,0
        sla e
        sla e
        sla e
        sla e
        sla e
        sla e
        or a
        sbc hl,de
        ld de,15
        call pitido
        ld b,4
        call espera_frames
        ld hl,muerte_color
        inc (hl)
        pop bc
        djnz .mu_bucle
        ld hl,vidas
        dec (hl)
        jr nz,.mu_sigue
        call marcadores         ; HUD a 0 antes del fin de juego
        jr .fj_inicio
.mu_sigue:
        jp partida
.fj_inicio:
        ; fin de juego
        call espera_soltar
        ld b,20
.fj_bucle:
        push bc
        xor a
        ld (muerte_color),a
.fj_color:
        ld hl,txt_fin
        ld b,20
        ld c,3
        ld a,(muerte_color)
        call imprimir_texto_lista
        ld b,3
        call espera_frames
        call tecla_pulsada
        or a
        jr nz,.fj_salir
        ld hl,muerte_color
        inc (hl)
        ld a,(muerte_color)
        cp 8
        jr c,.fj_color
        pop bc
        djnz .fj_bucle
        jp titulo
.fj_salir:
        pop bc
        jp titulo
.mu_attr:
        push bc
        call dir_pantalla
        ld a,(attr_tmp2)
        ld (de),a
        pop bc
        ret

; Imprime lista de glifos txt_fin (21) en B=fila C=columna A=atributo
imprimir_texto_lista:
        ld (txt_attr),a
        ld a,b
        ld (txt_fila),a
        ld a,c
        ld (txt_col),a
        ld hl,txt_fin
        ld (txt_ptr),hl
        ld b,21
.itl_bucle:
        push bc
        ld hl,(txt_ptr)
        ld a,(hl)
        inc hl
        ld (txt_ptr),hl
        ld (itl_glifo),a
        ld a,(txt_fila)
        ld b,a
        ld a,(txt_col)
        ld c,a
        ld a,(txt_attr)
        ld e,a
        ld a,(itl_glifo)
        call dibujar_celda
        ld hl,txt_col
        inc (hl)
        pop bc
        djnz .itl_bucle
        ret

final_juego:
        call cls
        ld hl,mapa_final
        ld a,22
        ld b,0
        call dibujar_mapa
        ld b,41
        ld hl,806
.fj2_bucle:
        push bc
        push hl
        ld de,12
        call pitido
        pop hl
        ld de,18
        or a
        sbc hl,de
        pop bc
        djnz .fj2_bucle
        call espera_soltar
.fj2_espera:
        call tecla_pulsada
        or a
        jr z,.fj2_espera
        jp titulo

; ---------------------------------------------------------------------
; Datos generados (gráficos y pantallas del original)
; ---------------------------------------------------------------------
        include "datos.inc"

; ---------------------------------------------------------------------
; Variables
; ---------------------------------------------------------------------
celda_fuera: db 0,2             ; glifo blanco, INK 2 = pared
attr_tmp:   ds 1
attr_tmp2:  ds 1
mapa_ptr:   ds 2
mapa_filas: ds 1
mapa_fila:  ds 1
zona_fila:  ds 1
zona_col:   ds 1
zona_ancho: ds 1
zona_alto:  ds 1
zona_cuenta: ds 1
spr_ptr:    ds 2
spr_attr:   ds 1
spr_fila:   ds 1
spr_col:    ds 1
spr_ancho:  ds 1
spr_alto:   ds 1
spr_cuenta: ds 1
spr_glifo:  ds 1
txt_ptr:    ds 2
txt_attr:   ds 1
txt_fila:   ds 1
txt_col:    ds 1
itl_glifo:  ds 1
test_mode:  ds 1
test_msg_cont: ds 1
musica_on:  ds 1
musica_contexto: ds 1
musica_tabla: ds 2
musica_enter_prev: ds 1
musica_ptr: ds 2
musica_periodo: ds 2
musica_ciclos10: ds 1
musica_restan: ds 1
musica_slice: ds 1
scroll_pos: ds 2
titulo_frame: ds 1
laser_sprite: ds 2
temp_linea: ds 1
muerte_color: ds 1

pant:       ds 1
vidas:      ds 1
puntos:     ds 1
bl:         ds 1
puy:        ds 1
pux:        ds 1
temp_inc:   ds 1
temp:       ds 2
temp_aviso_cont: ds 1
jx:         ds 1
jy:         ds 1
jpx:        ds 1
jpy:        ds 1
vy:         ds 1
grav_cont:  ds 1
anim_cont:  ds 1
en_suelo:   ds 1
dir_mov:    ds 1
movio:      ds 1
fase_enemigos: ds 1
cand_x:     ds 1
cand_y:     ds 1
col_ini:    ds 1
col_fin:    ds 1
fil_ini:    ds 1
fil_fin:    ds 1
col_act:    ds 1
fil_act:    ds 1
e1_px:      ds 1
e2_py:      ds 1
e4_py:      ds 1
e5_px:      ds 1
pspr_ptr:   ds 2
pspr_attr:  ds 1
pspr_y:     ds 1
pspr_x:     ds 1
pspr_ancho: ds 1
pspr_alto:  ds 1
pspr_fila:  ds 1
pspr_col:   ds 1
pspr_cuenta: ds 1
pspr_cuenta2: ds 1
pspr_cx:    ds 1
pspr_cy:    ds 1
pspr_glifo: ds 2
pspr_linea: ds 1
pspr_byte:  ds 1
pspr_ypix:  ds 1
pspr_shift: ds 1
prev_jpx:   ds 1
prev_jpy:   ds 1
prev_e1_px: ds 1
prev_e2_py: ds 1
prev_e4_py: ds 1
prev_e5_px: ds 1
s:          ds 1
dir_h:      ds 1
cframe:     ds 1
puerta_abierta: ds 1
muerto:     ds 1
ganado:     ds 1
siguiente:  ds 1
e1_act:     ds 1
e1_q:       ds 1
e1_w:       ds 1
e1_iw:      ds 1
e1_dw:      ds 1
e1_z:       ds 1
e2_act:     ds 1
e2_k:       ds 1
e2_l:       ds 1
e2_uk:      ds 1
e2_dk:      ds 1
e2_splash:  ds 1
parpadeo:   ds 1               ; contador para parpadeo de rayos
bomb_parp_cont: ds 1           ; cuenta atrás del falso contacto
bomb_parp_fase: ds 1           ; 0=esperando, >0=parpadeando
bomb_parp_ptr:  ds 2           ; atributo de la bombilla elegida
bomb_parp_fila: ds 1
bomb_parp_col:  ds 1
bomb_parp_obj:  ds 1
bomb_parp_vistas: ds 1
bomb_azar:      ds 1
e3_act:     ds 1
e3_f:       ds 1
e3_g:       ds 1
e3_ce3:     ds 1
e3_ce3m:    ds 1
e3_b:       ds 1
e3_po:      ds 1
e4_act:     ds 1
e4_o:       ds 1
e4_p:       ds 1
e4_r:       ds 1
e4_u:       ds 1
e4_i:       ds 1
tipo_v:     ds 1
params_ram: ds 32
mapa_ram:   ds 19*32*2

fin_codigo:
        display "Johnny Chispas píxel: ",fin_codigo-inicio," bytes, fin en ",fin_codigo

        savetap "johnny-chispas-pixel.tap", inicio
