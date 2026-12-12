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
                out.append(int(m.group(1))); i += 2 + len(m.group(1))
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

scr = Screen(); run_routine(900, 935, scr, {})
maps["titulo"] = scr
scr = Screen(); scr.ink = 0; scr.perm["ink"] = 0; run_routine(3900, 3980, scr, {"t$": decode_str("                "), "vidas": 3})
maps["hud"] = scr
scr = Screen(); run_routine(9000, 9060, scr, {})
maps["final"] = scr

# texto scroll del título: original línea 910 + añadido aprobado por
# Esteban (12-12-2026): ©2026 VERSION EN CODIGO MAQUINA tras
# PETABYTE SOFTWARE y - MUSICA ENTER antes de PULSE UNA TECLA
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
    "TEMPERATURA... - MUSICA ENTER - PULSE UNA TECLA PARA COMENZAR..."
    "                    "))
print("scroll:", len(scroll), scroll[:60])
assert len(scroll) == 350, len(scroll)  # fin en johnny.asm: 350-22=328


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
    "johnny_a": (251, 144), "johnny_b": (251, 145),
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
    "spr_enemigo1_der": [156, 157],            # m n
    "spr_enemigo1_izq": [159, 158],            # p o
    "spr_enemigo2": [160],                     # q
    "spr_enemigo2b": [161],                    # r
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
# (punta arriba, cuerpo estrecho de 4 px) y la salpicadura \r
# (píxeles sueltos). La caída usa \q exacto y una variante
# estirada que conserva su silueta; al tocar el suelo se hacen
# gotitas más pequeñas en 4 frames de 24x8 derivados de \r.
def arte8(filas):
    assert len(filas) == 8 and all(len(f) == 8 for f in filas)
    return bytes(sum(0x80 >> x for x, ch in enumerate(f) if ch == "#")
                 for f in filas)

def arte24(filas):
    """Sprite de 24x8 (3 celdas) -> lista de 3 glifos de 8x8."""
    assert len(filas) == 8 and all(len(f) == 24 for f in filas), [len(f) for f in filas]
    return [arte8([f[c * 8:(c + 1) * 8] for f in filas]) for c in range(3)]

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
    # salpicadura: SOLO puntos pequeños dispersos (píxeles
    # sueltos tipo \r original), 4 frames de 24x8, sin
    # bloques gruesos ni charco sólido
    "spr_splash1": arte24([  # impacto: solo puntos
        "........................",
        "........................",
        "..........#..#..........",
        ".........#....#.........",
        "........#......#........",
        "........................",
        "..........#..#..........",
        ".........#....#........."]),
    "spr_splash2": arte24([  # puntos salen
        "..........#..#..........",
        ".......#........#.......",
        "........................",
        ".....#............#.....",
        "........................",
        "........#......#........",
        "........................",
        ".........#..#..#........"]),
    "spr_splash3": arte24([  # puntos caen separados
        "........................",
        "........................",
        "....#..............#....",
        "........#......#........",
        "........................",
        "......#...#..#...#......",
        "........................",
        "........#..#..#........."]),
    "spr_splash4": arte24([  # charco de puntos
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        ".......#..#..#..#.......",
        ".....#..#..#..#..#..#..."]),
}
for _name, _bitmaps in sprite_custom.items():
    extra[_name] = [gid(b) for b in _bitmaps]

# ---------- cucaracha original (enemigo 1) y flecha de salida ----------
# Cucaracha sin animar, como el original: UDG \m\n (mirando a la
# izquierda) y \p\o (a la derecha), según sentido de patrulla.
def arte16(filas):
    assert len(filas) == 8 and all(len(f) == 16 for f in filas)
    return [arte8([f[:8] for f in filas]), arte8([f[8:] for f in filas])]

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

def map_rows(scr, r0, r1):
    out = []
    for r in range(r0, r1):
        for c in range(32):
            bitmap, attr = scr.cells[r][c]
            out.append((gid(bitmap), attr))
    return out

map_data = {}
for pant in range(9):
    map_data[f"mapa_pant{pant}"] = map_rows(maps[f"pant{pant}"], 0, 19)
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
for d in range(10):
    parts.append(f"GLIFO_DIGITO{d} equ {extra[f'digito{d}']}")
parts.append(f"GLIFO_RAYO_IZQ equ {extra['rayo_izq']}")
parts.append(f"GLIFO_RAYO_DER equ {extra['rayo_der']}")
parts.append("")
parts.append("; ---- sprites: listas de índices de glifo ----")
for name in list(sprite_defs) + list(sprite248) + list(sprite_custom) + ["txt_fin"]:
    parts.append(f"{name}: db " + ",".join(str(i) for i in extra[name]))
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
# 29..31 reservado ; nombre 16 bytes aparte
parts.append("; ---- parámetros por pantalla (32 bytes) + nombre (16) ----")
parts.append("params_pantallas:")
for pant, v in enumerate(params):
    tipo_v = {2705: 0, 8000: 1, 8100: 2}[int(v.get("v", 2705))]
    row = [int(v["y"]), int(v["x"]), int(v["bl"]), int(v["puy"]), int(v["pux"]),
           max(1, round(v.get("a", 0.1) * 256 / 3)),  # termómetro 3x más lento que la 1ª conversión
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
           tipo_v, 0, 0, 0]
    assert len(row) == 32
    parts.append(f"        db " + ",".join(str(b) for b in row) + f"  ; pantalla {pant}")
parts.append("nombres_pantallas:")
for pant, v in enumerate(params):
    name = bytes(v["t$"]).ljust(20)[:20]
    parts.append("        db " + ",".join(str(b) for b in name) + f"  ; {name!r}")

out = ROOT / "src" / "datos.inc"
out.write_text("\n".join(parts) + "\n")
print("escrito", out, out.stat().st_size, "bytes")
