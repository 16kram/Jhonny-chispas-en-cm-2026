; =====================================================================
;  JOHNNY CHISPAS — versión en código máquina Z80 para ZX Spectrum 48K
;  Juego original en BASIC: Esteban Porqueras (Petabyte Soft, 2008)
;  Conversión a ensamblador Z80: 2026
;
;  Carga en 32768, entrada en 32768 (RANDOMIZE USR 32768).
;  Controles: O izquierda, P derecha, Q saltar.
;  En el título, CAPS SHIFT+1-9 empiezan en esa pantalla (extra
;  para practicar; cualquier otra tecla empieza en la 1ª).
;  CAPS SHIFT+T en el título: modo TEST invencible ON/OFF (para probar
;  pantallas sin que enemigos, agua ni temperatura quiten vidas).
;  ENTER (o botón MUSICA en el HTML): música ON/OFF en título
;  y partida. Melodía original en bucle, por defecto ON.
;  Tecla R durante la partida: reinicia y vuelve al título
;  (conserva el modo TEST elegido; vidas/puntos/pantalla se
;  reinician al empezar de nuevo desde el título).
; =====================================================================

        device zxspectrum48
        org 32768

MUS_SLICE_JUEGO equ 1       ; rodaja de melodía en partida (10 ms); con 20 ms el tick se iba a 3 frames y el juego iba más lento con música ON
FRAMES_ROM equ 23672        ; contador de frames de la interrupción de vídeo IM1 (50 Hz)
PASO_FRAMES equ 2               ; frames entre ticks (25 ticks/s); enemigos/temperatura cada 3 ticks

inicio:
        di
        ld sp,32768             ; pila en RAM libre bajo el código: no pisa mapa_ram (fin ~65K)
        im 1
        ei
        call borde_negro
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

; Tablas de dirección por fila de celdas (bitmap y atributos):
; buscar en tabla es mucho más rápido que calcular, y el borrado
; de zonas de sprites lo usa en cada tick tras el HALT.
fila_bitmap:
        dw 0x4000,0x4020,0x4040,0x4060,0x4080,0x40a0,0x40c0,0x40e0
        dw 0x4800,0x4820,0x4840,0x4860,0x4880,0x48a0,0x48c0,0x48e0
        dw 0x5000,0x5020,0x5040,0x5060,0x5080,0x50a0,0x50c0,0x50e0
fila_attr:
        dw 0x5800,0x5820,0x5840,0x5860,0x5880,0x58a0,0x58c0,0x58e0
        dw 0x5900,0x5920,0x5940,0x5960,0x5980,0x59a0,0x59c0,0x59e0
        dw 0x5a00,0x5a20,0x5a40,0x5a60,0x5a80,0x5aa0,0x5ac0,0x5ae0

; B=fila, C=columna -> HL=dirección bitmap, DE=dirección atributo
; Conserva BC.
dir_pantalla:
        push bc
        ld h,0 : ld l,b
        add hl,hl
        ld de,fila_bitmap
        add hl,de
        ld a,(hl) : inc hl : ld h,(hl) : ld l,a
        ld a,c : add a,l : ld l,a
        push hl
        ld h,0 : ld l,b
        add hl,hl
        ld de,fila_attr
        add hl,de
        ld a,(hl) : inc hl : ld h,(hl) : ld l,a
        ld a,c : add a,l : ld l,a
        ex de,hl                ; DE=atributo
        pop hl                  ; HL=bitmap
        pop bc
        ret

; Dibuja una celda: B=fila C=columna A=glifo E=atributo. Conserva BC.
dibujar_celda:
        ld (attr_tmp),a
        ld a,e
        ld (attr_tmp2),a
        push bc
        call dir_pantalla       ; HL=bitmap DE=atributo
        ld a,(attr_tmp2)
        ld (de),a
        push hl
        ld a,(attr_tmp)
        ld h,0 : ld l,a
        add hl,hl : add hl,hl : add hl,hl
        ld de,glifos
        add hl,de
        ex de,hl                ; DE=glifo
        pop hl                  ; HL=bitmap
        ld a,(de) : ld (hl),a : inc de : inc h
        ld a,(de) : ld (hl),a : inc de : inc h
        ld a,(de) : ld (hl),a : inc de : inc h
        ld a,(de) : ld (hl),a : inc de : inc h
        ld a,(de) : ld (hl),a : inc de : inc h
        ld a,(de) : ld (hl),a : inc de : inc h
        ld a,(de) : ld (hl),a : inc de : inc h
        ld a,(de) : ld (hl),a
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
; Excepción: el enganche del vagón de la pantalla 5 (índice 4)
; va en azul INK 1 BRIGHT a petición de Esteban, pero sigue
; siendo pared como cuando iba en INK 2. Se reconoce por glifo
; + atributo para no convertir en pared el agua azul brillante
; de otras pantallas.
es_pared:
        call celda_mapa
        ld a,(hl)
        cp GLIFO_ENGANCHE
        jr nz,.normal
        inc hl
        ld a,(hl)
        cp 0x41
        jr z,.si
        jr .comprueba
.normal:
        inc hl
        ld a,(hl)
.comprueba:
        and 7
        cp 2
        jr z,.si
        or a                    ; carry=0
        ret
.si:
        scf
        ret

; B=fila C=columna -> Z=1 si es fondo vacío preparado (glifo
; blanco, INK 6/PAPER 0). Solo ahí pueden pintar atributo los
; enemigos: sobre pared u objeto conservan el atributo del mapa
; y no tiñen sus píxeles. Conserva BC.
celda_fondo_vacio:
        call celda_mapa
        ld a,(hl)
        cp GLIFO_BLANCO
        ret nz
        inc hl
        ld a,(hl)
        cp 6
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
; La variante _fondo solo pinta el atributo en celdas de fondo
; vacío del mapa (explosión/flecha en partida), para no teñir
; paredes ni objetos que compartan celda.
dibujar_sprite_fondo:
        push af
        ld a,1
        ld (spr_attr_solo_fondo),a
        pop af
        jr dibujar_sprite_comun
dibujar_sprite:
        push af
        xor a
        ld (spr_attr_solo_fondo),a
        pop af
dibujar_sprite_comun:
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
        ld a,(spr_attr_solo_fondo)
        or a
        jr z,.ds_attr
        push hl                 ; HL=bitmap: celda_fondo_vacio lo pisa
        push de                 ; (sin esto flecha/rayos se XOR-eaban
        call celda_fondo_vacio  ; sobre mapa_ram y no salían)
        pop de
        pop hl
        jr nz,.ds_bitmap
.ds_attr:
        ld a,(spr_attr)
        ld (de),a
.ds_bitmap:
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

; Dibuja sprite píxel a píxel:
; HL=lista de glifos, B=ypix, C=xpix, D=ancho(celdas), E=alto, A=attr
; Sin máscara: XOR (OVER 1). Con máscara (DE=lista de glifos
; máscara paralela): sólido, pantalla=(pantalla AND NOT máscara)
; OR sprite, el fondo no se ve a través del muñeco.
dibujar_sprite_pixel:
        jp dsp_comun_pixel

; Dibuja sprite con máscara PRE-DESPLAZADO (datos *_ps):
; HL=base pre-desplazada, B=ypix, C=xpix, D=ancho(celdas),
; E=alto(celdas), A=attr. Solo copiar pares sprite,máscara por
; línea, sin desplazar en tiempo real: el redibujo tras el HALT
; de sincronismo cabe antes de que el haz llegue a los sprites.
; Variante sin atributos para Johnny: el fondo vacío ya lleva
; INK 6 en el mapa y las paredes INK 2, así Johnny se ve amarillo
; sobre el fondo sin teñir jamás los píxeles de pared/objeto de
; su celda (la parte que solape pared tomará el rojo de esta).
dibujar_sprite_ps_sin_attr:
        push af
        ld a,1
        ld (pspr_sin_attr),a
        pop af
        jr dibujar_sprite_ps_comun
dibujar_sprite_ps:
        push af
        xor a
        ld (pspr_sin_attr),a
        pop af
dibujar_sprite_ps_comun:
        ld (pspr_ptr),hl
        ld (pspr_attr),a
        ld a,b : ld (pspr_y),a
        ld a,c : ld (pspr_x),a
        ld a,d : ld (pspr_ancho),a
        ld a,e : ld (pspr_alto),a
        ; DE = puntero a los datos del desplazamiento x&7:
        ; paso = alto*8 líneas * (ancho+1) bytes * 2
        ld a,(pspr_alto) : add a,a : add a,a : add a,a
        ld (pspr_lineas),a      ; líneas totales
        ld b,a
        ld a,(pspr_ancho) : inc a
        ld (pspr_bytes),a       ; bytes por línea en los datos
        ld e,a : ld d,0
        ld hl,0
.ps_paso:
        add hl,de
        djnz .ps_paso
        add hl,hl               ; HL = paso por desplazamiento
        ex de,hl                ; DE = paso
        ld hl,(pspr_ptr)
        ld a,(pspr_x) : and 7
        jr z,.ps_ptr_ok
        ld b,a
.ps_desplaza:
        add hl,de
        djnz .ps_desplaza
.ps_ptr_ok:
        ex de,hl                ; DE = datos
        ld a,(pspr_sin_attr)
        or a
        call z,dsp_atributos_ps ; enemigos: attr con máscara y fondo vacío
        ; bytes a dibujar por línea: ancho+1 (ancho si x&7=0),
        ; recortados al borde derecho
        ld a,(pspr_bytes) : ld b,a
        ld a,(pspr_x) : and 7 : jr nz,.ps_bytes_ok
        dec b
.ps_bytes_ok:
        ld a,(pspr_x) : srl a : srl a : srl a
        ld c,a                  ; columna byte
        ld a,32 : sub c
        cp b : jr nc,.ps_bytes_fin
        ld b,a
.ps_bytes_fin:
        ld a,b : ld (pspr_dib_bytes),a
        ; dirección de la primera línea
        ld a,(pspr_y)
        cp 192 : ret nc
        call dir_linea_pixel    ; HL=pantalla, C=columna
        ld (pspr_scr),hl
        ld a,(pspr_lineas) : ld (pspr_cuenta),a
        ld a,(pspr_y) : ld (pspr_ypix),a
.ps_linea:
        ld a,(pspr_ypix) : cp 192 : jr nc,.ps_salta_linea
        ld hl,(pspr_scr)
        push hl
        ld a,(pspr_dib_bytes) : ld b,a
.ps_byte:
        ld a,(de) : inc de : ld c,a     ; sprite
        ld a,(de) : inc de              ; máscara
        cpl
        and (hl)
        or c
        ld (hl),a
        inc hl
        djnz .ps_byte
        pop hl
.ps_salta_linea:
        ; avanzar datos los bytes no dibujados de esta línea
        ld a,(pspr_bytes) : ld b,a
        ld a,(pspr_dib_bytes) : sub b : neg
        jr z,.ps_sig_linea
        add a,a
        ld c,a : ld b,0
        ex de,hl
        add hl,bc
        ex de,hl
.ps_sig_linea:
        ; siguiente línea de pantalla: inc h y ajuste de tercio
        ld hl,(pspr_scr)
        inc h
        ld a,h : and 7 : jr nz,.ps_linea_ok
        ld a,l : add a,32 : ld l,a
        jr c,.ps_linea_ok
        ld a,h : sub 8 : ld h,a
.ps_linea_ok:
        ld (pspr_scr),hl
        ld hl,pspr_ypix : inc (hl)
        ld hl,pspr_cuenta : dec (hl)
        jr nz,.ps_linea
        ret
dsp_comun_pixel:
        ld (pspr_ptr),hl
        ld (pspr_attr),a
        ld a,b : ld (pspr_y),a
        ld a,c : ld (pspr_x),a
        ld a,d : ld (pspr_ancho),a
        ld a,e : ld (pspr_alto),a
        call dsp_atributos
        jp dsp_bitmap_lento
; Atributos de las celdas cubiertas por el sprite píxel
dsp_atributos:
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
        call celda_fondo_vacio
        jr nz,.dsp_attr_sig     ; pared/objeto: no teñirlo
        call dir_pantalla       ; DE=atributo
        ld a,(pspr_attr) : ld (de),a
.dsp_attr_sig:
        ld hl,pspr_col : inc (hl)
        ld hl,pspr_cuenta2 : dec (hl)
        jr nz,.dsp_attr_col
        ld hl,pspr_fila : inc (hl)
        ld hl,pspr_cuenta : dec (hl)
        jr nz,.dsp_attr_fila
        ret

; Atributos de un sprite pre-desplazado: DE=datos del
; desplazamiento elegido. Solo se pinta el atributo en las
; celdas donde la MÁSCARA tiene algún píxel en esa posición Y
; el fondo del mapa está vacío: un enemigo tampoco tiñe ya los
; píxeles de pared/objeto con los que comparta celda (esa parte
; del enemigo toma el color del fondo). Johnny ni siquiera pasa
; por aquí: no pinta atributos. Conserva DE.
; Por fila de celdas se recorren sus líneas una sola vez,
; acumulando la ocupación por columna (pspr_ocup_cols), para
; que el redibujo tras el HALT siga cabiendo en el frame.
dsp_atributos_ps:
        ld (pspr_attr_ptr),de
        ld a,(pspr_y) : srl a : srl a : srl a : ld (pspr_fila),a
        ld a,(pspr_alto) : ld (pspr_cuenta),a
        ld a,(pspr_y) : and 7 : jr z,.dap_filas
        ld hl,pspr_cuenta : inc (hl)
.dap_filas:
        xor a : ld (pspr_cy),a
.dap_fila:
        ; columnas cubiertas y acumuladores a cero
        ld a,(pspr_ancho) : ld (pspr_cuenta2),a
        ld a,(pspr_x) : and 7 : jr z,.dap_cols_ok
        ld hl,pspr_cuenta2 : inc (hl)
.dap_cols_ok:
        ld hl,pspr_ocup_cols
        ld a,(pspr_cuenta2) : ld b,a
.dap_cero:
        ld (hl),0 : inc hl
        djnz .dap_cero
        ; líneas del sprite en esta fila de celdas:
        ; ini=cy*8-(y&7) recortado a 0, fin=ini+8 recortado
        ; a alto*8 (fin exclusivo)
        ld a,(pspr_cy) : add a,a : add a,a : add a,a
        ld b,a
        ld a,(pspr_y) : and 7 : ld c,a
        ld a,b : sub c
        jr nc,.dap_ini_ok
        xor a
.dap_ini_ok:
        ld (pspr_attr_ini),a
        ld a,b : sub c : add a,8
        ld b,a
        ld a,(pspr_lineas) : cp b : jr c,.dap_fin_ok
        ld a,b
.dap_fin_ok:
        ld (pspr_attr_fin),a
        ; HL = datos + ini*(ancho+1)*2
        ld hl,(pspr_attr_ptr)
        ld a,(pspr_attr_ini) : or a : jr z,.dap_ptr_ok
        ld b,a
        ld a,(pspr_bytes) : add a,a : ld e,a : ld d,0
.dap_ptr_linea:
        add hl,de
        djnz .dap_ptr_linea
.dap_ptr_ok:
        ld a,(pspr_attr_ini) : ld (pspr_linea),a
.dap_linea:
        ld a,(pspr_linea)
        ld b,a
        ld a,(pspr_attr_fin) : cp b : jr z,.dap_pinta
        jr c,.dap_pinta
        inc hl                  ; byte de máscara de la columna 0
        push hl
        ld de,pspr_ocup_cols
        ld a,(pspr_cuenta2) : ld b,a
.dap_byte:
        ld a,(de) : or (hl) : ld (de),a
        inc de : inc hl : inc hl
        djnz .dap_byte
        pop hl
        ; siguiente línea: +(ancho+1)*2
        ld a,(pspr_bytes) : add a,a
        ld e,a : ld d,0
        add hl,de
        ld a,(pspr_linea) : inc a : ld (pspr_linea),a
        jp .dap_linea
.dap_pinta:
        ld a,(pspr_x) : srl a : srl a : srl a : ld (pspr_col),a
        xor a : ld (pspr_cx),a
.dap_col:
        ld a,(pspr_cx)
        ld e,a : ld d,0
        ld hl,pspr_ocup_cols : add hl,de
        ld a,(hl) : or a : jr z,.dap_sig
        ld a,(pspr_fila) : cp 24 : jr nc,.dap_sig
        ld a,(pspr_col) : cp 32 : jr nc,.dap_sig
        ld a,(pspr_fila) : ld b,a
        ld a,(pspr_col) : ld c,a
        call celda_fondo_vacio
        jr nz,.dap_sig          ; pared/objeto: no teñirlo
        call dir_pantalla       ; DE=atributo
        ld a,(pspr_attr) : ld (de),a
.dap_sig:
        ld hl,pspr_cx : inc (hl)
        ld hl,pspr_col : inc (hl)
        ld a,(pspr_cx)
        ld hl,pspr_cuenta2 : cp (hl) : jp nz,.dap_col
        ld hl,pspr_cy : inc (hl)
        ld hl,pspr_fila : inc (hl)
        ld hl,pspr_cuenta : dec (hl)
        jp nz,.dap_fila
        ld de,(pspr_attr_ptr)
        ret
dsp_bitmap_lento:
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
        call dsp_aplicar_byte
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
        call dsp_aplicar_byte
        jr .dsp_sig_linea
.dsp_sin_shift:
        ld a,(pspr_byte)
        ld b,a
        call dsp_aplicar_byte
.dsp_sig_linea:
        ld hl,pspr_linea : inc (hl)
        ld a,(pspr_linea) : cp 8 : jp c,.dsp_linea
        ld hl,pspr_cx : inc (hl)
        ld a,(pspr_cx) : ld b,a : ld a,(pspr_ancho) : cp b : jp nz,.dsp_celda_x
        ld hl,pspr_cy : inc (hl)
        ld a,(pspr_cy) : ld b,a : ld a,(pspr_alto) : cp b : jp nz,.dsp_celda_y
        ret

; Aplica un byte de sprite XOR en (HL): B=sprite desplazado.
dsp_aplicar_byte:
        ld a,b
        xor (hl)
        ld (hl),a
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
        call tp_fila
        ret nz
        jr tp_resto
; Como tecla_pulsada pero ignorando CAPS SHIFT sola: en el título
; CAPS SHIFT se pulsa antes que T o el dígito y no debe empezar
; la partida por sí sola.
tecla_pulsada_sin_caps:
        ld bc,0xfefe            ; fila CAPS SHIFT-ZXCV
        in a,(c)
        and 0x1e                ; sin el bit0 (CAPS SHIFT)
        cp 0x1e
        jr nz,tp_si
tp_resto:
        ld bc,0xfdfe
        call tp_fila
        ret nz
        ld bc,0xfbfe
        call tp_fila
        ret nz
        ld bc,0xf7fe
        call tp_fila
        ret nz
        ld bc,0xeffe
        call tp_fila
        ret nz
        ld bc,0xdffe
        call tp_fila
        ret nz
        ld bc,0xbffe
        call tp_fila
        ret nz
        ld bc,0x7ffe
        call tp_fila
        ret nz
        xor a
        ret
tp_fila:
        in a,(c)
        and 0x1f
        cp 0x1f
        jr z,tp_ninguna
tp_si:
        ld a,1
        or a                    ; NZ
        ret
tp_ninguna:
        xor a                   ; Z
        ret

; A=1 si CAPS SHIFT está pulsada, A=0 si no
tecla_caps:
        ld bc,0xfefe
        in a,(c)
        bit 0,a
        jr nz,tp_ninguna
        jr tp_si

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
        call pitido
        jr pitido_compensa_frame
pitido_bombilla:
        ld hl,388
        ld de,20
        call pitido
pitido_compensa_frame:
        ; ~15-19 ms con DI: suele perderse 1 pulso de IRQ;
        ; compensar el ancla para no retrasar el tempo
        ld hl,musica_frames_prev
        dec (hl)
        ret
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
        call pitido
        ; ~43 ms con DI: se pierden ~2 pulsos de interrupción y
        ; FRAMES no avanza; compensar para que el tempo anclado
        ; a frames no se retrase con cada aviso
        ld hl,musica_frames_prev
        dec (hl)
        dec (hl)
        ret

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
        jr musica_poner_tabla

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
        xor a
        ld (musica_avance),a
        ld a,(musica_on)
        or a
        jr nz,.met_musica
        ld b,1                  ; 1 frame: scroll píxel a píxel
        jp espera_frames
.met_musica:
        ld a,2                  ; rodaja de 20 ms: scroll píxel a píxel
        jp musica_paso

; Espera de partida: rodaja de melodía o espera de 1 frame.
; El tick dura 1, 2 o 3 frames según la carga de cada pantalla
; (rodaja+lógica+redibujo frente al HALT de sincronismo de
; paso_juego): pantalla 1/3 tick de 2 frames, pantalla 2/5 de
; 1 frame, otras mixto. Con avance fijo de 40 ms/tick la
; melodía iba al doble en las pantallas ligeras (nota de
; 240 ms medida frente a 480 ms en la 1). Por eso la rodaja
; no avanza la nota: el avance se difiere a
; musica_avanzar_frames, tras el HALT, proporcional a los
; frames reales de la interrupción de vídeo transcurridos.
musica_espera_juego:
        xor a
        ld (musica_avance),a
        ld a,(musica_on)
        or a
        jr nz,.mej_musica
        call musica_ancla_frames ; OFF: ancla al día para el ON
        ld b,1
        jp espera_frames
.mej_musica:
        halt                    ; alinea con la IRQ de vídeo: la
                                ; rodaja empieza justo tras el
                                ; pulso y no lo contiene, así el
                                ; BEEPER (DI) no se lo come y
                                ; FRAMES cuenta todos los frames;
                                ; tick nominal de 2 frames, como OFF
        ld a,255                ; avance diferido a frames reales
        ld (musica_avance),a
        ld a,MUS_SLICE_JUEGO    ; suenan 10 ms de rodaja por tick
                                ; (con 20 ms, rodaja+lógica+redibujo
                                ; pasaban de 2 frames y con música ON
                                ; el juego iba a ~56 px/s frente a
                                ; ~74 px/s en OFF; medido en emulador)
        jp musica_paso

; Avance de la melodía de partida anclado a la interrupción de
; vídeo: se llama tras el HALT de paso_juego, cuando FRAMES ya
; contó el frame actual. Avanza 2 unidades de 10 ms por frame
; real (20 ms) transcurrido desde el tick anterior, así la
; negra dura 480 ms en todas las pantallas dure el tick 1, 2 o
; 3 frames. La rodaja BEEPER de 10 ms empieza tras el redibujo
; (justo tras la IRQ) y no suele contener el siguiente pulso,
; así que FRAMES no pierde frames por el DI de la rodaja.
musica_avanzar_frames:
        ld a,(FRAMES_ROM)
        ld b,a
        ld hl,musica_frames_prev
        sub (hl)                ; frames desde el tick anterior
        ld (hl),b
        ret z
        cp 9
        jr c,.maf_ok
        ld a,8                  ; tope: pausas/muertes no saltan notas
.maf_ok:
        add a,a                 ; 2 unidades de 10 ms por frame
        ld b,a                  ; B = avance pendiente
        ld a,(musica_on)
        or a
        ret z
        ld a,(musica_contexto)
        dec a
        ret nz                  ; solo melodía de partida
.maf_resta:
        ld a,(musica_restan)
        cp b
        jr z,musica_cargar_nota ; nota agotada justo
        jr nc,.maf_guarda       ; restan > avance
        ld c,a                  ; avance -= restan y nota siguiente
        ld a,b
        sub c
        ld b,a
        call musica_cargar_nota ; conserva B
        jr .maf_resta
.maf_guarda:
        sub b
        ld (musica_restan),a
        ret

; Reinicia el ancla de frames (entrada en partida, cambio de
; pantalla, respawn): el primer tick no hereda frames viejos.
musica_ancla_frames:
        ld a,(FRAMES_ROM)
        ld (musica_frames_prev),a
        ret

; Espera del modo atracción: rodaja de 40 ms o 1 frame.
; La vuelta completa dura ~40 ms (2 frames) suene o no: con
; música, la rodaja de 40 ms ocupa toda la vuelta y el bucle
; no hace el HALT extra; sin música, HALT aquí + HALT en el
; bucle. Antes la rodaja era de 20 ms con avance de 20 ms
; pero la vuelta duraba 40 ms por el HALT del bucle, así que
; la melodía sonaba a mitad de tempo que en el título.
musica_espera_atract:
        xor a
        ld (musica_avance),a
        ld a,(musica_on)
        or a
        jr nz,.mea_musica
        halt                    ; sin música: 1 frame aquí y otro en el bucle
        ret                     ; OFF: no caer en la rodaja de melodía
.mea_musica:
        ; avance medio 3,2/vuelta (3,3,3,3,4): la vuelta del
        ; título dura ~25 ms con avance 2 (corchea ~250 ms
        ; medidos) y la de atracción 40 ms; con avance 4 la
        ; corchea salía de 200 ms, más rápida que en el título
        ld a,(musica_atract_fase)
        inc a
        cp 5
        jr c,.mea_fase_ok
        xor a
.mea_fase_ok:
        ld (musica_atract_fase),a
        or a
        ld a,3
        jr nz,.mea_avance_ok
        inc a                   ; cada quinta vuelta avanza 4
.mea_avance_ok:
        ld (musica_avance),a
        ld a,4                  ; rodaja de 40 ms sonando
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
        ld a,(musica_avance)
        cp 255
        ret z                   ; partida: respiro sin HALT extra
        ld a,(musica_slice)
        srl a                   ; frames de 20 ms
        or a
        jr nz,.mp_espera
        inc a
.mp_espera:
        ld b,a
        call espera_frames
.mp_avanza:
        ld a,(musica_avance)
        cp 255
        ret z                   ; partida: avanza por frames reales
        or a
        jr nz,.mp_avanza_ok
        ld a,(musica_slice)
.mp_avanza_ok:
        ld b,a                  ; B = avance
        ld a,(musica_restan)
        sub b                   ; A = restan - avance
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
        call musica_ancla_frames ; el ON no hereda frames del OFF
        ld a,1
        ret
.tet_suelta:
        xor a
        ld (musica_enter_prev),a
.tet_no:
        xor a
        ret

txt_pulse_tecla: db "PULSE UNA TECLA PARA COMENZAR",0
txt_musica_on:  db "MUSICA ON ",0
txt_musica_off: db "MUSICA OFF",0
txt_musica_blank: db "          ",0

; Mensaje breve de música (fila 20): solo se ve unos segundos
; tras pulsar ENTER (musica_msg_cont>0); sin indicador fijo en
; el título ni en el modo atracción.
dibujar_estado_musica:
        ld a,(musica_msg_cont)
        or a
        ld hl,txt_musica_blank
        jr z,.dem_dibuja
        ld a,(musica_on)
        or a
        ld hl,txt_musica_off
        jr z,.dem_dibuja
        ld hl,txt_musica_on
.dem_dibuja:
        ld b,20
        ld c,11
        ld a,5                  ; INK 5
        jp imprimir_texto

; Indicador breve de música en partida (fila 21, derecha)
dibujar_estado_musica_juego:
        ld a,(musica_on)
        or a
        ld hl,txt_musica_off
        jr z,.demj_dibuja
        ld hl,txt_musica_on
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
        ld (scroll_fase),a
        ld (titulo_frame),a
        ld (test_msg_cont),a
        ld (musica_msg_cont),a
        call scroll_dibujar_inicial
        call dibujar_estado_test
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
        ; mensaje MUSICA ON/OFF breve: se borra al agotarse
        ld a,(musica_msg_cont)
        or a
        jr z,.ti_sin_mmsg
        dec a
        ld (musica_msg_cont),a
        jr nz,.ti_sin_mmsg
        call dibujar_estado_musica
.ti_sin_mmsg:
        call musica_espera_titulo
        ; ¿ENTER? activa/desactiva la música sin empezar la partida
        call tecla_enter_toggle
        or a
        jr z,.ti_sin_enter
        ld a,100                ; MUSICA ON/OFF visible ~2 s
        ld (musica_msg_cont),a
        call dibujar_estado_musica
        call espera_soltar
        jp .ti_bucle
.ti_sin_enter:
        ; CAPS SHIFT+T: test; CAPS SHIFT+1-9: pantalla. Sin CAPS
        ; SHIFT, T y los dígitos son teclas normales (empiezan).
        call tecla_caps
        or a
        jr z,.ti_sin_caps
        ; ¿CAPS SHIFT+T? alterna modo test invencible
        ld bc,0xfbfe            ; fila QWERT, bit4=T
        in a,(c)
        bit 4,a
        jr nz,.ti_sin_t
        ld a,(test_mode)
        xor 1
        ld (test_mode),a
        or a
        jr nz,.ti_test_on
        ld a,80                 ; TEST OFF visible ~2 s y desaparece
        ld (test_msg_cont),a
        jr .ti_test_dibuja
.ti_test_on:
        xor a
        ld (test_msg_cont),a
.ti_test_dibuja:
        call dibujar_estado_test
        ; sin pitido: fuera de partida solo suena la melodía
        call espera_soltar
        jp .ti_bucle
.ti_sin_t:
        ; ¿CAPS SHIFT+1-9?
        call tecla_digito
        cp 255
        jr z,.ti_scroll         ; solo CAPS SHIFT: esperar, no empezar
        ld (pant),a
        ld a,5                  ; 5 vidas
        ld (vidas),a
        jp partida
.ti_sin_caps:
        call tecla_pulsada_sin_caps
        or a
        jr z,.ti_scroll
.ti_empieza:                    ; también desde atracción: una
        xor a                   ; tecla empieza la partida, como
        ld (pant),a             ; dice PULSE UNA TECLA PARA COMENZAR
        ld a,5                  ; 5 vidas
        ld (vidas),a
        jp partida
.ti_scroll:
        call scroll_paso_pixel  ; rótulo 1 píxel a la izquierda
        ; animación de Johnny en el título (frame 1 y 4 del BASIC)
        ld a,(titulo_frame)
        inc a
        cp 28
        jr c,.ti_frame_ok
        xor a
.ti_frame_ok:
        ld (titulo_frame),a
        cp 4
        jp z,.ti_anim1
        cp 16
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
        ld hl,(scroll_pos)
        ld de,341               ; fin del texto (363-22)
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
        ld hl,txt_pulse_tecla   ; abajo, fila 21
        ld b,21
        ld c,2
        ld a,6                  ; INK 6
        call imprimir_texto
        ; sin pitido al cambiar de pantalla: solo la melodía
        ; Espera contando frames reales (interrupción 50 Hz), no
        ; rodajas de melodía: antes 150 rodajas nominales de 20 ms
        ; se quedaban en ~2,5 s medidos y en el móvil pasaban aún
        ; más rápido (la rodaja BEEPER dura menos de lo nominal y
        ; con DI se pierden interrupciones, así que ni FRAMES
        ; avanza a 50 Hz durante la melodía). Cada vuelta hace
        ; HALT hasta la siguiente interrupción y, como la rodaja
        ; BEEPER se come el pulso de interrupción, cada vuelta
        ; dura ~2 frames (medido: 200 vueltas = 8 s). Con 62
        ; vueltas son ~2,5 s reales por pantalla (antes 100,
        ; ~4 s; Esteban pidió un poco más pequeño), suene o no
        ; la música.
        xor a
        ld (musica_msg_cont),a  ; sin indicador de música en atracción
        ld b,62
.ti_atract_espera:
        push bc
        call musica_espera_atract
        ld a,(musica_on)
        or a
        jr nz,.tia_sin_halt     ; con música la rodaja ya dura 2 frames
        halt                    ; sin música: sincroniza con el frame
.tia_sin_halt:
        ; mensaje MUSICA ON/OFF breve también en atracción
        ld a,(musica_msg_cont)
        or a
        jr z,.tia_sin_mmsg
        dec a
        ld (musica_msg_cont),a
        jr nz,.tia_sin_mmsg
        call dibujar_estado_musica
.tia_sin_mmsg:
        ; ENTER en atracción: alterna música sin salir a título
        call tecla_enter_toggle
        or a
        jr z,.tia_sin_enter
        ld a,50                 ; ~2 s en vueltas de atracción
        ld (musica_msg_cont),a
        call dibujar_estado_musica
        call espera_soltar
.tia_sin_enter:
        call tecla_pulsada_sin_caps
        pop bc
        or a
        jp nz,.ti_empieza       ; una tecla: a jugar, no al título
        djnz .ti_atract_espera
        ld a,(pant)
        inc a
        ld (pant),a
        cp 9
        jr c,.ti_atract
        jp titulo


; ---------------------------------------------------------------------
; Rótulo píxel a píxel: ventana fila 19, columnas 5-26 (22 celdas).
; Se dibuja alineado al entrar al título y luego cada vuelta del
; bucle desplaza el bitmap 1 píxel a la izquierda insertando por
; la derecha el bit que entra del siguiente carácter. Bucle de
; ~20 ms (rodaja de melodía corta) => ~45 px/s, velocidad legible
; similar a la de carácter a carácter (~5,5 caracteres/s).
; ---------------------------------------------------------------------
scroll_dibujar_inicial:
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
.sdi_col:
        push bc
        ld hl,(txt_ptr)
        ld a,(hl)
        or a
        jr nz,.sdi_char
        ld a,32
.sdi_char:
        inc hl
        ld (txt_ptr),hl
        call imprimir_codigo
        ld hl,txt_col
        inc (hl)
        pop bc
        djnz .sdi_col
        ret

scroll_paso_pixel:
        ; glifo del carácter que entra por la derecha (pos+22)
        ld hl,(scroll_pos)
        ld de,texto_scroll+22
        add hl,de
        ld a,(hl)
        or a
        jr nz,.spp_codigo
        ld a,32
.spp_codigo:
        sub 32
        ld e,a
        ld d,0
        ld hl,tabla_fuente
        add hl,de
        ld a,(hl)               ; glifo
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,glifos
        add hl,de
        ld (scroll_entra_ptr),hl
        xor a
        ld (scroll_linea),a
.spp_linea:
        ; bit que entra: bit (7-fase) de la línea del glifo
        ld hl,(scroll_entra_ptr)
        ld a,(scroll_linea)
        ld e,a
        ld d,0
        add hl,de
        ld a,(hl)
        ld b,a
        ld a,(scroll_fase)
        inc a
        ld c,a
.spp_bit:
        sla b
        dec c
        jr nz,.spp_bit
        ld a,0
        jr nc,.spp_bit_ok
        inc a
.spp_bit_ok:
        ld (scroll_bit),a
        ; dirección bitmap fila 19, columna 5, línea scroll_linea
        ld b,19
        ld c,5
        call dir_pantalla       ; HL=bitmap
        ld a,(scroll_linea)
        add a,h
        ld h,a
        ; desplaza 22 bytes 1 píxel a la izquierda
        ld b,21
        ld a,(hl)
.spp_byte:
        inc hl
        ld c,(hl)
        ld d,a
        sla d
        bit 7,c
        jr z,.spp_sin_carry
        set 0,d
.spp_sin_carry:
        dec hl
        ld (hl),d
        inc hl
        ld a,c
        djnz .spp_byte
        sla a
        ld c,a
        ld a,(scroll_bit)
        or a
        ld a,c
        jr z,.spp_ultimo
        set 0,a
.spp_ultimo:
        ld (hl),a
        ld hl,scroll_linea
        inc (hl)
        ld a,(scroll_linea)
        cp 8
        jr nz,.spp_linea
        ; avanza fase; cada 8 píxeles, un carácter
        ld a,(scroll_fase)
        inc a
        cp 8
        jr nz,.spp_fase
        xor a
        ld (scroll_fase),a
        ld hl,(scroll_pos)
        inc hl
        ld (scroll_pos),hl
        ret
.spp_fase:
        ld (scroll_fase),a
        ret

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

spr_bombilla: db GLIFO_BOMBILLA
spr_rayos_izq: db GLIFO_RAYO_IZQ,GLIFO_RAYO_IZQ,GLIFO_RAYO_IZQ
spr_rayos_der: db GLIFO_RAYO_DER,GLIFO_RAYO_DER,GLIFO_RAYO_DER
txt_espacios: db "   ",0
txt_test_on:  db "T:TEST ON ",0
txt_test_off: db "T:TEST OFF",0

; Indicador del modo test en el título (fila 21): TEST ON visible
; mientras está activo; TEST OFF solo breve tras pulsar T para
; apagarlo (test_msg_cont>0); por defecto no sale nada.
dibujar_estado_test:
        ld a,(test_mode)
        or a
        jr nz,.det_on
        ld a,(test_msg_cont)
        or a
        ld hl,txt_musica_blank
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
        call musica_ancla_frames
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
        ; variables de pantalla = alias de params_ram (ver equ
        ; al final): no hace falta desempaquetarlas a otras celdas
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
        ld hl,bomb_parp_slots   ; sin parpadeos al cargar pantalla
        ld b,24
.cp_bomb_parp:
        ld (hl),a
        inc hl
        djnz .cp_bomb_parp
        ld a,2
        ld (temp_color),a
        ld a,6
        ld (temp_parp_cont),a
        ld hl,2*256             ; temperatura J=2 (punto fijo 8.8)
        ld (temp),hl
        ; posiciones píxel a píxel desde las celdas iniciales
        ld a,(jx) : add a,a : add a,a : add a,a : ld (jpx),a
        ld a,(jy) : add a,a : add a,a : add a,a : ld (jpy),a
        ld a,255 : ld (prev_jframe),a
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

; Cerca del máximo (J>=17) todo el termómetro parpadea cambiando
; de color (rojo <-> amarillo brillante) en sus 4 celdas del HUD,
; sin FLASH de atributo. El aviso sonoro sigue igual.
parpadeo_termometro:
        ld hl,(temp)
        ld a,h
        cp 17
        jr c,.pt_frio
        ld hl,temp_parp_cont
        dec (hl)
        ret nz
        ld (hl),6
        ld a,(temp_color)
        cp 2
        ld a,0x46
        jr z,.pt_aplica
        ld a,2
.pt_aplica:
        ld (temp_color),a
        jr aplicar_color_termometro
.pt_frio:
        ld a,(temp_color)
        cp 2
        ret z
        ld a,2
        ld (temp_color),a
aplicar_color_termometro:
        ld a,(temp_color)
        ld (0x5800+19*32+1),a
        ld (0x5800+20*32+1),a
        ld (0x5800+20*32+2),a
        ld (0x5800+21*32+1),a
        ret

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
        ld a,(temp_color)       ; rojo, o alternando cerca del máximo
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
; Rectángulo de colisión: x+3..x+12, y+1..y+15 sobre tiles INK 2.
; El ancho es la silueta visible de Johnny (frames x+3..x+12);
; con x+1..x+14 quedaba separado de las paredes por píxeles
; transparentes del sprite y no llegaba a tocarlas.
; ---------------------------------------------------------------------
; Carry=1 si el rectángulo candidato (cand_x,cand_y) toca pared
rect_colisiona:
        ld a,(cand_x) : add a,3 : srl a : srl a : srl a : ld (col_ini),a
        ld a,(cand_x) : add a,12 : srl a : srl a : srl a : ld (col_fin),a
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

; Carry=1 si hay suelo sólido justo bajo los pies (y+16), en el
; mismo ancho visible x+3..x+12: con la caja ancha detectaba
; suelo invisible lateral y Johnny quedaba flotando.
hay_suelo:
        ld a,(jpy) : add a,16 : srl a : srl a : srl a : ld b,a
        ld a,(jpx) : add a,3 : srl a : srl a : srl a : ld (col_ini),a
        ld a,(jpx) : add a,12 : srl a : srl a : srl a : ld (col_fin),a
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

; Colisión PIXEL PERFECT contra un enemigo/peligro: solape de
; píxeles reales del bitmap de Johnny (frame actual) con los del
; sprite enemigo, no de sus cajas ni de las celdas. Un roce de
; cajas sin píxeles comunes no mata; un solo píxel común sí.
; HL=lista de glifos enemigo, B=x enemigo, C=y enemigo,
; D=ancho enemigo en celdas (1 o 2; alto siempre 8).
; -> carry=1 si hay solape de píxeles.
toca_pixel:
        ld (pspr_ptr),hl
        ld a,d : ld (col_fin),a
        ld a,b : ld hl,jpx : sub (hl) : ld (col_ini),a  ; dx
        add a,15 : cp 31 : ret nc       ; dx fuera de -15..15
        ld a,c : ld hl,jpy : sub (hl) : ld (fil_ini),a  ; dy
        add a,7 : cp 23 : ret nc        ; dy fuera de -7..15
        ; frame actual de Johnny (listas contiguas de 4 glifos)
        ld a,(dir_h) : add a,a
        ld hl,cframe : add a,(hl)
        add a,a : add a,a
        ld e,a : ld d,0
        ld hl,spr_johnny_der0 : add hl,de
        ld (pspr_glifo),hl
        ; filas de Johnny a comparar: max(0,dy)..min(16,dy+8)
        ld a,(fil_ini) : or a : jp p,.tp_r0
        xor a
.tp_r0:
        ld (fil_act),a
        ld a,(fil_ini) : add a,8 : cp 16 : jr c,.tp_fin
        ld a,16
.tp_fin:
        ld (fil_fin),a
.tp_fila:
        ld a,(fil_act) : ld b,a
        ld a,(fil_fin) : cp b : jp z,.tp_no : jp c,.tp_no
        ; bits de Johnny en esta fila -> DE
        ld a,(fil_act) : ld hl,fil_ini : sub (hl) : ld (cand_y),a
        ld a,(fil_act) : and 7 : ld c,a
        ld a,(fil_act) : cp 8 : ld a,0 : jr c,.tp_jizq
        ld a,2
.tp_jizq:
        ld (cand_x),a
        ld hl,(pspr_glifo) : call .tp_glifo
        ld (pspr_byte),a
        ld a,(fil_act) : and 7 : ld c,a
        ld a,(cand_x) : inc a
        ld hl,(pspr_glifo) : call .tp_glifo
        ld e,a : ld a,(pspr_byte) : ld d,a
        push de
        ; bits del enemigo en su fila -> HL (alineados a su x)
        ld a,(cand_y) : ld c,a
        ld hl,(pspr_ptr) : xor a : call .tp_glifo
        ld h,a : ld l,0
        ld a,(col_fin) : dec a : jr z,.tp_desplaza
        push hl
        ld a,(cand_y) : ld c,a
        ld hl,(pspr_ptr) : ld a,1 : call .tp_glifo
        pop hl : ld l,a
.tp_desplaza:
        ld a,(col_ini) : or a : jr z,.tp_and
        jp p,.tp_derecha
        neg : ld b,a
.tp_izquierda:
        add hl,hl : djnz .tp_izquierda
        jr .tp_and
.tp_derecha:
        ld b,a
.tp_der_bucle:
        srl h : rr l : djnz .tp_der_bucle
.tp_and:
        pop de
        ld a,h : and d : jr nz,.tp_si
        ld a,l : and e : jr nz,.tp_si
        ld hl,fil_act : inc (hl)
        jp .tp_fila
.tp_si:
        scf
        ret
.tp_no:
        or a
        ret
; Byte de un glifo: HL=lista, A=índice en la lista, C=fila 0-7
.tp_glifo:
        ld e,a : ld d,0 : add hl,de
        ld a,(hl) : ld l,a : ld h,0
        add hl,hl : add hl,hl : add hl,hl
        ld de,glifos : add hl,de
        ld e,c : ld d,0 : add hl,de
        ld a,(hl)
        ret

; Como toca_pixel, pero si hay solape marca muerto y vuelve
; directamente al llamante de colisiones (salta su retorno).
toca_pixel_mortal:
        call toca_pixel
        ret nc
        pop hl
        ld a,1 : ld (muerto),a
        ret

colisiones_enemigos_pixel:
        ld a,(e1_act) : or a : jr z,.ce_e2
        ld a,(e1_z) : or a
        ld hl,spr_cuca_der0
        jr z,.ce_e1
        ld hl,spr_cuca_izq0
.ce_e1:
        ld a,(e1_px) : ld b,a
        ld a,(e1_q) : add a,a : add a,a : add a,a : ld c,a
        ld d,2
        call toca_pixel_mortal
.ce_e2:
        ld a,(e2_act) : or a : jr z,.ce_e4
        ld a,(e2_splash) : or a : jr nz,.ce_e4  ; salpicando ya no mata
        ld a,(e2_l) : add a,a : add a,a : add a,a
        ld hl,params_ram+29 : add a,(hl) : ld b,a  ; +e2_dx (pantalla 1: -2)
        ld a,(e2_py) : ld c,a
        push bc                 ; glifo_gota pisa B; y ojo: sumar
        call glifo_gota         ; e2_dx tras ex de,hl pisaba HL y
        pop bc                  ; toca_pixel leía params, no la gota
        ex de,hl                ; DE=lista de glifos de la gota
        ld d,1
        call toca_pixel_mortal
.ce_e4:
        ld a,(e4_act) : or a : jr z,.ce_e3
        ld a,(jpy) : cp 128 : jr nc,.ce_muerto  ; cayó al agua
        ld a,(e4_r) : or a
        ld hl,spr_enemigo4a
        jr z,.ce_e4b
        ld hl,spr_enemigo4b
.ce_e4b:
        ld a,(e4_p) : add a,a : add a,a : add a,a : ld b,a
        ld a,(e4_py) : ld c,a
        ld d,1
        call toca_pixel_mortal
.ce_e3:
        ld a,(e3_act) : or a : ret z
        ld a,(tipo_v) : or a : jr z,.ce_explosion
        cp 1 : jr z,.ce_e5
        jr .ce_e6
.ce_muerto:
        ld a,1 : ld (muerto),a
        ret
.ce_e5:
        ld a,(e3_b) : or a
        ld hl,spr_enemigo5a
        jr z,.ce_e5b
        ld hl,spr_enemigo5b
.ce_e5b:
        ld a,(e5_px) : ld b,a
        ld a,(e3_f) : add a,a : add a,a : add a,a : ld c,a
        ld d,2
        call toca_pixel_mortal
        ret
.ce_explosion:
        ; rayos de los armarios: peligro solo con ce3<4 y en la
        ; fase visible del parpadeo (como se dibujan)
        ld a,(e3_ce3) : cp 4 : ret nc
        ld a,(parpadeo) : bit 2,a : ret nz
        ld hl,spr_explosion_izq
        ld a,(e3_g) : sub 2 : add a,a : add a,a : add a,a : ld b,a
        ld a,(e3_f) : add a,a : add a,a : add a,a : ld c,a
        ld d,2
        call toca_pixel_mortal
        ld hl,spr_explosion_der
        ld a,(e3_g) : add a,2 : add a,a : add a,a : add a,a : ld b,a
        ld a,(e3_f) : add a,a : add a,a : add a,a : ld c,a
        ld d,2
        call toca_pixel_mortal
        ret
.ce_e6:
        ; láser enemigo 6 si g<10: fila 15, columnas 6-14,
        ; patrón de 2 glifos repetido + última celda
        ld a,(e3_g) : cp 10 : jr nc,.ce_interruptor
        ld a,(e3_f) : or a
        ld hl,spr_peligro_b
        jr z,.ce_laser
        ld hl,spr_peligro_a
.ce_laser:
        ld (laser_sprite),hl
        ld b,48
.ce_laser_bucle:
        ld a,b : ld (laser_sprite1),a ; toca_pixel destruye B
        ld hl,(laser_sprite)
        ld c,120 : ld d,2
        call toca_pixel_mortal
        ld a,(laser_sprite1) : add a,16 : ld b,a : cp 112 : jr c,.ce_laser_bucle
        ld hl,(laser_sprite)
        ld b,112 : ld c,120 : ld d,1
        call toca_pixel_mortal
.ce_interruptor:
        ; Interruptor en celda (3,7), como la rutina 8100 del
        ; BASIC (8170): sin activarlo no se gana. La antigua
        ; salida por celdas (23,15) era el tope invisible junto
        ; a la máquina; en píxel Esteban precisa que se gana al
        ; tocar la máquina estando en el suelo, no antes ni
        ; montado encima. Máquina x=208: Johnny pegado jpx=195
        ; (visible hasta 207), suelo jpy=120 (pies en 136).
        ld b,24 : ld c,56 : ld d,8 : ld e,8
        call toca_johnny
        jr nc,.ce_maquina
        ld a,(e3_b) : or a : jr nz,.ce_maquina
        ld a,1 : ld (e3_b),a
        call pitido_bombilla
        ld hl,spr_interruptor
        ld b,21 : ld c,14 : ld d,2 : ld e,1 : ld a,0x44
        call dibujar_sprite
.ce_maquina:
        ld a,(e3_b) : or a : ret z
        ld a,(en_suelo) : or a : ret z
        ld a,(jpy) : cp 120 : ret nz
        ld a,(jpx) : cp 195 : ret c
        ld a,1 : ld (ganado),a
        ret

; ---------------------------------------------------------------------
; Paso de juego: tick cada 2 frames. Johnny píxel a píxel cada tick;
; enemigos (lógica de celda) y temperatura cada 3 ticks = 6 frames,
; como en la versión CM fiel.
; ---------------------------------------------------------------------
paso_juego:
        ld hl,parpadeo : inc (hl)   ; parpadeo rayos armarios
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
        ld a,1 : ld (temp_sucia),a  ; se dibuja tras el HALT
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
        halt                    ; sincronismo: redibujo tras la IRQ
        call musica_avanzar_frames
        jp redibujar_sprites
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
        ; --- sincronismo con el barrido (como los juegos de la
        ; época): la lógica ya calculó las posiciones nuevas sin
        ; tocar pantalla; HALT espera la interrupción de frame y
        ; todo el borrado/redibujo se concentra justo después, con
        ; el haz aún en el borde superior, antes de que llegue a
        ; la zona de juego. Antes el tick lo marcaba la rodaja
        ; BEEPER de 30 ms (con DI, perdiendo pulsos de IRQ), así
        ; que el redibujo caía a mitad de barrido y se veían los
        ; sprites borrados/parciales: parpadeo al moverse.
        halt
        call musica_avanzar_frames ; tempo por frames reales de vídeo
        call parpadeo_bombillas ; parpadeo al encenderse, sincronizado
        call parpadeo_termometro
        ld a,(temp_sucia)
        or a
        jr z,.pj_redibuja
        xor a : ld (temp_sucia),a
        call dibujar_temperatura
.pj_redibuja:
        jp redibujar_sprites


alternar_frame:
        ld a,(cframe)
        xor 1
        ld (cframe),a
        ret


; Parpadeo al encenderse: al recogerla parpadea tres veces
; (encendida/apagada) y luego queda fija en INK 6 BRIGHT.
; Hasta 4 bombillas a la vez (huecos de 6 bytes: fase, cuenta,
; fila, columna, puntero al atributo); recoger otra mientras una
; parpadea no la interrumpe ni bloquea el juego.
; Entrada iniciar: HL=puntero al atributo, B=fila, C=columna.
iniciar_parpadeo_bombilla:
        push bc
        push hl
        ld (hl),0x46            ; se enciende ya
        ld de,bomb_parp_slots
        ld a,4
.ipb_busca:
        push af
        ld a,(de)
        or a
        jr z,.ipb_libre
        ld hl,6
        add hl,de
        ex de,hl
        pop af
        dec a
        jr nz,.ipb_busca
        pop hl                  ; sin hueco: queda encendida fija
        pop bc
        ret
.ipb_libre:
        pop af
        pop hl                  ; HL=atributo
        pop bc                  ; B=fila C=columna
        push bc
        push hl
        ex de,hl                ; HL=hueco, DE=atributo
        ld (hl),6               ; 6 cambios: apaga/enciende x3
        inc hl
        ld (hl),3               ; ticks por fase
        inc hl
        ld (hl),b
        inc hl
        ld (hl),c
        inc hl
        ld (hl),e
        inc hl
        ld (hl),d
        pop hl
        pop bc
        ret

parpadeo_bombillas:
        ld hl,bomb_parp_slots
        ld a,4
.pb_hueco:
        push af
        push hl
        ld a,(hl)
        or a
        jr z,.pb_siguiente
        inc hl
        dec (hl)                ; cuenta de la fase
        jr nz,.pb_siguiente
        ld (hl),3
        dec hl
        dec (hl)                ; fase--
        ld a,(hl)
        inc hl : inc hl         ; fila
        ld b,(hl)
        inc hl                  ; columna
        ld c,(hl)
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)               ; DE=atributo
        push bc
        push de
        bit 0,a                 ; fase impar: apagar; par: encender
        ld a,0x46
        jr z,.pb_aplica
        xor a
.pb_aplica:
        ex de,hl
        ld (hl),a
        pop de
        pop bc
        call redibujar_celda
.pb_siguiente:
        pop hl
        ld de,6
        add hl,de
        pop af
        dec a
        jr nz,.pb_hueco
        ret

; Bombilla sobre la cabeza (líneas 1130 y 3500 del BASIC).
; Se enciende al píxel: solo si Johnny toca los píxeles de la
; bombilla (toca_pixel), no al rozar su celda. Al encenderse
; parpadea 3 veces, queda en INK 6 BRIGHT y suma una sola vez:
; la detección exige INK 1, así que pasar de nuevo no vuelve a sumar.
recoger_bombilla:
        ld a,(jpy)
        dec a
        srl a
        srl a
        srl a
        ld b,a                  ; fila (jpy-1)/8: la de la cabeza
        ld e,3                  ; 3 filas: todo el alto de Johnny
.rb_fila:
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
        ; al píxel: solo se enciende si Johnny toca de verdad
        ; los píxeles de la bombilla, no al rozar su celda
        ld a,c
        add a,a
        add a,a
        add a,a
        push af                 ; x = columna*8
        ld a,b
        add a,a
        add a,a
        add a,a
        ld c,a                  ; y = fila*8
        pop af
        ld b,a
        ld hl,spr_bombilla
        ld d,1
        call toca_pixel
        jp nc,.rb_siguiente     ; roce sin píxeles: no se enciende
        ; encontrada: queda encendida (mismo glifo, INK 6 BRIGHT)
        pop de
        pop bc
        push bc
        call celda_mapa
        inc hl                  ; HL=atributo, B=fila, C=columna
        pop bc
        push bc
        call iniciar_parpadeo_bombilla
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
        ; abrir puerta: celdas (puy..puy+2, pux) fondo vacío INK 6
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
        ld (hl),6               ; Johnny amarillo al cruzar, sin pintar attr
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
        jp nz,.rb_bucle
        inc b
        dec e
        jp nz,.rb_fila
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
        ld a,1                  ; w=dw+1: como el BASIC 2500, la
        ld (e1_z),a             ; cucaracha se dibuja ahí un paso
        ret                     ; antes de girar (antes retrocedía
.e1_izquierda:                  ; el mismo tick y no llegaba)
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
        ret

; --- Enemigo 6: láser y interruptor del cuarto de clima (rutina 8100) ---
enemigo6:
        ld a,(e3_g)
        cp 10
        jr nc,.e6_avanza
        ld a,(e3_f)
        xor 1
        ld (e3_f),a
.e6_avanza:
        ld hl,e3_g
        inc (hl)
        ld a,(e3_g)
        cp 25                   ; apagado g=10..24: 15 pasos de
                                ; enemigo (6 frames) = 1,80 s,
                                ; +0,48 s sobre los 1,32 s de
                                ; antes (reinicio en 21), para
                                ; poder pasar cogiendo la
                                ; bombilla (Esteban 18-12-2026)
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
        ret c
        ld a,1                  ; cayó al agua (y>15)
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
        ld hl,spr_johnny_der0_ps
        jr z,.djp_dibuja
        ld hl,spr_johnny_der1_ps
        jr .djp_dibuja
.djp_izq:
        ld a,(cframe)
        or a
        ld hl,spr_johnny_izq0_ps
        jr z,.djp_dibuja
        ld hl,spr_johnny_izq1_ps
.djp_dibuja:
        ld a,(jpy)
        ld b,a
        ld a,(jpx)
        ld c,a
        ld d,2
        ld e,2
        ld a,6
        jp dibujar_sprite_ps_sin_attr

; Redibujo sincronizado (llamar justo tras HALT): cada sprite se
; borra y se dibuja seguido, Johnny primero, para que ninguno
; quede ausente mientras el haz baja por la pantalla; al final
; Johnny se repasa idéntico encima de los enemigos (ese repaso
; no puede parpadear: dibuja lo mismo que ya hay).
redibujar_sprites:
        call borrar_flecha      ; flecha de salida (si puerta abierta)
        ld a,(dir_h) : add a,a
        ld hl,cframe : add a,(hl)
        ld (jframe_act),a
        ld hl,prev_jframe : cp (hl) : jr nz,.bs_johnny
        ld a,(jpx) : ld hl,prev_jpx : cp (hl) : jr nz,.bs_johnny
        ld a,(jpy) : ld hl,prev_jpy : cp (hl) : jr z,.bs_enemigos
.bs_johnny:
        ; tras el HALT de sincronismo se puede borrar primero:
        ; el haz aún no ha llegado a la zona de juego
        ld a,(prev_jpy)
        ld b,a
        ld a,(prev_jpx)
        ld c,a
        ld d,2
        ld e,2
        call borrar_zona_pixel      ; restaura el fondo del viejo
        ld a,(jframe_act) : ld (prev_jframe),a
        call dibujar_johnny_pixel   ; nuevo enseguida, sin ausencia
.bs_enemigos:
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
        call dibujar_e1
.bs_e2:
        ld a,(e2_act)
        or a
        jr z,.bs_e4
        ld a,(prev_e2_py)
        ld b,a
        ld a,(e2_l)
        add a,a : add a,a : add a,a
        ld hl,params_ram+29 : add a,(hl)  ; +e2_dx (pantalla 1: -2)
        sub 2                   ; zona salpicadura muy estrecha 12px centrada
        ld c,a
        ld d,2
        ld e,1
        call borrar_zona_pixel
        call dibujar_e2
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
        call dibujar_e4
.bs_e3:
        ld a,(e3_act)
        or a
        jr z,.bs_fin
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
        call borrar_zona
        jr .bs_fin
.bs_enemigo5:
        ld a,(e3_f)
        add a,a : add a,a : add a,a
        ld b,a
        ld a,(prev_e5_px)
        ld c,a
        ld d,2
        ld e,1
        call borrar_zona_pixel
        jr .bs_fin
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
        call borrar_zona
.bs_fin:
        call dibujar_e3
        call dibujar_johnny_pixel   ; repaso idéntico, encima
        jp dibujar_flecha

; Glifo de la gota (enemigo 2) según su fase: cayendo alterna gota
; con forma de gota normal/estirada, cerca del suelo se aplana, y
; al salpicar pasa por los 4 frames aprobados tipo Abu Simbel
; en versión muy estrecha (12x8 cian, 10 px visibles por
; fila, 2 celdas): impacto aplastado,
; coronita, gotitas separadas y charquito corto. Devuelve HL = sprite e IX = máscara al
; caer (IX=0 salpicando, la salpicadura va en XOR como hasta
; ahora y no mata).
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
        ld hl,spr_gota2_ps      ; pegada al suelo: se aplana
        ld de,spr_gota2
        ret
.gg_alterna:
        ld a,(e2_k)
        and 1
        ld hl,spr_gota0_ps      ; gota con forma de gota
        ld de,spr_gota0
        ret z
        ld hl,spr_gota1_ps      ; gota estirada al caer
        ld de,spr_gota1
        ret

dibujar_sprites:
        call dibujar_e1
        call dibujar_e2
        call dibujar_e4
        call dibujar_e3
        call dibujar_johnny_pixel   ; sólido, encima de los enemigos
        jp dibujar_flecha       ; flecha de salida si puerta abierta

dibujar_e1:
        ; enemigo 1
        ld a,(e1_act)
        or a
        ret z
        ; cucaracha original sin animar: UDG originales según
        ; sentido de patrulla (z=0 derecha, z=1 izquierda)
        ld a,(e1_z)
        or a
        ld hl,spr_cuca_der0_ps
        jr z,.ds_e1_dibuja
        ld hl,spr_cuca_izq0_ps
.ds_e1_dibuja:
        ld a,(e1_q)
        add a,a : add a,a : add a,a
        ld b,a
        ld a,(e1_px)
        ld c,a
        ld d,2
        ld e,1
        ld a,3
        jp dibujar_sprite_ps

dibujar_e2:
        ld a,(e2_act)
        or a
        ret z
        ld a,(e2_l)
        add a,a : add a,a : add a,a
        ld hl,params_ram+29 : add a,(hl)  ; +e2_dx (pantalla 1: -2)
        ld c,a
        ld a,(e2_py)
        ld b,a
        push bc
        call glifo_gota         ; HL = glifo PS o salpicadura
        pop bc
        ld a,(e2_splash)
        or a
        jr z,.ds_e2_gota
        ld a,c                  ; salpicadura muy estrecha: 12px centrada
        sub 2
        ld c,a
        ld d,2
        ld e,1
        ld a,5
        jp dibujar_sprite_pixel ; salpicadura en XOR
.ds_e2_gota:
        ld d,1
        ld e,1
        ld a,5
        jp dibujar_sprite_ps

dibujar_e4:
        ld a,(e4_act)
        or a
        ret z
        ld a,(e4_r)
        or a
        ld hl,spr_enemigo4a_ps
        jr z,.ds_e4_dibuja
        ld hl,spr_enemigo4b_ps
.ds_e4_dibuja:
        ld a,(e4_py)
        ld b,a
        ld a,(e4_p)
        add a,a : add a,a : add a,a
        ld c,a
        ld d,1
        ld e,1
        ld a,0x41
        jp dibujar_sprite_ps

dibujar_e3:
        ld a,(e3_act)
        or a
        ret z
        ld a,(tipo_v)
        or a
        jp z,.ds_explosion
        cp 1
        jr z,.ds_enemigo5
        ; láser enemigo 6 si g<10
        ld a,(e3_g)
        cp 10
        ret nc
        ld a,(e3_f)
        or a
        ld hl,spr_peligro_b_ps
        ld de,spr_peligro_b1_ps
        jr z,.ds_laser
        ld hl,spr_peligro_a_ps
        ld de,spr_peligro_a1_ps
.ds_laser:
        ld (laser_sprite),hl
        ld (laser_sprite1),de
        ld c,48                 ; columna 6 en píxeles
        ld b,4
.ds_laser_bucle:
        push bc
        ld hl,(laser_sprite)
        ld b,120                ; fila 15 en píxeles
        ld d,2
        ld e,1
        ld a,0x44
        call dibujar_sprite_ps
        pop bc
        ld a,c : add a,16 : ld c,a
        djnz .ds_laser_bucle
        ; última celda del láser (columna 14): primer glifo con
        ; datos pre-desplazados de 1 celda (con los de 2 celdas
        ; el paso por línea se desalineaba y el rayo se rompía
        ; en puntos junto a la esfera, no continuo como el
        ; original "lnlnlnlnl"/"momomomom")
        ld hl,(laser_sprite1)
        ld b,120
        ld c,112
        ld d,1
        ld e,1
        ld a,0x44
        call dibujar_sprite_ps
        ret
.ds_enemigo5:
        ld a,(e3_b)
        or a
        ld hl,spr_enemigo5a_ps
        jr z,.ds_e5_dibuja
        ld hl,spr_enemigo5b_ps
.ds_e5_dibuja:
        ld a,(e3_f)
        add a,a : add a,a : add a,a
        ld b,a
        ld a,(e5_px)
        ld c,a
        ld d,2
        ld e,1
        ld a,4
        jp dibujar_sprite_ps
        ret
.ds_explosion:
        ld a,(e3_ce3)
        cp 4
        ret nc
        ld a,(parpadeo)         ; rayos intermitentes como el OVER 1
        bit 2,a                   ; del BASIC (parpadeo ~160 ms, no estáticos)
        ret nz
        ld hl,spr_explosion_izq
        ld a,(e3_f)
        ld b,a
        ld a,(e3_g)
        sub 2
        ld c,a
        ld d,2
        ld e,1
        ld a,4
        call dibujar_sprite_fondo
        ld hl,spr_explosion_der
        ld a,(e3_f)
        ld b,a
        ld a,(e3_g)
        add a,2
        ld c,a
        ld d,2
        ld e,1
        ld a,4
        jp dibujar_sprite_fondo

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
        jp dibujar_sprite_fondo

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
        ; fin de juego: sin melodía ni sonidos de enemigos/gota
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
        call espera_frames      ; silencio en fin de juego
.fj_tecla:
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
        call celda_fondo_vacio
        jr nz,.mu_attr_fin      ; pared/objeto: no teñirlo ni al morir
        call dir_pantalla
        ld a,(attr_tmp2)
        ld (de),a
.mu_attr_fin:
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
spr_attr_solo_fondo: ds 1
txt_ptr:    ds 2
txt_attr:   ds 1
txt_fila:   ds 1
txt_col:    ds 1
itl_glifo:  ds 1
test_mode:  ds 1
test_msg_cont: ds 1
musica_on:  db 1                ; música ON por defecto al cargar
musica_contexto: ds 1
musica_tabla: ds 2
musica_enter_prev: ds 1
musica_ptr: ds 2
musica_periodo: ds 2
musica_ciclos10: ds 1
musica_restan: ds 1
musica_slice: ds 1
musica_avance: ds 1
musica_atract_fase: ds 1
musica_frames_prev: ds 1        ; último FRAMES visto (ancla tempo)
scroll_pos: ds 2
scroll_fase: ds 1
scroll_linea: ds 1
scroll_bit: ds 1
scroll_entra_ptr: ds 2
musica_msg_cont: ds 1
titulo_frame: ds 1
laser_sprite: ds 2
laser_sprite1: ds 2
temp_sucia: ds 1
temp_linea: ds 1
muerte_color: ds 1

pant:       ds 1
vidas:      ds 1
puntos:     ds 1
bl equ params_ram+2
puy equ params_ram+3
pux equ params_ram+4
temp_inc equ params_ram+5
temp:       ds 2
temp_aviso_cont: ds 1
temp_color: ds 1                ; color actual del termómetro
temp_parp_cont: ds 1            ; cuenta del cambio de color
jx equ params_ram+1
jy equ params_ram+0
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
prev_jframe: ds 1
jframe_act: ds 1
pspr_lineas: ds 1
pspr_bytes:  ds 1
pspr_dib_bytes: ds 1
pspr_attr_ptr: ds 2
pspr_attr_ini: ds 1
pspr_attr_fin: ds 1
pspr_ocup_cols: ds 10
pspr_scr:    ds 2
pspr_sin_attr: ds 1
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
e1_act equ params_ram+6
e1_q equ params_ram+7
e1_w equ params_ram+8
e1_iw equ params_ram+9
e1_dw equ params_ram+10
e1_z equ params_ram+11
e2_act equ params_ram+12
e2_k equ params_ram+13
e2_l equ params_ram+14
e2_uk equ params_ram+15
e2_dk equ params_ram+16
e2_splash:  ds 1
parpadeo:   ds 1               ; contador para parpadeo de rayos
bomb_parp_slots: ds 24          ; 4 huecos x 6: fase,cuenta,fila,col,ptr
e3_act equ params_ram+17
e3_f equ params_ram+18
e3_g equ params_ram+19
e3_ce3 equ params_ram+20
e3_ce3m equ params_ram+21
e3_b:       ds 1
e3_po:      ds 1
e4_act equ params_ram+22
e4_o equ params_ram+23
e4_p equ params_ram+24
e4_r equ params_ram+25
e4_u equ params_ram+26
e4_i equ params_ram+27
tipo_v equ params_ram+28
params_ram: ds 32
mapa_ram:   ds 19*32*2

fin_codigo:
        display "Johnny Chispas píxel: ",fin_codigo-inicio," bytes, fin en ",fin_codigo
