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
- En el título, cualquier tecla empieza; **CAPS SHIFT+1-9** empiezan en esa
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
- Sprites con máscara desplazados por píxel
  (`dibujar_sprite_pixel_masc`): Johnny, cucaracha (original, sin
  animar), gota al caer, enemigos 4 y 5 y láser se dibujan
  sólidos, pantalla=(pantalla AND NOT máscara) OR sprite, con
  máscara de silueta rellena por fila generada desde los UDGs.
  El fondo no se ve a través del muñeco. Orden anti-parpadeo:
  se dibuja la posición nueva antes de borrar la vieja y se
  redibuja al final del tick (Johnny encima de los enemigos);
  si Johnny no se mueve ni cambia de frame no se borra. La
  salpicadura de puntos y la explosión de los cuadros siguen en
  XOR (parpadeo buscado en los rayos).
- Enemigos 1 (patrulla), 2 (caída), 4 (cloaca) y 5 (oficina):
  posición píxel que persigue su celda lógica a máx. 3 px/tick, con
  colisión AABB píxel contra Johnny. Explosión, láser e interruptor
  siguen por celdas como en el original.
- Bombillas INK 1 sobre la cabeza, puerta por solape píxel,
  temperatura, HUD, vidas, muerte, fin de juego y final como en la
  versión CM. Las 9 pantallas y gráficos son los originales.

## Sincronismo con el barrido

El redibujo de sprites se concentra justo tras la interrupción
de frame (HALT), con el haz en el borde superior, y los sprites
con máscara van pre-desplazados para los 8 desplazamientos
horizontales (`dibujar_sprite_ps`), así el borrado/redibujo cabe
antes de que el haz llegue a la zona de juego y no parpadean al
moverse.

## Diferencias y limitaciones

- La bombilla recogida queda encendida en amarillo brillante
  (INK 6 BRIGHT) y suma una sola vez; al encenderse parpadea
  tres veces y luego queda fija.
- Con máscara el sprite es sólido; Johnny no pinta atributos y
  el fondo vacío lleva INK 6, así que no tiñe paredes/objetos,
  aunque la parte que comparta celda con ellos toma su color.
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
  termómetro alternando rojo/amarillo sin FLASH. Es un efecto: suena aunque la música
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

## Máscaras anti-parpadeo (12-12-2026)

- Esteban: el muñeco parpadeaba mucho con XOR; después pidió lo
  mismo para la cucaracha y los demás enemigos.
- Máscaras de silueta generadas en `datos/generar_datos.py`
  (relleno entre primer y último píxel de cada fila) para los 4
  frames de Johnny, cucaracha original sin animar, gota al caer,
  enemigos 4 y 5 y láser. Salpicadura de puntos y explosión en
  XOR como antes.
- Orden: posición nueva dibujada antes de borrar la vieja,
  redibujo final tras enemigos, Johnny encima; sin borrado si
  Johnny está quieto en el mismo frame.
- Verificado verify16.mjs (Johnny: inicio n=62 amarillo, quieto
  estable, P mueve, O vuelve sin restos, música ~33.700
  muestras/2 s) y verify17.mjs (pantallas 0, contadores, oficina
  y clima en modo test: Johnny amarillo presente, cucaracha
  magenta, enemigo 5 verde, láser verde, música OK). Capturas
  mascara-inicio/derecha/izquierda/zoom y mascara-pant0/
  contadores/oficina/clima.

## Bogies corregidos al original (12-12-2026)

- Esteban detectó que las ruedas diferían de su captura original.
  Causa: en el BASIC el bogie es `"9;=?"/":\#201\@"`; el byte
  201 es el token `<>`, que la ROM imprime como dos celdas
  (`<` y `>` con charset 248, la W/muelle central). El generador
  lo trataba como un solo glifo y el bogie salía estrecho y
  desplazado. Corregido en `datos/generar_datos.py`: `\#201`
  se expande a `<`+`>`. Bogie resultante: cuna verde con W
  central, idéntico a la captura original.

## Título píxel a píxel y CAPS SHIFT (12-12-2026)

- Rótulo desplazable píxel a píxel (1 px por vuelta de ~20 ms,
  ~45 px/s), mismo texto y rayos a ambos lados.
- Sin indicador fijo de música en título ni en modo atracción:
  al pulsar ENTER/botón MÚSICA sale `MUSICA ON/OFF` unos 2 s y
  desaparece; ENTER también alterna la música en atracción sin
  salir al título.
- Test y pantallas con CAPS SHIFT: CAPS SHIFT+T = test ON/OFF,
  CAPS SHIFT+1-9 = empezar en esa pantalla. T o dígitos solos
  empiezan la partida como tecla normal. Botones táctiles TEST
  y 1-9 equivalen a CAPS SHIFT+tecla.
- Verificado con `verify19.mjs` en JSSpeccy móvil (píxel y CM).

## Música OFF en atracción (12-12-2026)

- Corregido: con la música en OFF, las pantallas de muestra
  (modo atracción) ya no suenan. Causa: `musica_espera_atract`
  en OFF hacía HALT y caía en la rodaja de melodía (faltaba
  RET); el pitido al mostrar cada pantalla también sonaba.
- Verificado con `verify20.mjs` (audio medido, píxel y CM):
  atracción OFF = 0 muestras en 5 s, cruzando cambio de
  pantalla; ON vuelve a sonar; mensaje breve sin indicador fijo.

## Atracción 2,5 s, texto inferior, termómetro y rótulo (12-12-2026)

- Modo atracción: 62 vueltas, ~2,5 s reales por pantalla
  (antes 100, ~4 s), con «PULSE UNA TECLA PARA COMENZAR» abajo
  en fila 21, INK 6.
- Termómetro ~1,5x más rápido (incremento A*256/2, antes /3):
  pantalla 0 (A=0,1) ~61 s -> ~42 s al máximo; Los Contadores
  (A=0,3) ~21 s -> ~15 s.
- Rótulo: «...TEMPERATURA... - MUSICA ON/OFF PULSA ENTER -
  PULSE UNA TECLA PARA COMENZAR...» (363 caracteres).
- Verificación `verify21.mjs`: atracción 2,48-2,65 s/pantalla,
  texto inferior visible, termómetro +4 px en 10 s en pantalla
  0, música ON suena y OFF silencio en atracción.

## Bombilla parpadea al encenderse y termómetro de color (12-12-2026)

- Esteban: en vez de parpadeo ocasional de las encendidas, al
  tocar una bombilla y encenderse parpadea unas tres veces y
  luego queda fija amarilla. Cola de hasta 4 huecos
  (`bomb_parp_slots`): recoger otra mientras una parpadea no la
  interrumpe ni bloquea el juego; suma una sola vez y puerta/
  flecha al completar igual que antes.
- Termómetro cerca del máximo (J>=17): todo él (4 celdas del
  HUD y columna) alterna rojo <-> amarillo brillante cambiando
  atributos, sin FLASH; aviso sonoro como antes.
- Verificado `verify22.mjs` (JSSpeccy móvil 390x844, píxel y
  CM): bombilla (13,6) 3 apagados y 3 reencendidos medidos con
  rAF (1000 ms píxel, 733 ms CM), queda fija 34 píxeles
  amarillos, sin parpadeo ocasional en 7 s (mín=máx=34),
  puntos suma una vez, flecha bl=1 42 píxeles; termómetro en
  Los Contadores alterna rojo/amarillo (4 cambios medidos).
  Capturas bombilla-parpadea-on/off, bombilla-fija,
  termometro-amarillo y termometro-parpadeo en your_files.
- No subido a GitHub en esta ronda.

## Rayo verde pantalla 9 (12-12-2026)

- La última celda del láser del Cuarto de Clima salía en
  puntos junto a la esfera derecha: reusaba datos
  pre-desplazados de 2 celdas con ancho 1. Ahora usa
  variantes de 1 celda (`spr_peligro_a1/b1_ps`) y el rayo
  es continuo entre esferas como el original
  "lnlnlnlnl"/"momomomom". Verificado con `verify23.mjs`.

## Tempo atracción, gota fuera de partida, jingle y fin (12-12-2026)

- Atracción: la vuelta duraba 40 ms (rodaja 20 ms + HALT del
  bucle) con avance de 20 ms, melodía a mitad de tempo que en
  el título. Ahora rodaja de 40 ms sin HALT extra con música y
  avance rotativo medio 3,2/vuelta (3,3,3,3,4), porque la
  vuelta del título dura ~25 ms con avance 2: corchea medida
  250 ms en título y 250 ms en atracción. Pantallas de muestra
  ~2,5-2,7 s, texto PULSE UNA TECLA intacto, OFF en silencio.
- Sin sonido de gota fuera de partida: el `pitido_corto` de la
  salpicadura era el mismo que sonaba al cambiar de pantalla
  en atracción y al alternar el test en el título; retirados
  esos dos. Título/atracción: solo melodía si ON, silencio si
  OFF. La gota sigue sonando en partida (efecto, también con
  música OFF).
- Jingle original muy corto de comienzo (~0,75 s, C5-E5-G5-C6
  ascendente) al empezar la partida desde el título, solo si
  música ON; una tecla lo corta y entra la melodía de partida.
  No suena al morir ni al cambiar de pantalla.
- Melodía original corta de fin de juego (E5-D5-C5-B4-A4
  descendente) en la pantalla FIN DE JUEGO si música ON, en
  bucle hasta pulsar tecla o agotar el tiempo; OFF silencio,
  sin gota. Una tecla vuelve al título.
- Verificado `verify24.mjs` (JSSpeccy móvil 390x844, píxel y
  CM; atracción/fin con builds temporales en /tmp/jc24, scroll
  acortado y 1 vida): corchea 250=250 ms, atracción OFF 0,
  jingle ON con C6 medido y OFF sin melodía, gota en partida
  OFF ~1097 muestras/6 s, FIN detectado con melodía ON
  (~50k muestras/3 s) y OFF 0, retorno al título con tecla.
  Un intervalo de atracción salió 4,58 s en una pasada
  (mediana 2,69 s; resto de intervalos 2,6-2,9 s).
- No subido a GitHub en esta ronda.


## Sin jingles (12-12-2026)

- Retirados el jingle de comienzo y la melodía de fin de juego a petición de Esteban: comienzo y fin vuelven al comportamiento anterior.
- Se mantienen tempo de atracción igual al título, sin sonido de gota en menú/muestra/fin y música OFF en silencio.
- Causa de la corrupción de la captura: el binario con jingles acababa a ~16 bytes de la pila en 0xFF00 y las llamadas/interrupciones pisaban `mapa_ram`. Pila movida a 32768, en RAM libre bajo el código.

## Johnny sin halo de atributo (12-12-2026)

- Esteban: Johnny manchaba de amarillo las paredes, como si
  tuviera espacios a los lados, arriba y abajo. Causa:
  `dsp_atributos` pintaba el atributo de toda la caja del
  sprite (2x2 celdas, más fila/columna extra si no estaba
  alineado), aunque esas celdas no tuvieran píxeles suyos.
- Nueva `dsp_atributos_ps` para sprites pre-desplazados:
  recorre las líneas de cada fila de celdas acumulando la
  ocupación de la máscara por columna y solo pinta el atributo
  en celdas con píxeles de la máscara en esa posición exacta.
  Vale para Johnny y para los enemigos pre-desplazados
  (cucaracha, gota, enemigos 4/5 y láser). El fondo se sigue
  restaurando al borrar la zona vieja. En una celda compartida
  con pared el choque de atributo del Spectrum es inevitable,
  pero ya no hay halo en celdas vacías alrededor.
- Verificado `verify26.mjs` (JSSpeccy móvil 390x844, toque real
  en JUGAR, comparando con el HTML anterior): tras moverse a
  la derecha el componente amarillo es de 62 píxeles (Johnny
  exacto) frente a 81 antes con fondo teñido fusionado;
  salto, aterrizaje, vuelta a la izquierda sin restos y
  música del título OK. Capturas atributo-antes/despues,
  atributo-despues-pared y atributo-antes-despues-zoom.
- Binario 32.649 bytes (32768..65416); TAP 32.905 bytes.
  No subido a GitHub en esta ronda.

## Johnny no mancha las paredes (12-12-2026)

- Esteban seguía viendo píxeles de pared amarillos en las celdas
  compartidas con Johnny. Solución clásica de Spectrum: Johnny
  ya no pinta atributos al dibujarse
  (`dibujar_sprite_ps_sin_attr`). El generador prepara las celdas
  realmente vacías del mapa con INK 6/PAPER 0 invisible, así
  Johnny se ve amarillo sobre el fondo; las paredes conservan
  INK 2 y ningún píxel suyo se vuelve amarillo. Se conservan las
  paredes invisibles INK 2 y las celdas con PAPER de color
  (vagones); la puerta abierta queda como fondo vacío INK 6.
- Compromiso visual inevitable: la parte de Johnny que comparta
  celda con una pared u objeto toma el color de esa celda (rojo
  junto a ladrillos), porque el atributo sigue siendo por celda.
- Los enemigos, la salpicadura, la explosión, la flecha y la
  animación de muerte solo pintan atributo en celdas de fondo
  vacío (`celda_fondo_vacio`), así tampoco tiñen paredes/objetos.
- Binario 32.725 bytes (32768..65492); TAP 32.905 bytes.
- Verificado `verify27.mjs` (JSSpeccy móvil 390x844, toque real
  en JUGAR): pegado a la pared izquierda de El Vestuario, 0
  píxeles amarillos en la columna de pared y 137 píxeles rojos
  de ladrillo; Johnny amarillo sobre el fondo (62 píxeles al
  inicio y en Nave, Cloaca, Oficina y Clima), movimiento, salto,
  aterrizaje sin restos y música del título OK. Capturas
  pared-sin-mancha(-zoom) y sin-mancha-nave/cloaca/oficina/clima.
- No subido a GitHub en esta ronda.

## Flecha/rayos y velocidad música (12-12-2026)

- Corregida la regresión que ocultaba la flecha de salida y los
  rayos de los armarios tras el cambio de atributos sin mancha
  (HL pisado en `dibujar_sprite_comun`).
- Misma velocidad de juego con música ON y OFF: rodaja de
  melodía de partida de 10 ms con avance de 40 ms/tick
  (ON ~71 px/s, OFF ~73 px/s medidos; antes ~56 frente a ~74).
- Verificado con `verify28.mjs` (flecha 42 píxeles, rayos
  verdes 60 on/0 off, rayo de clima continuo, pared sin mancha)
  y `verify29.mjs` (velocidad ON≈OFF, melodía sonando).

## Tempo de partida anclado a la interrupción de vídeo (12-12-2026)

- Esteban: pantalla 1 perfecta, pantalla 2 la música más
  rápida y en otras a veces acelera/ralentiza; sugirió usar la
  interrupción de vídeo para ajustar el sonido. Reproducido:
  nota de 480 ms en pantallas 1/3, 240 ms en 2/5 (tick de
  1 frame, música al doble) y mixto en la 9. Causa: avance
  fijo de 40 ms/tick con tick de 1, 2 o 3 frames según la
  carga de cada pantalla.
- Ahora la rodaja de partida no avanza la nota: tras el HALT
  de `paso_juego`, `musica_avanzar_frames` avanza 2 unidades
  de 10 ms por frame real transcurrido según FRAMES (23672,
  interrupción IM1 de 50 Hz). HALT de alineación antes de la
  rodaja para que el BEEPER (DI) no se coma el pulso; tick
  nominal de 2 frames como en OFF. Pitidos largos de partida
  (gota, bombilla, alarma) compensan los pulsos perdidos.
- Para caber en 64K se retiraron código muerto
  (`suelo_libre`, entrada `dibujar_sprite_pixel_masc`,
  `laser_masc`) y textos duplicados. Binario 32.752 bytes
  (32768..65519); TAP 32.905 bytes.
- Verificado `verify30.mjs`: mediana de nota 440-480 ms en
  pantallas 1, 2, 3, 5 y 9, quieto y moviéndose (antes
  240-480); título a su tempo. `verify29.mjs`: velocidad
  ON = OFF = 73,1 px/s en pantalla 1. Atracción (build
  temporal scroll corto): corchea ~300 ms como el título y
  OFF en silencio. `verify28.mjs`: flecha, rayos y pared sin
  mancha intactos.
- No subido a GitHub en esta ronda.

## Gota pegada al tubo y enganche azul (12-12-2026)

- Pantalla 8 para el jugador (índice 7, La Oficina): el tubo
  magenta ocupa las filas 1-2 de la columna 6, pero la gota
  nacía/reaparecía en la fila 4 (k=uk=4 en el BASIC), con una
  fila vacía entre tubo y gota, como en la captura de Esteban.
  Ahora nace en la fila 3, pegada al tubo (`params[7]` en el
  generador); caída, salpicadura en la fila 8 y peligro no
  cambian. Las otras gotas activas ya nacían pegadas a su
  soporte: pantalla 1 (índice 0) bajo la plataforma de la
  fila 5 y pantalla 3 (índice 2) bajo el tubo de las filas 2-3.
- Pantalla 5 para el jugador (índice 4): el enganche del vagón
  (fila 14, columna 10) salía rojo (INK 2 en el BASIC). Ahora
  va en azul INK 1 BRIGHT; `es_pared` lo reconoce por glifo +
  atributo y lo sigue tratando como pared, sin cambiar la
  colisión ni convertir en pared el agua azul de otras
  pantallas.
- Binario 32.765 bytes (32768..65532, margen 3 bytes);
  TAP 32.905 bytes.
- Verificado `verify31.mjs` (JSSpeccy móvil 390x844, toque real
  en JUGAR): tubo hasta y=23 y gota con minY=24 al nacer y al
  reaparecer tras salpicar, caída y salpicadura en la fila 8;
  enganche con 32 píxeles azules y 0 rojos. Capturas
  gota-tubo-nace/cae/splash, gota-tubo-zoom y
  enganche-azul(-zoom).
- No subido a GitHub en esta ronda; enlace temporal pendiente
  de regenerar al entregar.

## Máquina de climatización sólida (12-12-2026)

- Pantalla 9 para el jugador (índice 8, El Cuarto de Clima):
  Esteban reportó que a veces Johnny se metía dentro de la
  máquina azul. Causa: en el BASIC la máquina (filas 10-16,
  columnas 26-31) se imprime con INK 1 BRIGHT y la colisión
  solo mira INK 2; los espacios invisibles INK 2 de la línea
  4875 dejan huecos laterales y, saltando desde la plataforma
  invisible de la fila 9, Johnny caía dentro por la derecha.
- Corrección solo de datos en el generador: el perímetro de la
  máquina pasa a glifo blanco con PAPER 1/INK 2 BRIGHT (0x4a).
  Se ve azul sólido igual, pero `es_pared` lo trata como pared
  sin gastar código. Los detalles interiores (rejillas de las
  filas 11, 13 y 15) quedan como el original. El agua azul de
  otras pantallas no se toca y sigue sin ser pared; rayo verde,
  interruptor (3,7) y salida (23,15) no cambian.
- Binario 32.766 bytes (32768..65533, margen 2 bytes);
  TAP 32.905 bytes.
- Verificado `verify33.mjs` (JSSpeccy móvil 390x844, toque real
  en JUGAR/TEST/9): la ruta que antes metía a Johnny dentro
  (suelo -> plataforma central -> fila 9 -> salto a la derecha)
  ahora lo deja encima de la máquina, y el salto contra el lado
  izquierdo desde el suelo lo deja junto a ella; azul de la
  máquina intacto (2.336 píxeles, sin silueta dentro) y rayo
  verde continuo (144 píxeles). Capturas maquina-solida y
  maquina-lado. BFS con la física y el mapa reales: interior
  de la máquina inalcanzable (18.296 estados), encima,
  interruptor y salida final alcanzables. La ruta guionizada
  del interruptor en navegador no se verificó (temporización
  frágil); su lógica no se tocó.
- No subido a GitHub en esta ronda; enlace temporal pendiente
  de regenerar al entregar.

## Máquina de climatización pegada, sin halo invisible (12-12-2026)

- Esteban: al montarse encima de la máquina Johnny quedaba
  flotando y desde el suelo no podía llegar a tocarla. Causa:
  los espacios invisibles INK 2 de la línea 4875 encima
  (fila 9, columnas 26-29) y a la izquierda (columna 25, filas
  10, 12 y 15) seguían haciendo de pared, y la caja de colisión
  x+1..x+14 era más ancha que la silueta visible de Johnny
  (x+3..x+12).
- Retirados esos topes invisibles junto a la máquina; el
  perímetro azul sólido sigue impidiendo entrar. Caja de
  colisión y detección de suelo alineadas a x+3..x+12, para
  que Johnny se pegue a paredes y máquina sin hueco de
  píxeles transparentes ni suelo invisible lateral.
- Para caber en 64K, `musica_on` se inicializa en datos
  (`db 1`) en vez de en el arranque. Binario 32.763 bytes
  (32768..65530, margen 5 bytes); TAP 32.905 bytes.
- Verificado `verify34.mjs` (JSSpeccy móvil 390x844, toque real
  en JUGAR/TEST/9): encima de la máquina pies maxY=79 frente a
  máquina y=80, hueco 0 px; en el suelo empujando contra el
  lado maxX=207 frente a máquina x=208, hueco 0 px; azul
  intacto (2.336 píxeles), sin silueta dentro y rayo verde
  continuo (144 píxeles). BFS con física y mapa reales:
  14.755 estados, encima alcanzable, interior inalcanzable y
  máximo en suelo x=195 (visible hasta 207). Capturas
  maquina-encima-pegado y maquina-lado-pegado.
- No subido a GitHub en esta ronda; enlace temporal pendiente
  de regenerar al entregar.

## Final pantalla 9: tocar la máquina en el suelo (12-12-2026)

- Esteban: «al tocar la maquina en el suelo es cuando se
  gana». El BASIC original sí exige un requisito previo: la
  línea 8170 activa el interruptor (b=1) en la celda (3,7) y
  la 8172 solo va al final (9000) si b=1 y Johnny llega a la
  celda (23,15), junto al tope invisible de la máquina.
- Causa del comportamiento anterior en píxel: había dos
  disparadores heredados de celdas, una caja en (184,120) de
  8x8 que podía ganar antes de tocar la máquina e incluso en
  el aire, y la celda (23,15) en `enemigo6`.
- Ahora hay un solo disparador, comprobado cada tick en
  `colisiones_enemigos_pixel`: interruptor activado, Johnny
  en el suelo (`en_suelo`, jpy=120) y pegado a la máquina
  (jpx>=195; visible hasta 207, máquina x=208). Encima de la
  máquina no gana y sin interruptor tampoco; el requisito
  del interruptor se conserva por fidelidad al original.
- Binario 32.743 bytes (32768..65510, margen 25 bytes);
  TAP 32.905 bytes.
- Verificado `verify35.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR/TEST/9, control por posición): sin
  interruptor, encima (maxY=79) y en suelo pegado
  (maxX=206/207, maxY=135) no gana y la máquina sigue
  intacta (2.336 píxeles azules); con interruptor activado
  (indicador qr verde, 54 píxeles) encima no gana, y al
  bajar y tocarla en el suelo sale el final original
  completo, con «AUMETAR» incluido. Capturas
  maquina-suelo-sin-interruptor, maquina-encima-no-gana y
  maquina-final. La verificación usa modo test para llegar;
  en partida normal el láser y el termómetro siguen
  matando igual.
- No subido a GitHub en esta ronda; enlace temporal pendiente
  de regenerar al entregar.

## Pantalla de carga y programa «Johnny» (12-12-2026)

- TAP clásico construido en `build.py`: programa BASIC
  **Johnny** con autoarranque en la línea 10
  (`CLEAR VAL "32767": LOAD ""SCREEN$: LOAD ""CODE:
  RANDOMIZE USR 32768`), bloque SCREEN$ con la pantalla de
  carga original sin pintar ni rellenar y copyright
  «(C)2008 - 2026 Esteban P.A.»
  (`datos/pantalla-carga-2026.scr`, generado por
  `datos/generar_carga_original_2026.py`) y bloque CODE con
  el juego en 32768. Las tres cabeceras TAP se llaman
  **Johnny**, así que al cargar la cinta el Spectrum anuncia
  el programa Johnny y muestra la pantalla mientras carga
  el código.
- TAP 39.768 bytes; binario 32.743 bytes sin cambios.
- Verificado `verify36.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR): 6 bloques con checksums OK, BASIC Johnny
  autoarranque, SCREEN$ 6912 en 16384 idéntico al .scr,
  CODE en 32768, pantalla de carga visible durante la carga
  (captura con «Bytes: Johnn…») y título del juego después.
  Capturas carga-tap y carga-titulo en your_files.
- No subido a GitHub en esta ronda.

## Mensaje de carga invisible (12-12-2026)

- El cargador BASIC **Johnny** empieza con `INK 7: PAPER 7`
  antes de `LOAD ""SCREEN$` y `LOAD ""CODE`. Como el fondo de
  la pantalla de carga original es blanco (PAPER 7), el mensaje
  «Bytes: Johnny» de la ROM se imprime blanco sobre blanco y no
  se ve sobre el dibujo, que queda intacto. Las tres cabeceras
  TAP siguen llamándose **Johnny**.
- TAP 39.786 bytes; binario del juego sin cambios (32.743).
- Verificado con `verify37.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR): estructura/checksums y nombres Johnny OK,
  pantalla de carga visible con 0 píxeles negros en la franja
  inferior del mensaje ROM y título del juego después.
  Capturas carga-sin-bytes y carga-sin-bytes-titulo.

## Mensaje de carga suprimido sin borrar la cucaracha (12-12-2026)

- Con INK 7 el mensaje «Bytes: Johnny» no se veía, pero la
  ROM lo imprimía igualmente y borraba parte de la cucaracha
  de la pantalla de carga, como reportó Esteban.
- El cargador BASIC **Johnny** usa ahora el truco clásico
  `POKE 23739,111` antes de `LOAD ""SCREEN$`/`LOAD ""CODE`
  (y `POKE 23739,244` para restaurar tras cargar): el mensaje
  de la ROM ni se imprime, así el dibujo queda intacto.
  Se mantiene `INK 7: PAPER 7` por seguridad.
- TAP 39.832 bytes; binario del juego sin cambios (32.743).
- Verificado con `verify38.mjs` (JSSpeccy móvil 390x844,
  toque real en JUGAR): estructura/nombres Johnny OK,
  pantalla de carga visible con la cucaracha completa
  (1.733 píxeles negros medidos en su zona, .scr=1.613),
  0 píxeles negros en la franja del mensaje y título
  después. Capturas carga-cucaracha y carga-cucaracha-titulo.
- No subido a GitHub en esta ronda.

## Salpicadura de la gota tipo Abu Simbel (12-12-2026)

- Esteban aprobó la imagen de frames y pidió probarla en el
  juego: la gota cayendo sigue siendo la original (`\q`
  estrecha, con variante estirada y aplanada junto al suelo) y
  la salpicadura de puntitos se sustituye por 4 frames cian de
  24x8 (dibujo propio, en `datos/generar_datos.py`): impacto
  aplastado y ensanchado, coronita de chorritos, gotitas
  separadas y charquito de línea ancha que desaparece.
- Sin cambios de lógica: salpica 12 pasos (4 frames x 3), no
  mata mientras salpica y suena el mismo `pitido_corto`.
- Binario 32.759 bytes (32768..65526, margen 9 bytes: los
  nuevos frames añaden glifos); TAP 39.848 bytes; HTML
  regenerado.
- Verificado con `verify39.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR/TEST/8): estructura TAP Johnny y SCREEN$
  intactos, pantalla de carga visible sin «Bytes: Johnny»,
  título después, gota cayendo estrecha y los 4 frames exactos
  capturados en la pantalla 8. Capturas gota-abu-cae,
  gota-abu-1-impacto, 2-coronita, 3-gotitas, 4-charquito y
  gota-abu-titulo en your_files.
- No subido a GitHub en esta ronda.

## Salpicadura estrecha de la gota (12-12-2026)

- Esteban pidió probar la salpicadura más estrecha: los 4
  frames tipo Abu Simbel pasan de 24x8 a 16x8 cian
  (`datos/generar_gota_estrecha.py`, arte en
  `datos/generar_datos.py`), dibujados en 2 celdas centradas
  sobre el punto de impacto (`src/johnny.asm`, dibujo y
  borrado de zona). Gota cayendo original intacta; lógica y
  sonido sin cambios (12 pasos, no mata salpicando).
- Binario 32.725 bytes (32768..65492, margen 43 bytes: 8
  glifos de salpicadura en vez de 12); TAP 39.814 bytes;
  HTML regenerado.
- Verificado con `verify40.mjs` (JSSpeccy móvil 390x844,
  toque real en JUGAR/TEST/8): estructura TAP Johnny y
  SCREEN$ intactos, pantalla de carga visible sin
  «Bytes: Johnny», título después, gota cayendo estrecha y
  los 4 frames exactos 16x8 en pantalla 8, sin cian fuera
  de los 16 px. Capturas gota-estrecha-cae,
  gota-estrecha-1-impacto, 2-coronita, 3-gotitas,
  4-charquito, gota-estrecha-zoom y gota-estrecha-titulo
  en your_files.
- No subido a GitHub en esta ronda.

## Salpicadura muy estrecha de la gota (13-12-2026)

- Esteban aprobó la salpicadura aún más estrecha: solo un poco
  más ancha que la gota, para que no sobresalga mucho del
  ladrillo. Los 4 frames tipo Abu Simbel pasan de 16x8 a arte
  12x8 cian con 10 px visibles como máximo por fila
  (`datos/generar_gota_muy_estrecha.py`, arte en
  `datos/generar_datos.py` con `arte12`), dibujados en 2 celdas
  centradas sobre el punto de impacto (`src/johnny.asm`,
  x = columna*8-2 en dibujo y borrado de zona). Gota cayendo
  original intacta; lógica y sonido sin cambios (12 pasos, no
  mata salpicando).
- Binario 32.725 bytes (32768..65492, margen 43 bytes, mismo
  tamaño que la versión de 16 px); TAP 39.814 bytes; HTML
  regenerado.
- Verificado con `verify41.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR/TEST/8): estructura TAP Johnny y SCREEN$
  intactos, pantalla de carga visible sin «Bytes: Johnny»,
  título después, gota cayendo estrecha y los 4 frames exactos
  12x8 en pantalla 8 con diferencia 0 píxeles, ancho visible
  máximo 10 px por fila y sobresaliendo del ladrillo
  (x48..55) como máximo 2 px por la izquierda y 1 px por la
  derecha, sin cian fuera de la zona. Capturas
  gota-muy-estrecha-cae, gota-muy-estrecha-1-impacto,
  2-coronita, 3-gotitas, 4-charquito, gota-muy-estrecha-zoom
  y gota-muy-estrecha-titulo en your_files.
- No subido a GitHub en esta ronda.

## Centrado gota/ladrillo (13-12-2026)

- A petición de Esteban, el ladrillo destino de la gota de las
  pantallas 3 y 8 se desplaza 4 px para quedar centrado con
  ella (dibujo visible x45..58, centro 51,5 = centro de la
  gota de la columna 6; antes centros 55,5 y 47,5). Al quedar
  a caballo de las columnas 5-7 de la fila 9, las tres celdas
  van con INK 2 y la plataforma colisiona y soporta igual.
- En la pantalla 1 la gota se desplaza 2 px a la izquierda
  sobre su ladrillo (centro 177,5; ladrillo visible
  x169..182) con el parámetro `e2_dx` por pantalla (byte 29),
  aplicado al dibujo, al borrado de zona y a la colisión
  píxel de la gota.
- Binario 32.758 bytes (margen 10); TAP 39.847 bytes.
- Verificado con `verify42.mjs` (JSSpeccy móvil, toque real
  JUGAR/TEST/1/3/8): centros de ladrillo, gota cayendo y
  salpicadura medidos en las tres pantallas; carga y título
  OK. Capturas gota-centrada-* en your_files.
- No subido a GitHub en esta ronda.

## Colisiones pixel perfect contra enemigos (13-12-2026)

- A petición de Esteban, las muertes por enemigos ya no usan
  la caja AABB: la rutina `toca_pixel` compara los píxeles
  reales del bitmap de Johnny (frame y dirección actuales)
  con los píxeles reales del enemigo en su posición píxel a
  píxel. Solo mata si algún píxel coincide; el roce de cajas
  o de huecos transparentes dentro de la silueta no mata.
  Es más estricto que usar las máscaras rellenas de dibujo.
- Cubiertos: cucaracha, gota cayendo (la salpicadura sigue
  sin matar), enemigo vertical de la cloaca, patrulla de la
  oficina, rayos de los armarios (solo en la fase visible
  del parpadeo, como se dibujan) y láser del cuarto de
  climatización (todos sus segmentos). Paredes, plataformas,
  puerta, interruptor, máquina, agua y termómetro quedan
  como estaban.
- Para caber con el margen de 10 bytes se compactó el código
  (dibujo lento solo XOR para la salpicadura, listas de
  glifos sin usar fuera del generador) sin tocar velocidad,
  música ni sincronismo de barrido.
- Binario 32.755 bytes (32768..65522, margen 13); TAP
  39.844 bytes; HTML 568.698 bytes.
- Verificado con `verify43.mjs` (JSSpeccy móvil 390x844,
  toque real en JUGAR/TEST/REINICIAR y control de variables
  por poke/peek solo en la verificación): estructura TAP
  Johnny y SCREEN$ intactos; en modo normal, para los seis
  peligros, roce de cajas sin píxeles no quita vida y
  contacto real de píxeles sí (vidas 5->4); en modo TEST el
  contacto no quita vidas; velocidad de Johnny 75 px en 1 s
  con música ON. Capturas pixelperfect-* en your_files.
- No subido a GitHub en esta ronda.

## Gota, tecla en atracción y recorrido cucaracha (17-12-2026)

- Corregida la colisión de la gota: sumar `e2_dx` pisaba HL
  tras `glifo_gota` y `toca_pixel` leía el sprite desde
  `params_ram+29` (glifo 0 vacío en pantallas 3 y 8: la gota
  nunca mataba). Ahora mata al tocar píxeles, el roce no mata
  y la salpicadura sigue sin matar.
- En las pantallas de muestra/atracción, una tecla empieza la
  partida directamente (antes volvía al título), como dice
  «PULSE UNA TECLA PARA COMENZAR». ENTER sigue alternando la
  música sin salir.
- La cucaracha llega un carácter más a la derecha, a w=dw+1
  antes de girar, como en el BASIC original (línea 2500), en
  todas las pantallas donde aparece (1, 4, 5, 6 y 7), sin
  meterse en paredes y con su gráfico original sin animar.
- Binario 32.758 bytes (margen 10); TAP 39.847 bytes.
  Verificado con `verify44.mjs` y regresión `verify43.mjs`.
- No subido a GitHub en esta ronda.

## Bombillas al píxel y silueta sobre objetos (17-12-2026)

- Las bombillas se encienden solo al tocar de verdad sus
  píxeles (`toca_pixel`), no al rozar su celda; parpadean tres
  veces, quedan en amarillo brillante y suman una sola vez.
- La máscara de Johnny lleva un contorno de 1 px: al pasar por
  delante de un objeto su silueta se recorta sobre él sin
  mezclarse. Gráficos originales y colisión de ladrillos sin
  cambios.
- Binario 32.636 bytes (margen 132); TAP 39.725 bytes.
  Verificado con `verify45.mjs` y regresión
  `verify44.mjs`/`verify43.mjs`.
- No subido a GitHub en esta ronda.

## Rayo pantalla 9 apagado 0,5 s más (18-12-2026)

- El láser del Cuarto de Clima está apagado ~0,5 s más por
  ciclo (de 1,32 s a 1,80 s medidos; encendido 1,20 s sin
  cambio), para que dé tiempo a pasar cogiendo la bombilla
  sin que mate siempre. Gráfico continuo esfera a esfera y
  resto del juego sin cambios.
- Binario 32.636 bytes (margen 132); TAP 39.725 bytes.
  Verificado con `verify47.mjs` (ciclo medido y travesía
  guionizada cogiendo la bombilla en 1,35 s sin morir) y
  regresión `verify45.mjs`/`verify44.mjs`/`verify43.mjs`.
- No subido a GitHub en esta ronda.
