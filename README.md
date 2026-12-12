# Johnny Chispas — versión píxel a píxel en código máquina Z80

Evolución de la conversión a ensamblador Z80 del juego de plataformas
en BASIC de **Esteban Porqueras (Petabyte Soft, 2008)** para ZX
Spectrum 48K. La versión CM fiel (`../johnny-chispas-cm/`) se mueve
carácter a carácter como el BASIC; esta se mueve **píxel a píxel**.

## Entregables

- `johnny-chispas-pixel.tap` — cinta cargable en Spectrum 48K o
  emulador (cargador BASIC mínimo de sjasmplus + código máquina).
- `johnny-chispas-pixel.html` — jugable en navegador/móvil
  (JSSpeccy 3 embebido con el TAP; abrir en Chrome, pulsar JUGAR).
- `src/johnny.asm` — fuente Z80 comentado en español.
- `src/datos.inc` — datos generados (glifos, tilemaps, parámetros).
- `datos/generar_datos.py` — extrae gráficos/pantallas del original.
- `referencia/` — BASIC y TAP originales de Esteban.
- `verify.mjs` — verificación en JSSpeccy/Chrome headless
  (requiere `puppeteer-core` y Chrome headless en `/tmp/browsers`).

## Controles

- **O** izquierda, **P** derecha, **Q** saltar.
- En el título, cualquier tecla empieza; **1-9** empiezan en esa
  pantalla (extra de la conversión, para practicar).
- **T** en el título: modo test invencible ON/OFF.

## Cómo compilar

```sh
python3 build.py
```

Requiere sjasmplus en `tools/sjasmplus` o en el PATH. El HTML
requiere JSSpeccy en `../johnny-chispas/emu`.

## Arquitectura píxel a píxel

- Código y datos en **32768..55174** (22407 bytes), entrada 32768.
- Tick de juego cada **2 frames** (25 ticks/s, sincronizado con
  HALT/IM1). Lógica de celda de enemigos y temperatura cada 3 ticks
  (6 frames), como en la versión CM fiel.
- Johnny: posición `jpx/jpy` en píxeles, 3 px/tick horizontal de
  1 en 1 con colisión AABB (x+1..x+14, y+1..y+15) contra tiles
  sólidos INK 2; salto con velocidad vertical `vy` inicial -5
  px/tick y gravedad +1 cada 2 ticks (máx. caída 6), movimiento
  vertical de 1 en 1 con resolución de suelo/techo. Animación de
  piernas cada 3 ticks de movimiento.
- Sprite 16x16 XOR desplazado por píxel (`dibujar_sprite_pixel`):
  cada línea del glifo se reparte entre dos bytes de pantalla según
  `x & 7`; atributos de las celdas cubiertas en INK 6. El fondo se
  restaura redibujando las celdas del tilemap que ocupaba la
  posición anterior; Johnny se redibuja justo tras borrar su zona
  para minimizar parpadeo.
- Enemigos 1 (patrulla), 2 (caída), 4 (cloaca) y 5 (oficina):
  posición píxel que persigue su celda lógica a máx. 3 px/tick, con
  colisión AABB píxel contra Johnny. Explosión, láser e interruptor
  siguen por celdas como en el original.
- Bombillas INK 1 sobre la cabeza, puerta por solape píxel,
  temperatura, HUD, vidas, muerte, fin de juego y final como en la
  versión CM. Las 9 pantallas y gráficos son los originales.

## Diferencias y limitaciones

- La bombilla recogida queda encendida en amarillo brillante
  (INK 6 BRIGHT) y suma una sola vez; de vez en cuando una
  encendida parpadea como con un falso contacto.
- Sin máscara: sprite XOR (OVER 1) sobre el fondo, como el BASIC;
  al cruzar tiles puede verse el fondo a través del sprite.
- Colisión con inset de 1-2 px: Johnny puede solapar visualmente
  1-2 px un tile sólido.
- Pitidos aproximados con BEEPER de la ROM; teclas 1-9 extra.
- No verificado en juego guionizado: completar una pantalla saliendo
  por la puerta, final, game over tras 5 vidas, ni muerte/respawn
  en esta versión píxel (la lógica viene de la CM verificada).
- No probado en el móvil físico de Esteban, solo Chrome headless.

## Verificación (11-12-2026)

JSSpeccy/Chrome headless, entradas guionizadas, centroide de los
píxeles amarillos de Johnny en el canvas 320x240:

- Título y pantalla 0 (El Vestuario) correctos.
- Manteniendo P, centroide x: 47,7 → 50,7 → 56,0 → 62,8 → 68,7 →
  74,8 (posiciones intermedias no alineadas a carácter).
- Salto Q+P: centroide y 152,2 (suelo) → 140,9 (aire) → 152,2
  (aterrizaje); bombilla recogida, contador 0→1 en la captura.
- O hasta la pared izquierda: Johnny se detiene en el borde.
- Arranque directo en pantalla 9 con tecla 9.

## Corrección 11-12-2026 (bloques gráficos, gota, scroll, modo test)

- Vagones, agua de la cloaca y máquina de climatización mal
  dibujados: en el BASIC son caracteres de bloque (`\::`, `\: `,
  `\ :`, códigos 128-143 de la ROM), pero `generar_datos.py` los
  decodificaba como `:`/espacio y tomaba el glifo de la zona UDG.
  Ahora se decodifican como bloques y el glifo se sintetiza por
  cuadrantes, como hace la ROM.
- Gota (enemigo 2): al tocar suelo salpica con el glifo `\r`
  durante 2 pasos con pitido, como la rutina 2610 del BASIC,
  antes de volver arriba.
- Scroll del título: de 12,5 a ~5 caracteres/s (1 carácter cada
  10 frames), ritmo legible parecido al original.
- **Modo test invencible**: tecla **T** en el título alterna
  `T:TEST ON/OFF` (visible bajo el rótulo). En modo test nada
  mata: enemigos, explosión, láser, agua y caídas no quitan
  vidas y el termómetro se reinicia al llegar al máximo. Se
  puede recorrer todo y salir por la puerta; 1-9 sigue valiendo
  para empezar en cualquier pantalla.
- Verificado en JSSpeccy/Chrome headless (`verify2.mjs`):
  capturas de vagones/cloaca/clima correctas, salpicadura
  detectada en pantalla 0, scroll ~12 caracteres en 2 s y, en
  modo test, Johnny atraviesa al enemigo 1 sin perder vidas.

## Botón táctil TEST (11-12-2026)

- El HTML jugable añade una segunda fila de botones táctiles bajo
  O/Q/P: **TEST** (verde, envía la tecla T) y **1-9** (empezar en
  esa pantalla), para poder activar el modo test invencible en el
  móvil sin teclado físico. La página indica que TEST se pulsa en
  la pantalla de título.
- Verificado en Chrome headless con vista móvil (390×844) y toque
  guionizado sobre el botón TEST: aparece `T:TEST ON` en el título
  (capturas `johnny-chispas-*-boton-test.png` y
  `johnny-chispas-*-movil-test.png`); toque en el botón 9 arranca
  en la pantalla 9, El Cuarto de Clima.

## Tecla/botón REINICIAR (11-12-2026)

- Tecla **R** durante la partida: vuelve a la pantalla de
  inicio/título. Al empezar de nuevo desde el título se reinician
  vidas (5), puntos, pantalla y temperatura. El modo TEST se
  **conserva** tal como estaba (ON/OFF visible en el título), para
  poder seguir probando sin reactivarlo. En fin de juego y final,
  cualquier tecla ya volvía al título.
- El HTML jugable añade botón táctil **REINICIAR** (naranja, envía
  la tecla R) junto a TEST y 1-9, con texto de ayuda actualizado.
- Verificado en Chrome headless vista móvil 390×844 con toques
  guionizados (`verify_reiniciar.mjs`): TEST ON en el título,
  partida en El Vestuario, toque en REINICIAR y vuelta al título
  con `T:TEST ON` conservado, y empezar de nuevo jugando, en las
  versiones píxel y CM (capturas
  `johnny-chispas-*-reiniciar-*.png` y
  `johnny-chispas-*-movil-reiniciar.png`).

Corrección 11-12-2026: rayos de armarios intermitentes y que
desaparecen al acabar su ciclo, bombillas sin fondo magenta,
termómetro 3 veces más lento, botones 1-9 completos en móvil y
salpicadura de la gota bien visible al tocar el suelo.

## Ruedas, gota animada y melodías (11-12-2026)

- **Ruedas de los trenes**: el bogie original se veía como una
  mancha verde; ahora cada bogie se dibuja con bastidor, suspensión
  y dos ruedas redondas con radios y buje, en el mismo verde y
  ocupando las mismas celdas (pantallas 2-4 de la Nave).
- **Gota con más animación**: cayendo alterna gota normal y
  estirada, junto al suelo se aplana y al salpicar pasa por tres
  frames (corona original, salpicadura expandiéndose y charco),
  sin matar mientras salpica.
- **Dos melodías originales** con el beeper, en bucle y por rodajas
  cortas que ocupan el tiempo de espera de cada bucle, sin bloquear
  el scroll ni ralentizar el juego:
  - Título: tema alegre en Do mayor, 8 compases de 4/4, corchea
    de 200 ms (~150 bpm), estilo chiptune presentativo. No es la
    de Manic Miner ni Jet Set Willy ni ninguna melodía conocida;
    está compuesta para Johnny Chispas.
  - Partida: melodía distinta, más llevadera, en La menor con
    notas largas (negra de 480 ms), bucle de 8 compases. Al pasar
    de pantalla o morir sigue donde iba; al volver al título
    cambia a la del título y viceversa.
- **ENTER** activa/desactiva la música en el título y durante la
  partida (botón táctil **MÚSICA** en el HTML móvil, junto a TEST y
  REINICIAR). Indicador `ENTER:MUSICA ON/OFF` en el título y
  `MUSICA ON/OFF` breve en partida. Por defecto **ON** al arrancar
  (en el HTML suena tras pulsar JUGAR, por la política de audio
  del navegador); reiniciar con **R** conserva el estado elegido.
  Los pitidos de bombilla, puerta y salpicadura se siguen oyendo
  aunque la música esté desactivada.

## Gota, ruedas originales y aviso de termómetro (11-12-2026)

- **Gota con forma de gota** al caer (punta arriba, cuerpo
  redondeado, brillo), alternando normal/estirada y aplanada
  junto al suelo. Al tocar el suelo salpica en **varias
  gotitas con 4 frames** de 24x8 (corona, gotitas salen,
  gotitas caen lejos y charco), sin matar mientras salpica.
- **Ruedas del tren como el original en BASIC**: revertido el
  bogie redibujado; vuelve el dibujo original
  (`"9; =?"` / `":#201@"`, charset 248, INK 4).
- **Música sin cambios**: las dos melodías y el toggle
  ENTER/botón MÚSICA quedan como estaban (Esteban: perfecta).
- **Aviso de termómetro**: desde J>=17 (máximo >20) doble
  pitido agudo intermitente, cada vez más seguido al acercarse
  (J=17 cada 16 pasos, 18 cada 10, 19 cada 6, 20 cada 3) y
  termómetro en FLASH. Es un efecto: suena aunque la música
  esté OFF; ENTER solo controla las melodías.
- Verificado con `verify5.mjs` (Chrome headless móvil 390x844,
  píxel y CM): toggle música título ON/OFF, vagones con bogies
  originales, gota cayendo estrecha (ancho 6) y salpicadura
  ancha de gotitas (ancho 20-24, varias fases), termómetro
  frío sin sonido con música OFF (0 muestras) y aviso cerca
  del máximo (977 muestras no nulas en 5 s en Los Contadores).

## Gota como la original y gotitas pequeñas (11-12-2026)

- La gota cayendo vuelve a la forma **original del juego**: el
  UDG `\q` exacto del bloque CODE (bytes 8,24,24,60,60,60,60,24;
  punta arriba y cuerpo estrecho de 4 px). La variante estirada
  conserva esa silueta con la punta un píxel más larga, y junto
  al suelo se aplana ligeramente antes del impacto.
- Al tocar el suelo se hacen **gotitas más pequeñas** en 4
  frames de 24x8 derivados de los píxeles sueltos del UDG `\r`
  original: impacto, gotitas que salen, gotitas que caen y
  charco, sin matar mientras salpica.
- Música, ruedas originales y aviso de termómetro sin tocar.
- Verificado con `verify6.mjs` (JSSpeccy/Chrome headless móvil
  390x844, píxel y CM): gota cayendo de 4 px de ancho como el
  original, 3 frames de salpicadura distintos capturados en
  juego (ancho máx. 22 px), música ON/OFF intacta y aviso de
  termómetro intacto (frío 0 muestras, casi al máximo 977/5 s).
  Zoom comparativo en
  `johnny-chispas-pixel-gota-original-vs-nueva.png`
  (`zoom_gota.py`).

## Nota audio móvil y salpicadura

Al pulsar ▶ JUGAR se desbloquea el audio (indicador 🔊 bajo la
pantalla); si se abre dentro del navegador de WhatsApp y sigue
🔇, abrir en Chrome y tocar cualquier botón. La salpicadura de
la gota dura 12 pasos: 4 frames de gotitas bien visibles.

## Salpicadura de puntos (11-12-2026)

Al tocar el suelo la gota salpica solo en unos puntos pequeños
dispersos, como los píxeles sueltos del `\r` original: 4 frames
(impacto, puntos salen, puntos caen separados, charco de
puntos), sin bloques gruesos. Verificado con `verify8.mjs` en
JSSpeccy móvil: 4 frames en juego con 10-11 puntos por frame y
música audible tras pulsar JUGAR.

## Flecha de salida con punta y cucaracha original

Al completar las bombillas de una pantalla se abre la puerta y
aparece junto a ella una flecha amarilla oscilante, con astil y
punta triangular apuntando a la puerta, que indica la salida.
La cucaracha es la original del BASIC, sin animar, con los UDG
\m\n / \p\o según el sentido de patrulla.

## Rótulo del título 2026 (12-12-2026)

El texto desplazable del título es el aprobado por Esteban:
«©2008 PETABYTE SOFTWARE - ©2026 VERSION EN CODIGO MAQUINA -
AYUDA A JOHNNY CHISPAS A SUSTITUIR TODAS LAS BOMBILLAS FUNDIDAS
E INTENTA LLEGAR AL CUARTO DE MAQUINAS PARA REPARAR EL SISTEMA
DE CLIMATIZACION... SORTEA LOS ENEMIGOS Y VIGILA LA
TEMPERATURA... - MUSICA ENTER - PULSE UNA TECLA PARA COMENZAR...»
En Spectrum © es el código 127 (\* en el BASIC) y el separador
es " - ", compatible con la fuente del juego. Sin mención al
modo test en el texto; la tecla T y el botón TEST siguen igual.

En el título no sale «T:TEST OFF» por defecto: el mensaje solo
aparece al pulsar T/botón TEST (ON visible mientras está
activo; OFF breve ~2 s al apagarlo). El modo atracción muestra
cada pantalla ~4 s reales, contando frames de interrupción
(antes ~2,5 s medidos contando rodajas de melodía).

## 5 vidas, HUD a 0 y rayos con más ventana segura (12-12-2026)

- Esteban pidió 5 vidas en vez de 3, que al acabarse el juego
  las vidas aparezcan en cero y que los rayos de los cuadros
  eléctricos estén ~0,5 s más apagados para poder pasar.
- Inicio y reinicio (tecla R / botones 1-9) con 5 vidas. Al
  perder la última, se redibujan los marcadores antes del fin
  de juego: el HUD muestra 0 junto a FIN DE JUEGO (antes se
  quedaba en 1 porque nadie redibujaba el dígito).
- Cuadros eléctricos (tipo_v 0): ce3/ce3m +4 pasos de enemigo
  en generar_datos.py. Cada paso son 6 frames (120 ms), así
  que la ventana apagada/segura pasa de 7 a 11 pasos
  (~0,84 s a ~1,32 s, +0,48 s); la fase de peligro (4 pasos)
  no cambia. Enemigo 5 y láser no se tocan.
- Verificado verify14.mjs (JSSpeccy móvil 390x844, píxel y
  CM): HUD inicial 5, cinco muertes seguidas con firmas de
  dígito 5/4/3/2/1/0 distintas y FIN DE JUEGO con 0;
  hueco sin rayos medido en Los Contadores 1,79 s píxel /
  1,66 s CM (incluye parpadeo; periodo de ciclo ~1,7-1,9 s);
  música del título ~34.000 muestras no nulas en 2 s.
  Capturas vidas-5, game-over-vidas-0 y rayos-cuadro.

## Bombillas encendidas con falso contacto (12-12-2026)

- Esteban pidió que las bombillas no desaparezcan al recogerlas,
  sino que se enciendan, y que alguna encendida parpadee de vez
  en cuando.
- Al recogerla, la bombilla fundida (azul INK 1) queda en
  pantalla encendida en amarillo brillante (INK 6 BRIGHT) y
  suma una sola vez: la detección exige INK 1, así que pasar
  de nuevo no vuelve a sumar. Puerta y flecha al completar,
  igual que antes.
- Cada ~3-5 s una bombilla encendida elegida al azar parpadea
  unas veces (se apaga y enciende, falso contacto); solo cambia
  su atributo, sin afectar a puntos, puerta ni colisiones.
- Al morir, cambiar de pantalla o reiniciar, la pantalla se
  recarga como antes: bombillas fundidas y puntos a cero.

- Verificado verify15.mjs (JSSpeccy móvil 390x844, píxel y CM):
  bombilla (13,6) azul 34 píxeles antes y amarilla 34 tras
  recoger, puntos suma y al pasar de nuevo no vuelve a sumar;
  parpadeo detectado (amarillo 34 a 0 y reencendida) en
  5,6 s píxel y 1,2 s CM de observación; con build temporal
  bl=1 la flecha amarilla junto a la puerta da 42 píxeles;
  música del título ~33.700-34.100 muestras no nulas en 2 s.
  Capturas bombilla-encendida, bombilla-parpadeo y
  bombilla-encendida-puerta.
