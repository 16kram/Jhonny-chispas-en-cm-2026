#!/usr/bin/env python3
"""Construye Johnny Chispas píxel: datos, binario Z80, TAP y HTML jugable.

Uso: python3 build.py
Requiere sjasmplus en tools/sjasmplus o en el PATH
(https://github.com/z00m128/sjasmplus). El HTML usa JSSpeccy 3 del
proyecto hermano ../johnny-chispas/emu si existe.
"""
import pathlib, shutil, struct, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent
SALIDA = ROOT.parent / "your_files"

def bloque_tap(flag, datos):
    cuerpo = bytes([flag]) + datos
    chk = 0
    for b in cuerpo:
        chk ^= b
    cuerpo += bytes([chk])
    return struct.pack("<H", len(cuerpo)) + cuerpo

def cabecera(tipo, nombre, longitud, par1, par2=32768):
    return bloque_tap(0, bytes([tipo]) + nombre.encode().ljust(10)[:10]
                      + struct.pack("<HHH", longitud, par1, par2))

def numero_basic(n):
    """Número en un listado BASIC: dígitos + 0x0E + entero de 5 bytes.
    Como en el cargador original (CLEAR 63000), se usa siempre el
    formato de entero pequeño, también para 32768."""
    return str(n).encode() + b"\x0e\x00\x00" + struct.pack("<H", n) + b"\x00"

def cargador_basic():
    # 10 INK 7: PAPER 7: CLEAR VAL "32767": POKE 23739,111:
    #    LOAD ""SCREEN$: LOAD ""CODE: POKE 23739,244:
    #    RANDOMIZE USR 32768
    # POKE 23739,111 es el truco clásico Spectrum para suprimir
    # los mensajes de carga de la ROM («Bytes: Johnny»): desvía
    # la salida del canal de pantalla, así el mensaje ni se
    # imprime ni borra el bitmap de la cucaracha (con INK 7 solo
    # se hacía invisible, pero seguía machacando el dibujo).
    # Se restaura con POKE 23739,244 tras cargar el código.
    # INK 7/PAPER 7 se mantiene por si algo se imprimiera.
    # Tokens Spectrum: INK=D9, PAPER=DA, CLEAR=FD, VAL=B0,
    # POKE=F4, LOAD=EF, SCREEN$=AA, CODE=AF, RANDOMIZE=F9, USR=C0.
    linea = (b'\xd9' + numero_basic(7) + b':'
             b'\xda' + numero_basic(7) + b':'
             b'\xfd\xb0"32767":'
             b'\xf4' + numero_basic(23739) + b',' + numero_basic(111) + b':'
             b'\xef""\xaa:'
             b'\xef""\xaf:'
             b'\xf4' + numero_basic(23739) + b',' + numero_basic(244) + b':'
             b'\xf9\xc0' + numero_basic(32768) + b'\r')
    return struct.pack(">HH", 10, len(linea)) + linea

def construir_tap(binario):
    """TAP clásico: programa BASIC «Johnny» con autoarranque,
    pantalla de carga original 2026 (SCREEN$) y código máquina.
    Las tres cabeceras se llaman Johnny."""
    pantalla = (ROOT / "datos" / "pantalla-carga-2026.scr").read_bytes()
    if len(pantalla) != 6912:
        sys.exit(f"pantalla-carga-2026.scr: {len(pantalla)} bytes, no 6912")
    prog = cargador_basic()
    return b"".join([
        cabecera(0, "Johnny", len(prog), 10, len(prog)),
        bloque_tap(255, prog),
        cabecera(3, "Johnny", len(pantalla), 16384),
        bloque_tap(255, pantalla),
        cabecera(3, "Johnny", len(binario), 32768),
        bloque_tap(255, binario),
    ])

def main():
    subprocess.run([sys.executable, str(ROOT / "datos" / "generar_datos.py")],
                   check=True)
    sjasm = ROOT / "tools" / "sjasmplus"
    cmd = [str(sjasm) if sjasm.exists() else shutil.which("sjasmplus"),
           "--raw=" + str(ROOT / "johnny.bin"),
           "--sym=" + str(ROOT / "johnny.sym"),
           str(ROOT / "src" / "johnny.asm")]
    if not cmd[0]:
        sys.exit("No se encuentra sjasmplus (tools/sjasmplus o PATH)")
    subprocess.run(cmd, check=True, cwd=ROOT)
    binario = (ROOT / "johnny.bin").read_bytes()
    print(f"binario: {len(binario)} bytes en 32768..{32768 + len(binario) - 1}")
    # TAP clásico construido aquí: BASIC «Johnny» + SCREEN$ + código.
    tap = construir_tap(binario)
    (ROOT / "johnny-chispas-pixel.tap").write_bytes(tap)
    SALIDA.mkdir(exist_ok=True)
    destino = SALIDA / "johnny-chispas-pixel.tap"
    destino.write_bytes(tap)
    print("TAP:", destino, len(tap), "bytes")

    # HTML jugable reutilizando el constructor anterior con el TAP CM
    emu = ROOT.parent / "johnny-chispas" / "emu" / "jsspeccy"
    if emu.exists():
        sys.path.insert(0, str(ROOT))
        import build_html
        build_html.build(emu, destino, SALIDA / "johnny-chispas-pixel.html")
    else:
        print("Sin JSSpeccy en ../johnny-chispas/emu: no se genera HTML")

if __name__ == "__main__":
    main()
