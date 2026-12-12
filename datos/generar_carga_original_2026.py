#!/usr/bin/env python3
"""Pantalla de carga original, cambiando solo el copyright.

Copia byte a byte pantalla-carga.scr, borra el texto antiguo de la zona
inferior derecha y escribe el nuevo con la fuente ROM del Spectrum.
No recolorea ni rellena el dibujo.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'datos', 'pantalla-carga.scr')
ROM = os.path.join(os.path.dirname(ROOT), 'johnny-chispas', 'emu',
                   'jsspeccy', 'roms', '48.rom')
OUT_SCR = os.path.join(ROOT, 'datos', 'pantalla-carga-2026.scr')
OUT_PNG = os.path.expanduser(
    '~/workspace/your_files/johnny-chispas-carga-original-2026.png')
TEXT = '(C)2008 - 2026 Esteban P.A.'
W, H = 256, 192

scr = bytearray(open(SRC, 'rb').read())
rom = open(ROM, 'rb').read()
assert len(scr) == 6912


def bitmap_addr(x, y):
    return (((y & 0xc0) << 5) | ((y & 7) << 8) |
            ((y & 0x38) << 2) + (x // 8))


def set_pixel(x, y, value):
    addr = bitmap_addr(x, y)
    mask = 128 >> (x % 8)
    if value:
        scr[addr] |= mask
    else:
        scr[addr] &= ~mask


# Borrar solo el copyright antiguo (x>=112, y=156..175). En esa zona no
# hay dibujo: el zapato de Johnny termina en y=149 para x>=100.
for y in range(156, 176):
    for x in range(112, W):
        set_pixel(x, y, 0)
# Atributos de esa zona a papel blanco / tinta negra, como el fondo.
for row in range(19, 22):
    for col in range(14, 32):
        scr[6144 + row * 32 + col] = 56

# Texto nuevo centrado en la fila inferior libre, fuente ROM 8x8.
# 27 caracteres * 8 = 216 px; x=20 deja márgenes de 20 px a cada lado.
x0, y0 = 20, 176
for i, ch in enumerate(TEXT):
    glyph = rom[60 * 256 + ord(ch) * 8:60 * 256 + ord(ch) * 8 + 8]
    for dy, bits in enumerate(glyph):
        for dx in range(8):
            set_pixel(x0 + i * 8 + dx, y0 + dy, bool(bits & (128 >> dx)))

open(OUT_SCR, 'wb').write(scr)

# Vista previa decodificando el .scr generado.
from PIL import Image
pal = [(0, 0, 0), (0, 0, 205), (205, 0, 0), (205, 0, 205),
       (0, 205, 0), (0, 205, 205), (205, 205, 0), (205, 205, 205)]
pal_bright = [(0, 0, 0), (0, 0, 255), (255, 0, 0), (255, 0, 255),
              (0, 255, 0), (0, 255, 255), (255, 255, 0), (255, 255, 255)]
img = Image.new('RGB', (W, H))
for y in range(H):
    for xb in range(32):
        bits = scr[bitmap_addr(xb * 8, y)]
        attr = scr[6144 + (y // 8) * 32 + xb]
        colours = pal_bright if attr & 0x40 else pal
        ink, paper = colours[attr & 7], colours[(attr >> 3) & 7]
        for bit in range(8):
            img.putpixel((xb * 8 + bit, y),
                         ink if bits & (128 >> bit) else paper)
img.resize((768, 576), Image.NEAREST).save(OUT_PNG)
print(OUT_SCR, len(scr))
print(OUT_PNG)
