#!/usr/bin/env python3
"""Prueba visual: salpicadura de la gota de 12x8 como máximo.

Solo un poco más ancha que la gota original (4 px de cuerpo):
la salpicadura ocupa 12 px, así que sobresale unos 2 px por cada
lado del ladrillo de 8 px sobre el que cae. Solo genera la imagen
de prueba; no toca el juego.
"""
from PIL import Image, ImageDraw, ImageFont

# Gota original \q (8x8), bytes 8,24,24,60,60,60,60,24 (cuerpo de 4 px)
CAE = [
    "....#...", "...##...", "...##...", "..####..",
    "..####..", "..####..", "..####..", "...##...",
]

# Salpicadura muy estrecha: 12x8, centrada sobre el punto de impacto
SPLASH = [
    [  # 1 impacto aplastado
        "............",
        "............",
        "............",
        "............",
        ".....##.....",
        "...######...",
        "..########..",
        ".##########.",
    ],
    [  # 2 coronita de chorritos
        ".#........#.",
        "..#..#..#...",
        ".#..#..#..#.",
        "..#.#..#.#..",
        "...##..##...",
        "....####....",
        "...######...",
        "..########..",
    ],
    [  # 3 gotitas separadas
        ".#...#...#..",
        "#...........",
        "..#..##...#.",
        "............",
        ".#........#.",
        "............",
        "............",
        "...######...",
    ],
    [  # 4 charquito corto
        "............",
        "............",
        "............",
        "............",
        "............",
        "............",
        ".....#.#....",
        "..###.###...",
    ],
]

for frame in SPLASH:
    assert len(frame) == 8 and all(len(f) == 12 for f in frame)
    ancho = max(
        (f.rindex("#") - f.index("#") + 1) if "#" in f else 0 for f in frame
    )
    assert ancho <= 12, ancho
    print("ancho frame:", ancho)

LABELS = ["CAE", "1 IMPACTO", "2 CORONITA", "3 GOTITAS", "4 CHARQUITO"]
FRAMES = [CAE] + SPLASH
WIDTHS = [8, 12, 12, 12, 12]

SCALE = 16
PANEL_W = 24 * SCALE
PANEL_H = 13 * SCALE
LABEL_H = 52
GAP = 24
MARGIN = 24
FLOOR_H = 2 * SCALE

W = MARGIN * 2 + len(FRAMES) * PANEL_W + (len(FRAMES) - 1) * GAP
H = LABEL_H + PANEL_H + MARGIN
img = Image.new("RGB", (W, H), (0, 0, 0))
d = ImageDraw.Draw(img)
try:
    font = ImageFont.truetype(
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 34)
except OSError:
    font = ImageFont.load_default()

CYAN = (0, 205, 205)
RED = (215, 0, 0)
DARKRED = (120, 0, 0)
GUIDE = (90, 90, 90)

for i, (label, frame, fw) in enumerate(zip(LABELS, FRAMES, WIDTHS)):
    x0 = MARGIN + i * (PANEL_W + GAP)
    y0 = LABEL_H
    tw = d.textlength(label, font=font)
    d.text((x0 + (PANEL_W - tw) / 2, 6), label, fill=(255, 255, 255), font=font)
    d.rectangle([x0, y0, x0 + PANEL_W - 1, y0 + PANEL_H - 1],
                outline=(70, 70, 70), width=2)
    fy = y0 + PANEL_H - FLOOR_H
    # suelo de ladrillos rojos con juntas cada 8 px Spectrum
    d.rectangle([x0 + 1, fy, x0 + PANEL_W - 2, y0 + PANEL_H - 2], fill=RED)
    for bx in range(0, 25, 8):
        gx = x0 + bx * SCALE
        d.line([gx, fy, gx, y0 + PANEL_H - 2], fill=DARKRED, width=3)
    d.line([x0 + 1, fy + SCALE, x0 + PANEL_W - 2, fy + SCALE],
           fill=DARKRED, width=3)
    for mx in range(1, 24, 4):
        for my in (0, 1):
            px = x0 + ((mx + my * 2) % 24) * SCALE
            py = fy + my * SCALE + 3
            d.rectangle([px, py, px + SCALE - 4, py + SCALE - 6], fill=DARKRED)
    # guías verticales del ladrillo central (8 px) para ver cuánto sobresale
    for bx in (8, 16):
        gx = x0 + bx * SCALE
        for gy in range(y0 + 4, fy, 18):
            d.line([gx, gy, gx, gy + 9], fill=GUIDE, width=2)
    # sprite centrado, apoyado sobre el suelo
    sx = x0 + (24 - fw) // 2 * SCALE
    sy = fy - 8 * SCALE
    for ry, row in enumerate(frame):
        for rx, ch in enumerate(row):
            if ch == "#":
                px = sx + rx * SCALE
                py = sy + ry * SCALE
                d.rectangle([px, py, px + SCALE - 1, py + SCALE - 1], fill=CYAN)

out = "/home/hatch/workspace/your_files/johnny-chispas-gota-salpicadura-muy-estrecha.png"
img.save(out)
print(out, img.size)
