#!/usr/bin/env python3
"""Genera datos.inc para la versión en código máquina de Johnny Chispas.

Interpreta las rutinas de dibujo del BASIC original de Esteban
(referencia/Johnny chispas.bas) y los gráficos del bloque CODE del TAP
(datos/code63000.bin, cargado en 63000 por el BASIC con LOAD "" CODE):

  - CHARS=248*256 : juego de caracteres de tiles (ladrillos, máquinas...)
  - CHARS=251*256 : fuente de texto
  - 65368..65535  : 21 UDG (\\a..\\u)

Salida: src/datos.inc con glifos deduplicados, tilemaps de título,
9 pantallas, HUD y final, y tabla de parámetros por pantalla.
"""
import re, pathlib, struct

ROOT = pathlib.Path(__file__).resolve().parent.parent
BAS = (ROOT / "referencia" / "Johnny chispas.bas").read_text(encoding="latin-1")
CODE = (ROOT / "datos" / "code63000.bin").read_bytes()
ROM = (ROOT.parent / "johnny-chispas" / "emu" / "jsspeccy" / "roms" / "48.rom").read_bytes()

def glyph_bytes(charset, code):
    if 128 <= code <= 143:                      # gráficos de bloque (ROM)
        # bits: 1=cuadrante sup. dcho, 2=sup. izq, 4=inf. dcho, 8=inf. izq
        v = code - 128
        top = (0xF0 if v & 2 else 0) | (0x0F if v & 1 else 0)
        bot = (0xF0 if v & 8 else 0) | (0x0F if v & 4 else 0)
        return bytes([top]*4 + [bot]*4)
    if 144 <= code <= 164:                      # UDG \a..\u
        addr = 65368 + (code - 144) * 8
        return CODE[addr - 63000: addr - 63000 + 8]
    if charset == 60:                           # fuente ROM
        return ROM[60 * 256 + code * 8: 60 * 256 + code * 8 + 8]
    addr = charset * 256 + code * 8
    g = CODE[addr - 63000: addr - 63000 + 8]
    return g.ljust(8, b"\0")

# ---------- decodificación de cadenas del .bas (notación bas2tap) ----------
def decode_str(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            if "a" <= n <= "u":
                out.append(144 + ord(n) - 97); i += 2
            elif n == "#":
                m = re.match(r"#(\d+)", s[i + 1:])
                code = int(m.group(1))
                # Token BASIC impreso: la ROM lo expande a su texto.
                # 201 = "<>", las dos celdas centrales del bogie
                # (":\#201\@" = ":", "<", ">", "@"); tratarlo como
                # un solo glifo estrechaba/desplazaba las ruedas.
                if code == 201:
                    out.extend([ord("<"), ord(">")])
                else:
                    out.append(code)
                i += 2 + len(m.group(1))
            elif n == "*":
                out.append(127); i += 2
            elif n == "\\":
                out.append(92); i += 2
            elif n in ": " and i + 2 < len(s) and s[i + 2] in ": ":
                # gráfico de bloque bas2tap: \:: \:  \ : \  (códigos 128-143)
                # vagones, agua de la cloaca y máquina de climatización
                code = 128
                if n == ":": code += 2 + 8      # columna izquierda
                if s[i + 2] == ":": code += 1 + 4  # columna derecha
                out.append(code); i += 3
            elif n == "@":
                out.append(64); i += 2
            else:
                out.append(ord(n)); i += 2
        else:
            out.append(ord(c)); i += 1
    return out

# ---------- parseo del BASIC ----------
lines = {}
for raw in BAS.splitlines():
    m = re.match(r"\s*(\d+)\s+(.*)$", raw)
    if m:
        lines[int(m.group(1))] = m.group(2).strip()

def split_stmts(text):
    parts, cur, inq, depth = [], "", False, 0
    for ch in text:
        if ch == '"':
            inq = not inq
        if not inq:
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
            elif ch == ":" and depth == 0:
                parts.append(cur); cur = ""; continue
        cur += ch
    parts.append(cur)
    return [p.strip() for p in parts if p.strip()]

def split_items(text):
    parts, cur, inq, depth = [], "", False, 0
    for ch in text:
        if ch == '"':
            inq = not inq
        if not inq:
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
            elif ch == ";" and depth == 0:
                parts.append(cur); cur = ""; continue
        cur += ch
    parts.append(cur)
    return [p.strip() for p in parts]

class Screen:
    """Pantalla de caracteres 24x32: celdas (bitmap8, attr)."""
    def __init__(self):
        self.cells = [[(bytes(8), 0) for _ in range(32)] for _ in range(24)]
        self.row = self.col = 0
        self.ink, self.paper, self.bright, self.flash = 7, 0, 0, 0
        self.inverse = self.over = 0
        # atributos permanentes (INK/PAPER fuera de PRINT); los de
        # dentro de un PRINT son temporales y se reinician al acabar
        # la sentencia, como en el Spectrum (si no, el PAPER 3 de los
        # vagones se heredaba y las bombillas salían con fondo magenta)
        self.perm = dict(ink=7, paper=0, bright=0, flash=0, inverse=0, over=0)
        # atributos permanentes (INK/PAPER fuera de PRINT); los de
        # dentro de un PRINT son temporales y se reinician al acabar
        # la sentencia, como en el Spectrum (si no, el PAPER 3 de los
        # vagones se heredaba y las bombillas salían con fondo magenta)
        self.perm = dict(ink=7, paper=0, bright=0, flash=0, inverse=0, over=0)
        self.charset = 251
    def attr(self):
        return (self.flash << 7) | (self.bright << 6) | (self.paper << 3) | self.ink
    def put(self, code):
        if not (0 <= self.row < 24 and 0 <= self.col < 32):
            self.col += 1; return
        g = glyph_bytes(self.charset, code)
        if self.inverse:
            g = bytes(b ^ 0xFF for b in g)
        old, _ = self.cells[self.row][self.col]
        if self.over:
            g = bytes(a ^ b for a, b in zip(old, g))
        self.cells[self.row][self.col] = (g, self.attr())
        self.col += 1

def eval_expr(expr, vars_):
    expr = expr.strip()
    if expr.startswith('"'):
        return decode_str(expr[1:expr.rindex('"')])
    # CHR$ n
    m = re.fullmatch(r"CHR\$\s*(.+)", expr, re.I)
    if m:
        return [int(eval_expr(m.group(1), vars_))]
    m = re.fullmatch(r"LEN\s+([A-Za-z]\w*\$)", expr, re.I)
    if m:
        return len(vars_.get(m.group(1).lower(), []))
    # variable cadena
    if re.fullmatch(r"[A-Za-z]\w*\$", expr):
        return vars_.get(expr.lower(), [])
    # expresión numérica segura: sustituir variables
    def repl(m):
        name = m.group(0).lower()
        return str(vars_.get(name, 0))
    e = re.sub(r"[A-Za-z]\w*", repl, expr)
    if not re.fullmatch(r"[0-9.+\-*/() ]+", e):
        raise ValueError(f"expresión no soportada: {expr!r} -> {e!r}")
    return eval(e)

def do_print(text, scr, vars_):
    for k, v in scr.perm.items():   # temporales desde permanentes
        setattr(scr, k, v)
    for item in split_items(text):
        if not item:
            continue
        m = re.match(r"AT\s+(.+?)\s*,\s*(.+)$", item, re.I)
        if m:
            scr.row = int(eval_expr(m.group(1), vars_))
            scr.col = int(eval_expr(m.group(2), vars_))
            continue
        m = re.match(r"(INK|PAPER|BRIGHT|FLASH|INVERSE|OVER)\s+(.+)$", item, re.I)
        if m:
            setattr(scr, m.group(1).lower(), int(eval_expr(m.group(2), vars_)))
            continue
        val = eval_expr(item, vars_)
        if isinstance(val, list):
            for code in val:
                scr.put(code)
        elif isinstance(val, (int, float)):
            for code in decode_str(str(int(val)) if val == int(val) else str(val)):
                scr.put(code)

def run_routine(start, end, scr, vars_):
    """Ejecuta líneas start..end (LET/PRINT/FOR/NEXT/POKE/RETURN)."""
    nums = sorted(n for n in lines if start <= n <= end)
    prog = []
    for n in nums:
        for st in split_stmts(lines[n]):
            prog.append((n, st))
    pc, stack = 0, []
    while pc < len(prog):
        ln, st = prog[pc]
        up = st.upper()
        if up.startswith("REM"):
            pc += 1; continue
        if up.startswith("RETURN"):
            return
        m = re.match(r"LET\s+([A-Za-z]\w*\$?)\s*=\s*(.+)$", st, re.I)
        if m:
            vars_[m.group(1).lower()] = eval_expr(m.group(2), vars_)
            pc += 1; continue
        m = re.match(r"POKE\s+23607\s*,\s*(\d+)", st, re.I)
        if m:
            scr.charset = int(m.group(1)); pc += 1; continue
        m = re.match(r"FOR\s+([A-Za-z]\w*)\s*=\s*(.+?)\s+TO\s+(.+?)(?:\s+STEP\s+(.+))?$", st, re.I)
        if m:
            var = m.group(1).lower()
            vars_[var] = eval_expr(m.group(2), vars_)
            stack.append([var, eval_expr(m.group(3), vars_),
                          eval_expr(m.group(4), vars_) if m.group(4) else 1, pc])
            pc += 1; continue
        m = re.match(r"NEXT\s+([A-Za-z]\w*)", st, re.I)
        if m:
            var, limit, step, for_pc = stack[-1]
            vars_[var] += step
            if (step > 0 and vars_[var] <= limit) or (step < 0 and vars_[var] >= limit):
                pc = for_pc + 1
            else:
                stack.pop(); pc += 1
            continue
        if up.startswith("PRINT"):
            do_print(st[5:].strip(), scr, vars_)
            pc += 1; continue
        m = re.match(r"(INK|PAPER|BRIGHT|FLASH|INVERSE|OVER)\s+(.+)$", st, re.I)
        if m:   # fuera de PRINT: atributo permanente
            scr.perm[m.group(1).lower()] = int(eval_expr(m.group(2), vars_))
            setattr(scr, m.group(1).lower(), scr.perm[m.group(1).lower()])
            pc += 1; continue
        if up.startswith("BORDER") or up.startswith("CLS"):
            pc += 1; continue
        raise ValueError(f"línea {ln}: sentencia no soportada: {st!r}")

# ---------- construir mapas ----------
maps, params = {}, []
for pant in range(9):
    scr, vars_ = Screen(), {}
    scr.ink = 0; scr.perm["ink"] = 0
    run_routine(4000 + pant * 100, 4099 + pant * 100, scr, vars_)
    maps[f"pant{pant}"] = scr
    params.append(vars_)
    print(f"pant{pant}: y={vars_['y']} x={vars_['x']} bl={vars_['bl']} "
          f"puerta=({vars_['puy']},{vars_['pux']}) A={vars_.get('a')} "
          f"e={vars_.get('e')} e2={vars_.get('e2')} e3={vars_.get('e3')} "
          f"m={vars_.get('m')} v={vars_.get('v')} t$={bytes(vars_['t$'])!r}")

# Ajustes pedidos por Esteban tras probar en el móvil:
# - Pantalla 8 para el jugador (índice 7, La Oficina): el tubo
#   magenta ocupa las filas 1-2 de la columna 6, pero el BASIC
#   hacía nacer/reaparecer la gota en la fila 4 (k=uk=4), con una
#   fila vacía entre tubo y gota. Nace en la fila 3, pegada al
#   tubo; caída, salpicadura (dk=7) y peligro no cambian. Las
#   otras gotas activas ya nacen pegadas a su soporte: pantalla 1
#   (índice 0) bajo la plataforma de la fila 5 y pantalla 3
#   (índice 2) bajo el tubo de las filas 2-3.
params[7]["k"] = 3
params[7]["uk"] = 3
# - Pantalla 5 para el jugador (índice 4): el enganche del vagón
#   (fila 14, columna 10) se imprimía con INK 2 en el BASIC y
#   salía rojo. Pasa a azul INK 1 BRIGHT; el bit BRIGHT sirve de
#   marca para que es_pared lo siga tratando como pared (la
#   colisión se decide por INK 2) sin cambiar el comportamiento.
_bitmap, _attr = maps["pant4"].cells[14][10]
maps["pant4"].cells[14][10] = (_bitmap, 0x41)
# - Pantalla 9 para el jugador (índice 8): la máquina de
#   climatización azul (filas 10-16, columnas 26-31) se imprimía
#   con INK 1 BRIGHT y la colisión del BASIC solo mira INK 2, así
#   que Johnny a veces se metía dentro saltando desde arriba o
#   por los huecos laterales. El perímetro pasa a glifo blanco
#   con PAPER 1/INK 2 BRIGHT (0x4a): se ve azul sólido igual,
#   pero es_pared lo trata como pared. Los detalles interiores
#   (rejillas de las filas 11, 13 y 15) quedan como el original,
#   inalcanzables tras el perímetro sólido. No se toca el agua
#   azul de otras pantallas, que sigue sin ser pared.
#   La línea 4875 además dejaba espacios invisibles INK 2 encima
#   (fila 9, columnas 26-29) y a la izquierda (columna 25, filas
#   10, 12 y 15): en el BASIC por caracteres hacían de tope, pero
#   en píxel Johnny quedaba flotando sobre la máquina y no podía
#   tocarla desde el suelo. Con el perímetro azul sólido esos
#   topes invisibles sobran y se retiran; la colisión queda en
#   la silueta visible de la máquina.
for _r in range(10, 17):
    for _c in range(26, 32):
        if _r in (10, 16) or _c in (26, 31):
            maps["pant8"].cells[_r][_c] = (bytes(8), 0x4a)
for _c in range(26, 30):
    maps["pant8"].cells[9][_c] = (bytes(8), 6)
for _r in (10, 12, 15):
    maps["pant8"].cells[_r][25] = (bytes(8), 6)
# - Centrado gota/ladrillo pedido por Esteban (13-12-2026):
#   el ladrillo destino de la gota es una plataforma de 2 celdas
#   (glifos 107+108, dibujo visible de 14 px). En la pantalla 3
#   (índice 2) ocupaba las columnas 6-7 (visible x49..62, centro
#   55,5) y la gota cae en la columna 6 (centro 51,5): 4 px a la
#   izquierda del centro del ladrillo. En la pantalla 8 (índice
#   7) ocupaba las columnas 5-6 (visible x41..54, centro 47,5)
#   con la misma gota en la columna 6: 4 px a la derecha. Se
#   desplaza el dibujo del ladrillo 4 px hacia la gota en ambas
#   (visible x45..58, centro 51,5, centrado con gota y
#   salpicadura); al quedar a caballo de las columnas 5-7, las
#   tres celdas van con INK 2 para que la plataforma siga
#   colisionando y soportando a Johnny como antes.
for _pant, _col in ((2, 6), (7, 5)):
    _b0, _ = maps[f"pant{_pant}"].cells[9][_col]
    _b1, _ = maps[f"pant{_pant}"].cells[9][_col + 1]
    _celdas = [bytearray(8) for _ in range(3)]
    for _r in range(8):
        _v = ((_b0[_r] << 8) | _b1[_r]) << 4  # visible x45..58
        for _i in range(3):
            _celdas[_i][_r] = (_v >> (16 - 8 * _i)) & 0xFF
    for _i in range(3):
        maps[f"pant{_pant}"].cells[9][5 + _i] = (bytes(_celdas[_i]), 2)
# - Pantalla 1 (índice 0): la gota cae en la columna 22 sobre
#   el ladrillo de las columnas 21-22 (visible x170..182, centro
#   176) y su centro quedaba en 179,5. Se desplaza la gota 2 px
#   a la izquierda (centro 177,5) con el parámetro e2_dx
#   (byte 29, reservado) que suma el motor al dibujarla, al
#   borrar su zona y en su colisión píxel; la lógica de celdas
#   del BASIC (columna 22) no cambia.
params[0]["e2_dx"] = 254  # -2 en byte sin signo

scr = Screen(); run_routine(900, 935, scr, {})
maps["titulo"] = scr
scr = Screen(); scr.ink = 0; scr.perm["ink"] = 0; run_routine(3900, 3980, scr, {"t$": decode_str("                "), "vidas": 3})
maps["hud"] = scr
scr = Screen(); run_routine(9000, 9060, scr, {})
maps["final"] = scr

# texto scroll del título: original línea 910 + añadido aprobado por
# Esteban (12-12-2026): ©2026 VERSION EN CODIGO MAQUINA tras
# PETABYTE SOFTWARE y - MUSICA ON/OFF PULSA ENTER antes de PULSE UNA TECLA
# (texto exacto pedido por Esteban).
# En Spectrum © es \* (código 127); separador " - " compatible
# con la fuente del juego. Se conserva el relleno de espacios
# inicial/final del original para que el rótulo entre y salga.
scroll = bytes(decode_str(
    "                           "
    "\\*2008 PETABYTE SOFTWARE - \\*2026 VERSION EN CODIGO MAQUINA - "
    "AYUDA A JOHNNY CHISPAS A SUSTITUIR TODAS LAS BOMBILLAS FUNDIDAS "
    "E INTENTA LLEGAR AL CUARTO DE MAQUINAS PARA REPARAR EL SISTEMA "
    "DE CLIMATIZACION... SORTEA LOS ENEMIGOS Y VIGILA LA "
    "TEMPERATURA... - MUSICA ON/OFF PULSA ENTER - PULSE UNA TECLA PARA COMENZAR..."
    "                    "))
print("scroll:", len(scroll), scroll[:60])
assert len(scroll) == 363, len(scroll)  # fin en johnny.asm: 363-22=341


# Bogies/ruedas de los vagones: dibujo ORIGINAL del BASIC
# ("9; =?" / ":#201@" con charset 248, INK 4), sin redibujar,
# como pidió Esteban tras probar la mejora anterior.

# ---------- deduplicar glifos ----------
glyphs, gindex = [], {}
def gid(bitmap):
    if bitmap not in gindex:
        gindex[bitmap] = len(glyphs); glyphs.append(bitmap)
    return gindex[bitmap]

# glifos sueltos que necesita el motor
extra = {}
for name, (charset, code) in {
    "blanco": (251, 32), "bombilla": (251, 144 + 18),
    "enganche": (251, 138),  # bloque izquierdo del enganche vagón
}.items():
    extra[name] = gid(glyph_bytes(charset, code))
for d in range(10):
    extra[f"digito{d}"] = gid(glyph_bytes(251, 48 + d))
# sprites: pares de caracteres
sprite_defs = {
    "spr_johnny_der0": [144, 145, 146, 147],   # a b / c d
    "spr_johnny_der1": [144, 145, 148, 149],   # a b / e f
    "spr_johnny_izq0": [150, 151, 152, 153],   # g h / i j
    "spr_johnny_izq1": [150, 151, 154, 155],   # g h / k l
}
for name, codes in sprite_defs.items():
    extra[name] = [gid(glyph_bytes(251, c)) for c in codes]
# sprites con charset 248 (enemigos 4,5,6 y explosión)
sprite248 = {
    "spr_enemigo4a": [ord("E")], "spr_enemigo4b": [ord("F")],
    "spr_enemigo5a": [ord("["), 92], "spr_enemigo5b": [ord("]"), ord("^")],
    "spr_peligro_a": [ord("l"), ord("n")], "spr_peligro_b": [ord("m"), ord("o")],
    "spr_explosion_izq": [ord("."), ord(".")],
    "spr_explosion_der": [ord("/"), ord("/")],
    "spr_interruptor": [ord("q"), ord("r")],
}
for name, codes in sprite248.items():
    extra[name] = [gid(glyph_bytes(248, c)) for c in codes]
# rayos del título: en el BASIC se imprimen "..." y "///" con
# POKE 23607,248 (charset de tiles), donde son glifos de rayo
extra["rayo_izq"] = gid(glyph_bytes(248, ord(".")))
extra["rayo_der"] = gid(glyph_bytes(248, ord("/")))
# texto suelto
for name, txt in {"txt_fin": "     FIN DE JUEGO    "}.items():
    extra[name] = [gid(glyph_bytes(251, c)) for c in decode_str(txt)]


# ---------- animación de la gota (enemigo 2) ----------
# Forma ORIGINAL del juego como base: el UDG \q del bloque CODE
# (punta arriba, cuerpo estrecho de 4 px). La caída usa \q exacto
# y una variante estirada que conserva su silueta. La salpicadura
# es la aprobada por Esteban el 12-12-2026 (imagen de frames tipo
# Abu Simbel, dibujo propio), en su versión muy estrecha de
# 12x8 con 10 px visibles como máximo por fila
# (generar_gota_muy_estrecha.py): impacto aplastado, coronita
# de chorritos, gotitas separadas y charquito corto que
# desaparece, sobresaliendo apenas del ladrillo de 8 px.
def arte8(filas):
    assert len(filas) == 8 and all(len(f) == 8 for f in filas)
    return bytes(sum(0x80 >> x for x, ch in enumerate(f) if ch == "#")
                 for f in filas)

def arte16(filas):
    """Sprite de 16x8 (2 celdas) -> lista de 2 glifos de 8x8."""
    assert len(filas) == 8 and all(len(f) == 16 for f in filas), [len(f) for f in filas]
    return [arte8([f[:8] for f in filas]), arte8([f[8:] for f in filas])]

def arte12(filas):
    """Sprite de 12x8 en 2 celdas -> lista de 2 glifos.

    Sin desplazamiento interno: al dibujarlo en
    x = columna*8-2 queda centrado sobre el ladrillo de
    8 px de la gota (sobresale 2 px por cada lado).
    """
    assert len(filas) == 8 and all(len(f) == 12 for f in filas), [len(f) for f in filas]
    return arte16([f + "...." for f in filas])

# UDG \q original exacto, extraído del bloque CODE en 65496:
# bytes 8,24,24,60,60,60,60,24
GOTA_ORIGINAL = [
    "....#...", "...##...", "...##...", "..####..",
    "..####..", "..####..", "..####..", "...##..."]

sprite_custom = {
    # gota cayendo: \q original exacto
    "spr_gota0": [arte8(GOTA_ORIGINAL)],
    # estirada cayendo: misma silueta de \q, punta un píxel más larga
    "spr_gota1": [arte8([
        "....#...", "....#...", "...##...", "...##...",
        "..####..", "..####..", "..####..", "...##..."])],
    # pegada al suelo: \q se aplana un poco antes del impacto
    "spr_gota2": [arte8([
        "........", "....#...", "...##...", "..####..",
        "..####..", ".######.", ".######.", "..####.."])],
    # salpicadura muy estrecha aprobada
    # (generar_gota_muy_estrecha.py): arte 12x8 cian, 10 px
    # visibles como máximo por fila, sustituye a la de 16x8
    "spr_splash1": arte12([  # 1 impacto aplastado
        "............",
        "............",
        "............",
        "............",
        ".....##.....",
        "...######...",
        "..########..",
        ".##########."]),
    "spr_splash2": arte12([  # 2 coronita de chorritos
        ".#........#.",
        "..#..#..#...",
        ".#..#..#..#.",
        "..#.#..#.#..",
        "...##..##...",
        "....####....",
        "...######...",
        "..########.."]),
    "spr_splash3": arte12([  # 3 gotitas separadas
        ".#...#...#..",
        "#...........",
        "..#..##...#.",
        "............",
        ".#........#.",
        "............",
        "............",
        "...######..."]),
    "spr_splash4": arte12([  # 4 charquito corto
        "............",
        "............",
        "............",
        "............",
        "............",
        "............",
        ".....#.#....",
        "..###.###..."]),
}
for _name, _bitmaps in sprite_custom.items():
    extra[_name] = [gid(b) for b in _bitmaps]

# ---------- cucaracha original (enemigo 1) y flecha de salida ----------
# Cucaracha sin animar, como el original: UDG \m\n (mirando a la
# izquierda) y \p\o (a la derecha), según sentido de patrulla.
def filas_udg(codes):
    gs = [glyph_bytes(251, c) for c in codes]
    return ["".join("#" if g[r] >> (7 - x) & 1 else "."
                    for g in gs for x in range(8)) for r in range(8)]

cuca_izq0 = filas_udg([156, 157])   # \m \n, cabeza a la izquierda
cuca_der0 = filas_udg([159, 158])   # \p \o, cabeza a la derecha
sprite_custom2 = {
    "spr_cuca_izq0": arte16(cuca_izq0),
    "spr_cuca_der0": arte16(cuca_der0),
    # flecha de salida (16x8): astil + punta triangular clara
    # apuntando a la puerta, a la derecha (punta en la columna 15)
    "spr_flecha": arte16([
        "............#...",
        "............##..",
        "............###.",
        ".###############",
        ".###############",
        "............###.",
        "............##..",
        "............#..."]),
}
for _name, _bitmaps in sprite_custom2.items():
    extra[_name] = [gid(b) for b in _bitmaps]
sprite_custom.update(sprite_custom2)

# ---------- máscaras de Johnny (sprite sólido, sin XOR) ----------
# Silueta rellena por fila: entre el primer y el último píxel de
# cada fila de 16 px todo es cuerpo, así el fondo no se ve a
# través del muñeco (ojo, huecos del torso) y no parpadea como
# con el OVER 1 del BASIC. Se emite una lista de glifos máscara
# paralela a cada frame de Johnny.
masc_johnny = {}
for _name in ("spr_johnny_der0", "spr_johnny_der1",
              "spr_johnny_izq0", "spr_johnny_izq1"):
    _codes = sprite_defs[_name]
    _gs = [glyph_bytes(251, c) for c in _codes]
    # Silueta rellena por fila, dilatada 1 px en todas direcciones:
    # al pasar por delante de un objeto se ve el contorno negro de
    # Johnny recortado sobre él, sin mezclarse (petición 17-12-2026).
    _rows = []
    for _cy in range(2):
        for _r in range(8):
            _bits = [(_gs[_cy * 2 + _cx][_r] >> (7 - _x)) & 1
                     for _cx in range(2) for _x in range(8)]
            _on = [i for i, b in enumerate(_bits) if b]
            _row = 0
            if _on:
                for _i in range(min(_on), max(_on) + 1):
                    _row |= 1 << (15 - _i)
            _rows.append(_row)
    _mask_cells = []
    for _cy in range(2):
        _cell = [bytearray(8), bytearray(8)]
        for _r in range(8):
            _i = _cy * 8 + _r
            _m = 0
            for _j in (_i - 1, _i, _i + 1):
                if 0 <= _j < 16:
                    _m |= _rows[_j] | (_rows[_j] << 1) | (_rows[_j] >> 1)
            _m &= 0xFFFF
            _cell[0][_r] = _m >> 8
            _cell[1][_r] = _m & 0xFF
        _mask_cells += [bytes(_cell[0]), bytes(_cell[1])]
    masc_johnny[_name + "_masc"] = [gid(b) for b in _mask_cells]

# Máscaras de enemigos móviles píxel: cucaracha (original, sin
# animar), gota al caer (la salpicadura sigue en XOR),
# enemigos 4 y 5 y láser. Misma silueta rellena por fila.
def mascara_de(bitmaps, ancho, alto):
    cells = []
    for cy in range(alto):
        cell = [bytearray(8) for _ in range(ancho)]
        for r in range(8):
            bits = [(bitmaps[cy * ancho + cx][r] >> (7 - x)) & 1
                    for cx in range(ancho) for x in range(8)]
            on = [i for i, b in enumerate(bits) if b]
            if on:
                for i in range(min(on), max(on) + 1):
                    cell[i // 8][r] |= 0x80 >> (i % 8)
        cells += [bytes(c) for c in cell]
    return [gid(b) for b in cells]

masc_enemigos = {
    "spr_cuca_izq0_masc": mascara_de(sprite_custom2["spr_cuca_izq0"], 2, 1),
    "spr_cuca_der0_masc": mascara_de(sprite_custom2["spr_cuca_der0"], 2, 1),
    "spr_gota0_masc": mascara_de(sprite_custom["spr_gota0"], 1, 1),
    "spr_gota1_masc": mascara_de(sprite_custom["spr_gota1"], 1, 1),
    "spr_gota2_masc": mascara_de(sprite_custom["spr_gota2"], 1, 1),
}
for _name, _ancho in (("spr_enemigo4a", 1), ("spr_enemigo4b", 1),
                      ("spr_enemigo5a", 2), ("spr_enemigo5b", 2),
                      ("spr_peligro_a", 2), ("spr_peligro_b", 2)):
    _bitmaps = [glyph_bytes(248, c) for c in sprite248[_name]]
    masc_enemigos[_name + "_masc"] = mascara_de(_bitmaps, _ancho, 1)

def map_rows(scr, r0, r1, preparar_fondo=False):
    out = []
    for r in range(r0, r1):
        for c in range(32):
            bitmap, attr = scr.cells[r][c]
            if preparar_fondo and not any(bitmap):
                ink = attr & 7
                paper = (attr >> 3) & 7
                # Fondo realmente vacío: INK amarillo invisible sobre
                # PAPER negro. Johnny no pinta atributos al dibujarse,
                # así se ve amarillo sobre el fondo y nunca tiñe los
                # píxeles de una pared/objeto con el que comparta celda.
                # Se conservan las paredes invisibles INK 2 (colisión)
                # y las celdas con PAPER de color (vagones, etc.).
                if paper == 0 and not (attr & 0x80) and ink != 2:
                    attr = 6
            out.append((gid(bitmap), attr))
    return out

map_data = {}
for pant in range(9):
    map_data[f"mapa_pant{pant}"] = map_rows(
        maps[f"pant{pant}"], 0, 19, preparar_fondo=True)
map_data["mapa_titulo"] = map_rows(maps["titulo"], 0, 22)
map_data["mapa_hud"] = map_rows(maps["hud"], 19, 22)
map_data["mapa_final"] = map_rows(maps["final"], 0, 22)

fuente_ids = [gid(glyph_bytes(251, c)) for c in range(32, 128)]
print("glifos distintos:", len(glyphs))
assert len(glyphs) < 256

# ---------- emitir datos.inc ----------
def db_bytes(data, per=16):
    out = []
    for i in range(0, len(data), per):
        out.append("        db " + ",".join(str(b) for b in data[i:i + per]))
    return "\n".join(out)

parts = ["; datos.inc — GENERADO por datos/generar_datos.py, no editar a mano.",
         "; Gráficos y pantallas extraídos del BASIC/TAP originales de Esteban.", ""]
parts.append("; ---- glifos (8 bytes cada uno) ----")
parts.append("glifos:")
for i, g in enumerate(glyphs):
    parts.append(f"        db " + ",".join(str(b) for b in g) + f"  ; {i}")
parts.append(f"GLIFO_BLANCO equ {extra['blanco']}")
parts.append(f"GLIFO_BOMBILLA equ {extra['bombilla']}")
parts.append(f"GLIFO_ENGANCHE equ {extra['enganche']}")
for d in range(10):
    parts.append(f"GLIFO_DIGITO{d} equ {extra[f'digito{d}']}")
parts.append(f"GLIFO_RAYO_IZQ equ {extra['rayo_izq']}")
parts.append(f"GLIFO_RAYO_DER equ {extra['rayo_der']}")
parts.append("")
parts.append("; ---- sprites: listas de índices de glifo ----")
# Solo las listas que usa el motor (dibujo XOR y colisión
# pixel perfect por bitmap); las máscaras solo alimentan los
# datos pre-desplazados y ya no se emiten como listas.
for name in (["spr_johnny_der0", "spr_johnny_der1",
              "spr_johnny_izq0", "spr_johnny_izq1",
              "spr_enemigo4a", "spr_enemigo4b",
              "spr_enemigo5a", "spr_enemigo5b",
              "spr_peligro_a", "spr_peligro_b",
              "spr_explosion_izq", "spr_explosion_der",
              "spr_interruptor"]
             + list(sprite_custom) + ["txt_fin"]):
    parts.append(f"{name}: db " + ",".join(str(i) for i in extra[name]))
parts.append("")

# Sprites con máscara PRE-DESPLAZADOS para los 8 desplazamientos
# horizontales: por desplazamiento, por línea, por byte (ancho+1
# bytes) pares sprite,máscara. Dibujar así es copiar bytes sin
# desplazar en tiempo real, mucho más rápido: el redibujo tras el
# HALT de sincronismo cabe antes de que el haz llegue a los
# sprites y no parpadean al moverse.
def preshift_bitmaps(bitmaps, mask_bitmaps, ancho, alto):
    # filas de píxeles como enteros de ancho*8 bits
    def filas(bms):
        out = []
        for cy in range(alto):
            for r in range(8):
                v = 0
                for cx in range(ancho):
                    v = (v << 8) | bms[cy * ancho + cx][r]
                out.append(v)
        return out
    spr, msk = filas(bitmaps), filas(mask_bitmaps)
    total_bits = (ancho + 1) * 8
    data = []
    for shift in range(8):
        for i in range(alto * 8):
            sv = spr[i] << (8 - shift) if shift else spr[i] << 8
            mv = msk[i] << (8 - shift) if shift else msk[i] << 8
            for b in range(ancho + 1):
                desp = total_bits - 8 * (b + 1)
                data.append((sv >> desp) & 0xFF)
                data.append((mv >> desp) & 0xFF)
    return data

preshift_defs = []
for _name in ("spr_johnny_der0", "spr_johnny_der1",
              "spr_johnny_izq0", "spr_johnny_izq1"):
    preshift_defs.append((_name, [glyph_bytes(251, c) for c in sprite_defs[_name]],
                          [glyphs[i] for i in masc_johnny[_name + "_masc"]], 2, 2))
for _name in ("spr_cuca_izq0", "spr_cuca_der0"):
    preshift_defs.append((_name, sprite_custom2[_name],
                          [glyphs[i] for i in masc_enemigos[_name + "_masc"]], 2, 1))
for _name in ("spr_gota0", "spr_gota1", "spr_gota2"):
    preshift_defs.append((_name, sprite_custom[_name],
                          [glyphs[i] for i in masc_enemigos[_name + "_masc"]], 1, 1))
for _name, _ancho in (("spr_enemigo4a", 1), ("spr_enemigo4b", 1),
                      ("spr_enemigo5a", 2), ("spr_enemigo5b", 2),
                      ("spr_peligro_a", 2), ("spr_peligro_b", 2)):
    preshift_defs.append((_name, [glyph_bytes(248, c) for c in sprite248[_name]],
                          [glyphs[i] for i in masc_enemigos[_name + "_masc"]], _ancho, 1))
# Última celda del láser (columna 14): variante de 1 celda con el
# primer glifo (l/m). Reusar los datos de 2 celdas con ancho 1
# desalineaba el paso por línea y el rayo salía roto en puntos
# junto a la esfera derecha, en vez de continuo como el original
# ("lnlnlnlnl" / "momomomom", rutinas 8120/8130 del BASIC).
for _name, _code in (("spr_peligro_a1", ord("l")),
                     ("spr_peligro_b1", ord("m"))):
    _bm = [glyph_bytes(248, _code)]
    preshift_defs.append((_name, _bm,
                          [glyphs[i] for i in mascara_de(_bm, 1, 1)], 1, 1))
parts.append("; sprites con máscara pre-desplazados (8 desplazamientos,")
parts.append("; por línea pares sprite,máscara de ancho+1 bytes)")
for _name, _bms, _mbms, _ancho, _alto in preshift_defs:
    parts.append(f"{_name}_ps:")
    parts.append(db_bytes(preshift_bitmaps(_bms, _mbms, _ancho, _alto), 24))
parts.append("")
for name, cells in map_data.items():
    parts.append(f"; ---- {name}: {len(cells)//32} filas x 32, pares glifo,attr ----")
    parts.append(f"{name}:")
    flat = [b for pair in cells for b in pair]
    parts.append(db_bytes(flat, 32))
    parts.append("")

parts.append("; ---- tabla fuente texto (códigos 32..127 -> glifo) ----")
parts.append("tabla_fuente:")
parts.append(db_bytes(fuente_ids, 32))
parts.append("")
parts.append("; ---- texto scroll del título ----")
parts.append("texto_scroll:")
parts.append(db_bytes(list(scroll) + [0]))
parts.append("")

# tabla de parámetros por pantalla: 32 bytes por pantalla
#  0 y,1 x,2 bl,3 puy,4 pux,5 temp_inc(1/256),6 e,7 q,8 w,9 iw,10 dw,11 z,
# 12 e2,13 k,14 l,15 uk,16 dk, 17 e3,18 f,19 g,20 ce3,21 ce3m,
# 22 m,23 o,24 p,25 r,26 u,27 i, 28 tipo_v (0=explosión,1=enemigo5,2=enemigo6)
# 29 e2_dx (desplazamiento píxel de la gota, con signo en byte),
# 30..31 reservado ; nombre 16 bytes aparte
parts.append("; ---- parámetros por pantalla (32 bytes) + nombre (16) ----")
parts.append("params_pantallas:")
for pant, v in enumerate(params):
    tipo_v = {2705: 0, 8000: 1, 8100: 2}[int(v.get("v", 2705))]
    row = [int(v["y"]), int(v["x"]), int(v["bl"]), int(v["puy"]), int(v["pux"]),
           max(1, round(v.get("a", 0.1) * 256 / 2)),  # termómetro: /2 (antes /3, ~1,5x más rápido; pantalla 0 ~61 s -> ~42 s)
           int(v.get("e", 0)), int(v.get("q", 0)), int(v.get("w", 0)),
           int(v.get("iw", 0)), int(v.get("dw", 0)), int(v.get("z", 0)),
           int(v.get("e2", 0)), int(v.get("k", 0)), int(v.get("l", 0)),
           int(v.get("uk", 0)), int(v.get("dk", 0)),
           int(v.get("e3", 0)), int(v.get("f", 0)), int(v.get("g", 0)),
           # cuadros eléctricos (tipo_v 0): +4 pasos de enemigo
           # (~0,48 s) de ventana apagada/segura para pasar
           int(v.get("ce3", 0)) + (4 if tipo_v == 0 else 0),
           int(v.get("ce3m", 0)) + (4 if tipo_v == 0 else 0),
           int(v.get("m", 0)), int(v.get("o", 0)), int(v.get("p", 0)),
           int(v.get("r", 0)), int(v.get("u", 0)), int(v.get("i", 0)),
           tipo_v, int(v.get("e2_dx", 0)), 0, 0]
    assert len(row) == 32
    parts.append(f"        db " + ",".join(str(b) for b in row) + f"  ; pantalla {pant}")
parts.append("nombres_pantallas:")
for pant, v in enumerate(params):
    name = bytes(v["t$"]).ljust(20)[:20]
    parts.append("        db " + ",".join(str(b) for b in name) + f"  ; {name!r}")

out = ROOT / "src" / "datos.inc"
out.write_text("\n".join(parts) + "\n")
print("escrito", out, out.stat().st_size, "bytes")
