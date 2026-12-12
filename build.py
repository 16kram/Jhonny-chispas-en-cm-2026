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
    lineas=[
        (1,b"\xfe"+numero_basic(32767)+b"\r"),
        (10,b"\xf0\"\"\xb0\r"),
        (20,b"\xfa\xc1"+numero_basic(32768)+b"\r"),
    ]
    prog=b""
    for num,linea in lineas:
        prog+=struct.pack(">HH",num,len(linea))+linea
    return prog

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
    # El TAP lo genera sjasmplus (directiva SAVETAP en johnny.asm):
    # cargador BASIC mínimo + bloque de código máquina.
    tap = (ROOT / "johnny-chispas-pixel.tap").read_bytes()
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
