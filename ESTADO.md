# Estado — Johnny Chispas píxel a píxel (11-12-2026)

Parada por cuota: Esteban pidió parar si el uso llega al 25% de su
cuota semanal gratuita (iba por el 7% al dar la instrucción).

## Hecho y verificado

- Versión píxel a píxel en `~/workspace/johnny-chispas-pixel/`,
  evolución de la CM fiel sin destruirla.
- Johnny: posición píxel, 3 px/tick, salto/gravedad suaves,
  colisión AABB contra tiles INK 2, sprite 16x16 XOR desplazado,
  fondo restaurado desde tilemap, animación de piernas.
- Enemigos 1/2/4/5 con posición píxel interpolada y colisión AABB;
  explosión/láser/interruptor por celdas.
- 9 pantallas, bombillas, puerta, temperatura, HUD, vidas, título
  con scroll/atracción y teclas 1-9.
- Binario 22387 bytes en 32768..55154; TAP/HTML/ZIP y capturas en
  `~/workspace/your_files/johnny-chispas-pixel.*`.
- Verificación headless: título, pantalla 0, secuencia P con
  centroide x 47,7→74,8 en pasos intermedios, salto Q+P
  (y 152,2→140,9→152,2) recogiendo bombilla (0→1), pared
  izquierda con O, pantalla 9 con tecla 9.

## Pendiente si se continúa

1. Verificar muerte/respawn, completar pantalla por la puerta,
   final y game over en juego guionizado.
2. Sprite con máscara en vez de XOR; pre-desplazar sprites para
   reducir parpadeo en hardware real.
3. Probar en el móvil físico de Esteban.

## Cómo seguir

`python3 build.py` regenera datos, binario, TAP y HTML.
`node verify.mjs` repite la verificación (puppeteer-core +
Chrome headless en /tmp/browsers).

## Corrección 11-12-2026 (rayos y borde)

- Rayos del título: se imprimían "..." y "///" con la fuente de
  texto (251) y salían como puntos/barras; ahora se dibujan los
  glifos del charset de tiles (248), como en la línea 950 del BASIC.
- Borde blanco en juego: solo se ponía negro por el puerto 254 al
  arrancar, pero la rutina BEEPER de la ROM toma el color de borde
  de BORDCR (23624), que quedaba blanco, y el primer pitido lo
  dejaba blanco. Ahora `borde_negro` pone BORDCR=0 y puerto 254=0
  al arrancar, en el título, en partida y tras cada pitido.
- Verificado en JSSpeccy/Chrome headless: rayos verdes visibles en
  el título y borde (0,0,0) en título, en pantalla 0 y tras
  salto/pitido, en esta versión y en la otra (CM fiel/píxel).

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

## Corrección 11-12-2026 (rayos armarios, bombillas, termómetro, botón 9, gota)

- Rayos de los armarios eléctricos estáticos y tardaban en
  desaparecer: `borrar_sprites` no borraba la explosión cuando
  ce3 volvía a >=4, así que los rayos quedaban fijos en pantalla
  un ciclo entero. Ahora se borran siempre y parpadean
  (intermitentes como el OVER 1 del BASIC, ~160 ms en píxel).
- Bombillas con fondo magenta en pantallas 3-4: el generador
  hacía persistentes los atributos temporales de un PRINT; el
  PAPER 3 de los vagones se heredaba en el PRINT siguiente.
  Ahora INK/PAPER/BRIGHT/FLASH/INVERSE/OVER dentro de PRINT son
  temporales y se reinician desde los permanentes, como en el
  Spectrum. Bombillas INK 1 sobre negro en todas las pantallas.
- Termómetro más lento: incremento por pantalla dividido por 3
  en `generar_datos.py`. Pantalla 0: ~61 s hasta el máximo
  (antes ~21 s); Los Contadores (A=0,3): ~21 s.
- Botón 9 cortado en móvil: TEST/REINICIAR y 1-9 van ahora en
  filas separadas, con min-width:0 y box-sizing; en 390 px la
  fila 1-9 entra entera sin scroll horizontal.
- Gota: salpicadura de 4 pasos de enemigo (~0,5 s, medida
  ~0,4 s en muestreo), fija en el suelo en la versión píxel
  (antes se deslizaba y luego subía flotando al teletransporte)
  y sin matar mientras salpica.
- Verificado con `verify3.mjs` en Chrome headless móvil
  390x844, píxel y CM: botón 9 entero (right=378<=390), rayos
  con 8 transiciones on/off en ~3,2 s, 0 píxeles magenta en
  celdas de bombilla de la pantalla 3, salpicadura capturada y
  termómetro subiendo 3 unidades en 10 s en pantalla 0.

## Ruedas, gota animada y melodías (11-12-2026)

- Bogies de vagón redibujados (bastidor + dos ruedas con radios)
  en el generador de datos; gota con frames de caída estirada,
  aplanada y salpicadura en 3 frames (6 pasos).
- Dos melodías originales beeper por rodajas en las esperas:
  título Do mayor alegre y partida La menor llevadera, cambio
  automático de contexto, toggle ENTER/botón MÚSICA con indicador,
  ON por defecto y conservado con R.
- Verificado con `verify4.mjs` (Chrome headless móvil 390x844,
  píxel y CM): layout TEST/REINICIAR/MÚSICA/9 entero sin scroll
  horizontal; actividad de audio medida en los buffers por frame
  del worker de JSSpeccy (título ON ~48k muestras no nulas en 3 s,
  OFF 0; partida ON ~41-46k, OFF solo pitidos ~0,4-1,1k; ON otra
  vez ~31-42k); movimiento P con música; capturas de título,
  MUSICA OFF en título/partida, vagones con ruedas y fases de la
  gota (13-16 patrones distintos en su zona en píxel).

## Gota, ruedas originales y aviso termómetro (11-12-2026)

- Gota con forma de gota al caer; salpicadura en varias
  gotitas, 4 frames de 24x8, sin matar mientras salpica.
- Ruedas/bogies restaurados al dibujo original del BASIC.
- Melodías y toggle ENTER/MÚSICA sin tocar (perfecta).
- Aviso sonoro termómetro desde J>=17, pitidos que se
  aceleran y FLASH; efecto audible con música OFF.
- Verificado `verify5.mjs` píxel y CM: música toggle OK,
  salpicadura ancho 20-24 px, termómetro frío 0 muestras y
  aviso 977 muestras/5 s con música OFF en Los Contadores.

## Gota como la original y gotitas pequeñas (11-12-2026)

- Gota cayendo = UDG `\q` original exacto (8,24,24,60,60,60,60,24),
  estirada con la misma silueta; salpicadura en gotitas más
  pequeñas, 4 frames de 24x8 derivados del `\r` original,
  sin matar mientras salpica. Música/ruedas/termómetro intactos.
- Verificado `verify6.mjs` píxel y CM: caída ancho 4 px,
  3 frames de salpicadura distintos en juego, música toggle OK,
  termómetro frío 0 y aviso 977 muestras/5 s.

## Salpicadura 4 frames y música audible en móvil (11-12-2026)

- Esteban: faltaba un frame de salpicadura y no oía las músicas.
- Salpicadura: de 8 a 12 pasos de enemigo (4 frames x 3 pasos,
  ~320-450 ms por frame medidos), secuencia completa visible.
- Música: JSSpeccy crea el AudioContext de forma asíncrona tras
  cargar ROM/cinta y nunca llama a resume(); en Chrome móvil /
  navegador de WhatsApp quedaba suspendido (las verificaciones
  anteriores usaban ?auto y autoplay sin gesto, por eso no se vio).
  Ahora el HTML crea un contexto síncrono en el gesto JUGAR,
  registra todos los contextos, los reanuda en cada toque/clic/
  tecla y muestra indicador 🔊/🔇 de estado del sonido.
- Verificado `verify7.mjs` SIN bypass de autoplay, toque real en
  JUGAR, píxel y CM: contextos running, título ~44k muestras/2,5 s,
  MÚSICA OFF 0, ON ~29-31k, partida ~35-52k, ENTER OFF solo
  pitidos, ENTER ON ~28-42k. Salpicadura `verify7c.mjs`: 4 frames
  distintos capturados, 261-454 ms por frame.

## Salpicadura solo puntos (11-12-2026)

- Esteban: la gota gusta, pero al salpicar que sean solo unos
  puntos, no una salpicadura tan gruesa.
- Sprites spr_splash1-4 redibujados como píxeles sueltos
  dispersos tipo \r original: 10-11 puntos aislados por frame,
  sin pares contiguos, sin corona ni charco sólidos. 4 frames:
  impacto de puntos, puntos salen, puntos caen separados y
  charco de puntos. Forma de gota original, música audible,
  ruedas originales, termómetro y botones intactos.
- Verificado verify8.mjs (JSSpeccy Chrome headless móvil
  390x844, toque real JUGAR sin bypass autoplay, píxel y CM):
  4 frames distintos capturados en juego, n=10-11 puntos cian
  por frame, anchos 8-16 px; música título ~44k muestras/2,5 s,
  OFF 0, partida y ENTER ON/OFF OK, contextos running.
- Capturas gota-splash1..4, gota-secuencia,
  gota-original-vs-nueva y salpicadura-zoom regeneradas.

## Flecha de salida y cucaracha animada (11-12-2026)

- Al recoger todas las bombillas y abrirse la puerta (columna 31)
  aparece una flecha amarilla brillante (INK 6 BRIGHT) a su
  izquierda, en la fila central de la puerta, oscilando entre las
  columnas 28 y 29 para indicar dónde dirigirse. Solo con la
  puerta abierta; al morir o cambiar de pantalla se reinicia con
  cargar_pantalla. No es sólida ni afecta a colisiones.
- Cucaracha (enemigo 1) animada: frames derivados de los UDG
  originales \m\n / \p\o con patas desplazadas y antenas movidas,
  alternando al patrullar y con la cabeza según el sentido.
- Verificado verify9.mjs (JSSpeccy Chrome headless móvil 390x844,
  píxel y CM): sin completar no hay amarillo junto a la puerta
  (n=0); con build temporal bl=1 en pantalla 0, al recoger la
  bombilla aparece la flecha (38 píxeles amarillos, oscila
  minx 225<->233); cucaracha con patrones distintos en patrulla
  (n=72/74 según frame de patas); música título ~34k muestras/2 s.
  Capturas flecha-salida, cucaracha1/2 y cucaracha-zoom.

## Flecha con punta y cucaracha original (12-12-2026)

- Esteban señaló que a la flecha le faltaba la punta: redibujada
  como astil + punta triangular clara (punta en la columna 15 del
  sprite 16x8, junto a la puerta sin taparla), amarilla brillante
  y oscilando entre columnas 28 y 29 como antes.
- Cucaracha revertida a la original sin animar: solo UDG
  originales \m\n / \p\o según sentido, sin frames de
  patas/antenas.
- Verificado verify10.mjs (JSSpeccy Chrome headless móvil
  390x844, píxel y CM): sin completar bombillas no hay amarillo
  junto a la puerta; con build temporal bl=1 la flecha aparece
  con 42 píxeles amarillos y perfil triangular medido (maxx
  centro 247/239 > bordes 244/236), oscilando minx 225<->233;
  cucaracha con solo 2 formas completas distintas (izquierda y
  derecha, n=72), sin animación; música título ~34k muestras/2 s.
  Capturas flecha-punta(-zoom) y cucaracha-original(-zoom).

## Rótulo del título 2026 (12-12-2026)

- Texto scroll cambiado en datos/generar_datos.py al aprobado por
  Esteban: ©2026 VERSION EN CODIGO MAQUINA tras PETABYTE SOFTWARE
  y MUSICA ENTER antes de PULSE UNA TECLA; sin modo test en el
  texto. Longitud 348 con relleno original; fin del scroll en
  johnny.asm actualizado a 326 (348-22). Binario 23.733 bytes.
- Verificado verify11.mjs (JSSpeccy Chrome headless móvil
  390x844, píxel y CM, toque real en JUGAR): captura tramo
  «©2026 VERSION EN CODI…» y tramo «MUSICA ENTER - PULSE…»;
  música título ~28.841 muestras no nulas en 2 s en ambas.
  Capturas titulo-rotulo y titulo-rotulo-musica.

## TEST sin OFF permanente, atracción lenta y rótulo exacto (12-12-2026)

- Título sin «T:TEST OFF» por defecto: solo sale mensaje al
  pulsar T/botón TEST. TEST ON visible mientras está activo;
  al apagarlo, «T:TEST OFF» breve (~2 s, contador test_msg_cont
  de 20 vueltas del bucle) y desaparece.
- Modo atracción más lento: 150 vueltas de 20 ms por pantalla
  (~3 s nominales; antes 100, ~2 s), ~1 s más por pantalla.
- Rótulo exacto pedido por Esteban, con «- MUSICA ENTER»:
  «©2008 PETABYTE SOFTWARE - ©2026 VERSION EN CODIGO MAQUINA -
  AYUDA A JOHNNY CHISPAS A SUSTITUIR TODAS LAS BOMBILLAS
  FUNDIDAS E INTENTA LLEGAR AL CUARTO DE MAQUINAS PARA REPARAR
  EL SISTEMA DE CLIMATIZACION... SORTEA LOS ENEMIGOS Y VIGILA
  LA TEMPERATURA... - MUSICA ENTER - PULSE UNA TECLA PARA
  COMENZAR...» Longitud 350 con relleno; fin scroll 328.
  Binario píxel 23.790 bytes, CM 22.479 bytes.
- Verificado verify12.mjs (JSSpeccy móvil 390x844, píxel y CM):
  zona TEST inicial 0 píxeles cian; tras T, ON n=160; tras T
  otra vez, OFF breve n=172; 3,5 s después n=0. Música título
  ~33.881/33.868 muestras no nulas en 2 s. Atracción medida en
  verify12_atract.mjs con builds temporales de scroll acortado
  (código de atracción del entregable): segmentos estables
  2,44-2,52 s píxel y 2,44-2,59 s CM en headless (nominal 3 s;
  antes proporcional ~1,6 s medidos). Capturas titulo-sin-test,
  titulo-test-on, titulo-test-off y atraccion.

## Atracción a 4 s reales por pantalla (12-12-2026)

- Esteban: tras el rótulo las pantallas seguían pasando muy
  rápido. Causa: la espera contaba rodajas de melodía BEEPER
  nominales de 20 ms que en realidad duran menos (~2,5 s
  medidos para 150), y durante el BEEPER (DI) se pierden los
  pulsos de interrupción, así que ni FRAMES avanza a 50 Hz
  (medido ~5/s: contar FRAMES daba 39 s/pantalla en headless).
- Corrección: cada vuelta del bucle de atracción hace HALT
  hasta la siguiente interrupción; como la rodaja se come el
  pulso, cada vuelta dura ~2 frames (200 vueltas = 8 s
  medidos). Con 100 vueltas: ~4 s reales por pantalla, un
  segundo más que el nominal anterior. Sin música, HALT en
  musica_espera_atract más HALT del bucle = también ~2
  frames/vuelta.
- Verificado verify13_atract.mjs (builds temporales con
  scroll acortado, código de atracción del entregable,
  JSSpeccy móvil a velocidad normal): píxel 4,03/3,98/3,97/
  4,13 s y CM 4,04/3,97/4,13/4,12 s por pantalla.
  verify12.mjs sigue OK: TEST sin OFF permanente y música
  del título ~33.868/33.881 muestras en 2 s.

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

- Esteban: «Las bombillas desaparecen en vez de encenderse. Se
  podria hacer que cuando se enciendan alguna parpadee de vez
  en cuando.»
- recoger_bombilla ya no borra la celda: mantiene el glifo y
  pone atributo 0x46 (INK 6 BRIGHT, amarillo brillante). Suma
  una sola vez porque la detección exige INK 1.
- Nueva rutina parpadeo_bombillas, llamada cada paso de juego:
  cada ~3-5 s elige al azar (registro R + contador parpadeo)
  una bombilla encendida y la apaga/enciende unas veces
  alternando atributo 0 y 0x46 en mapa_ram, redibujando la
  celda. No afecta a puntos, puerta ni colisiones.
- Al morir/cambiar de pantalla/reiniciar, cargar_pantalla
  recarga el tilemap como antes (bombillas fundidas, puntos 0)
  y reinicia el contador del parpadeo.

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

- Esteban pidió sprite con máscara para Johnny («el muñeco
  parpadea mucho») y luego lo mismo para cucaracha y demás
  enemigos. Solo versión píxel; CM fiel sin tocar.
- datos/generar_datos.py genera máscaras de silueta rellena por
  fila (glifos deduplicados, 239 en total) para Johnny (4
  frames), cucaracha original sin animar, gota al caer,
  enemigos 4/5 y láser. Salpicadura de puntos y explosión de
  cuadros siguen en XOR.
- dibujar_sprite_pixel_masc: pantalla=(pantalla AND NOT
  máscara) OR sprite, con el mismo desplazamiento por píxel y
  atributos por celda. Ojo: la entrada debe preservar A
  (atributo); sin eso Johnny salía azul (INK 1).
- Orden anti-parpadeo en borrar_sprites: Johnny y enemigos se
  dibujan en la posición nueva antes de borrar las zonas
  viejas; dibujar_sprites redibuja enemigos y Johnny sólido
  encima al final. Si Johnny no se mueve ni cambia de frame
  (prev_jframe) no se borra su zona.
- Binario 24.548 bytes; TAP 32.905 bytes.
- Verificado verify16.mjs y verify17.mjs en JSSpeccy móvil
  390x844 con toque real en JUGAR: Johnny amarillo sólido
  (n=62 quieto estable, P/O sin restos), pantallas 0,
  contadores, oficina (e5 verde) y clima (láser verde) en modo
  test, música del título ~33.700-34.500 muestras/2 s.
  Capturas mascara-* en your_files.
- No subido a GitHub en esta ronda (repo
  16kram/Jhonny-chispas-en-cm-2026 queda con la versión
  anterior hasta que Esteban pida actualizarlo).

## Sincronismo con el barrido (12-12-2026)

- Esteban: con máscaras seguía parpadeando al moverse; sugirió
  sincronizar con el sincronismo horizontal como otros juegos.
- Causa: el tick lo marcaba la rodaja BEEPER de 30 ms (DI en la
  ROM, perdiendo pulsos de IRQ), así que el borrado/redibujo caía
  a mitad de barrido y se veían sprites borrados/parciales.
  Muestreo rAF en movimiento antes: 56 caídas del amarillo de
  Johnny (ausente, 577 frente a ~660) y 19 de la cucaracha.
- Arreglo: la lógica calcula posiciones sin tocar pantalla y
  todo el redibujo se concentra tras un HALT (interrupción de
  frame, haz en el borde superior): parpadeo de bombillas y
  termómetro diferidos a esa fase; cada sprite se borra y se
  dibuja seguido, Johnny primero, con repaso idéntico final.
- Para que el redibujo quepa antes de que el haz llegue a los
  sprites: sprites con máscara PRE-DESPLAZADOS (datos *_ps, 8
  desplazamientos, pares sprite,máscara por línea) generados en
  datos/generar_datos.py y rutina dibujar_sprite_ps que solo
  copia bytes; tablas de filas fila_bitmap/fila_attr para
  dir_pantalla/dibujar_celda (borrado de zonas mucho más rápido).
  La salpicadura XOR y la explosión siguen como antes.
- Tick: rodaja de melodía en partida de 20 ms con avance de
  nota de 40 ms (musica_avance) y espera sin música de 1 frame,
  para que el tick siga en ~2 frames; medido Johnny ~57 px/s
  (~19 ticks/s) frente a ~48 px/s con rodaja de 30 ms.
- Binario 31.499 bytes (32768..64266); TAP 32.905 bytes.
- Verificado verify18.mjs (JSSpeccy móvil, toque real JUGAR):
  muestreo rAF 5 s con Johnny quieto y cucaracha/gota
  moviéndose, amarillo 62 y magenta 72 constantes, 0 caídas;
  audio título ~30.296 muestras/2 s. En movimiento los conteos
  totales caen por causas legítimas (parpadeo de bombilla
  encendida, cruce Johnny-cucaracha en test), no por borrado.
  verify16/17 siguen OK (Johnny sólido n=62, enemigos/máscaras
  en pantallas 0/contadores/oficina/clima). Captura
  sincronismo en your_files.
- No subido a GitHub en esta ronda.

## Bogies corregidos al original (12-12-2026)

- `\#201` del BASIC es el token `<>` (dos celdas `<`/`>`), no un
  glifo único; el generador lo expandía mal y las ruedas salían
  estrechas/desplazadas. Corregido y verificado contra la captura
  original de Esteban (cuna verde con W central) en pantalla Nave.

## Título píxel a píxel y CAPS SHIFT (12-12-2026)

- Rótulo: ventana fila 19 cols 5-26 dibujada alineada al entrar
  y desplazada 1 píxel/vuelta insertando el bit del siguiente
  carácter (`scroll_paso_pixel`); rodaja de melodía del título
  de 20 ms (antes 90) y animación de Johnny retemporizada
  (ciclo 28 vueltas). Texto exacto y rayos intactos.
- Música: retirado el indicador fijo `ENTER:MUSICA ON/OFF`;
  mensaje `MUSICA ON/OFF` breve (~2 s, `musica_msg_cont`) en
  título y en atracción; ENTER en atracción alterna sin salir.
- CAPS SHIFT+T = test, CAPS SHIFT+1-9 = pantalla; CAPS SHIFT
  sola no empieza (`tecla_pulsada_sin_caps`); T/dígitos solos
  empiezan partida. Botones HTML TEST/1-9 envían SHIFT+tecla.
- Binario píxel 31.763 bytes; TAP 32.905 bytes.
- Verificado `verify19.mjs` (JSSpeccy móvil 390x844, píxel y
  CM): scroll con posiciones intermedias de píxel, sin indicador
  fijo, mensaje breve que desaparece en título y atracción,
  CAPS+T, CAPS+9, T sola empieza, botones TEST/9, música suena
  (~33.584 muestras/2 s píxel, ~33.054 CM). Atracción con build
  temporal de scroll acortado. Capturas titulo-scroll-pixel,
  titulo-musica-msg, atraccion-sin-musica en your_files.
- No subido a GitHub en esta ronda.

## Música OFF en atracción (12-12-2026)

- Esteban: la música seguía sonando en las pantallas de muestra
  con el sonido en OFF. Causa: `musica_espera_atract` en OFF
  hacía HALT y caía en `.mea_musica` (faltaba RET tras el HALT);
  además `pitido_corto` al mostrar cada pantalla no miraba
  `musica_on`. Corregido en píxel y CM: RET en OFF y pitido
  solo si `musica_on`.
- Binario píxel 31.768 bytes; TAP 32.905 bytes.
- Verificado `verify20.mjs` (JSSpeccy móvil 390x844, audio
  medido, píxel y CM): título ON ~33.584/33.753 muestras/2 s,
  título OFF 0, atracción ON ~21.397/20.745, atracción OFF
  0 en 5 s cruzando cambio de pantalla, ON otra vez
  ~20.538/20.502, mensaje breve que desaparece, sin indicador
  fijo. Atracción con build temporal de scroll acortado.
- No subido a GitHub en esta ronda.
## 12-12-2026 atracción/termómetro/rótulo
- Atracción 62 vueltas ~2,5 s/pantalla con PULSE UNA TECLA PARA EMPEZAR abajo; termómetro /2 (~42 s pantalla 0); rótulo MUSICA ON/OFF PULSA ENTER. verify21 OK.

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

## Rayo verde pantalla 9 continuo (12-12-2026)

- Esteban: en pantalla 9 el rayo verde no salía continuo como
  el original; su captura mostraba la última celda en puntos
  junto a la esfera derecha. Causa: la celda de la columna 14
  reusaba los datos pre-desplazados de 2 celdas
  (`spr_peligro_a/b_ps`) llamando con ancho 1, y el paso por
  línea de `dibujar_sprite_ps` se desalineaba.
- Corrección: variantes pre-desplazadas de 1 celda
  `spr_peligro_a1_ps`/`spr_peligro_b1_ps` (glifos l/m) en el
  generador y `laser_sprite1` en el motor. El rayo queda
  continuo entre esferas como el original
  "lnlnlnlnl"/"momomomom" (8120/8130), fila 15 cols 6-14,
  alternando fase y apagándose con g>=10, peligro igual.
- Verificado `verify23.mjs` (JSSpeccy móvil, botón 9):
  16 muestras con rayo encendido, las 9 celdas con verde en
  todas, mínimo por celda 16 (normalizado), captura
  rayo-clima y comparativa rayo-original-vs-actual.
- No subido a GitHub en esta ronda.

## Tempo atracción / gota / jingle / fin (12-12-2026)

- Atracción a tempo de título (corchea 250 ms = 250 ms
  medidos), ~2,5 s/pantalla, OFF silencio.
- `pitido_corto` solo queda en la salpicadura de la gota en
  partida; fuera de partida no suena.
- Jingle de comienzo ~0,75 s y melodía de fin de juego,
  originales, respetan ON/OFF. Verificado con verify24.mjs.
- No subido a GitHub en esta ronda; pendiente de que Esteban
  lo pruebe.


## Sin jingles (12-12-2026)

- Retirados el jingle de comienzo y la melodía de fin de juego a petición de Esteban: comienzo y fin vuelven al comportamiento anterior.
- Se mantienen tempo de atracción igual al título, sin sonido de gota en menú/muestra/fin y música OFF en silencio.
- Causa de la corrupción de la captura: el binario con jingles acababa a ~16 bytes de la pila en 0xFF00 y las llamadas/interrupciones pisaban `mapa_ram`. Pila movida a 32768, en RAM libre bajo el código.

## Johnny sin halo de atributo (12-12-2026)

- Esteban: Johnny manchaba de atributo amarillo las paredes,
  como con espacios a los lados, arriba y abajo. Causa:
  `dsp_atributos` pintaba toda la caja del sprite pre-desplazado
  (+ fila/columna extra sin alinear), incluidas celdas vacías.
- `dsp_atributos_ps`: por fila de celdas recorre sus líneas una
  vez acumulando ocupación de la máscara por columna
  (`pspr_ocup_cols`) y solo pinta atributo en celdas con
  píxeles de máscara en esa posición. Johnny y enemigos
  pre-desplazados; fondo restaurado al borrar zona vieja;
  choque en celda compartida con pared inevitable en Spectrum.
  Ojo al recortar la última fila: fin=min(alto*8, ini+8).
- Binario 32.649 bytes (32768..65416, fin 0xFF89); TAP 32.905.
- Verificado `verify26.mjs` (JSSpeccy móvil 390x844, toque real
  JUGAR, antes vs después): derecha 62 píxeles amarillos
  exactos frente a 81 antes; salto/aterrizaje/izquierda sin
  restos; música título ~33.631 muestras/2 s. Comprobación de
  datos: en los 4 frames x 64 desplazamientos, 193-239 celdas
  vacías de la caja antigua por frame ya no se pintan.
  Capturas atributo-antes/despues(-zoom/-pared).
- No subido a GitHub en esta ronda.

## Johnny no mancha las paredes (12-12-2026)

- La corrección anterior solo quitó el halo en celdas vacías;
  en celdas compartidas Johnny seguía tiñendo píxeles de pared
  de amarillo (captura de Esteban). Ahora Johnny no pinta
  atributos (`dibujar_sprite_ps_sin_attr`) y el generador deja
  el fondo realmente vacío con INK 6/PAPER 0 invisible: Johnny
  amarillo sobre fondo, paredes INK 2 intactas. Paredes
  invisibles INK 2 y PAPER de color (vagones) conservados;
  puerta abierta = fondo vacío INK 6. La parte de Johnny que
  solape pared/objeto toma el color de esa celda.
- Enemigos/salpicadura/explosión/flecha/muerte solo pintan
  atributo en fondo vacío (`celda_fondo_vacio`).
- Binario 32.725 bytes (32768..65492); TAP 32.905.
- Verificado `verify27.mjs`: pared izquierda pantalla 0 con
  0 píxeles amarillos en la columna de pared y 137 rojos;
  Johnny 62 píxeles amarillos al inicio y en Nave/Cloaca/
  Oficina/Clima; movimiento/salto/aterrizaje y música OK.
  Capturas pared-sin-mancha(-zoom), sin-mancha-*.
- No subido a GitHub en esta ronda.

## Flecha/rayos y velocidad música (12-12-2026)

- Regresión tras atributos sin mancha: flecha de salida y rayos
  de armarios no salían. Causa: en `dibujar_sprite_comun` la
  variante `_fondo` llamaba a `celda_fondo_vacio` con HL=dirección
  bitmap de pantalla y esa rutina pisa HL, así que el XOR de
  flecha/explosión se hacía sobre `mapa_ram` en vez de pantalla.
  Corregido preservando HL (y DE) alrededor de la llamada.
  Johnny sigue sin pintar atributos: paredes sin mancha.
- Velocidad con música ON menor que OFF: medido Johnny ON
  ~56 px/s frente a OFF ~74 px/s. La rodaja BEEPER de partida
  de 20 ms + lógica + redibujo pasaba de 2 frames y el tick se
  iba a 3 frames a menudo. Rodaja a 10 ms
  (`MUS_SLICE_JUEGO equ 1`) con avance de nota de 40 ms/tick:
  tempo de la melodía intacto, tick de 2 frames, sincronismo
  con el barrido intacto.
- Binario 32.727 bytes (32768..65494); TAP 32.905.
- Verificado `verify28.mjs`: flecha amarilla 42 píxeles junto a
  puerta (build temporal bl=1), rayos armarios verdes máx 60
  mín 0 (on/off), rayo clima continuo 144 píxeles en 9 celdas,
  pared 0 amarillos/137 rojos, música título OK. Capturas
  flecha-salida, rayos-armarios, rayo-clima-continuo (captura
  atómica del canvas cuando el elemento está presente).
- Verificado `verify29.mjs`: velocidad ON 71,1 px/s frente a
  OFF 73,1 px/s (antes ~56 frente a ~74); melodía de partida
  sigue sonando con ON (13.150 muestras/2 s).
- Nota: Esteban aclaró que un sonido de gota tras fin de juego
  era de otro emulador con el mismo juego; no se persigue ese
  fallo y se mantiene el comportamiento sin gota fuera de
  partida ya verificado en verify25.
- No subido a GitHub en esta ronda.

## Tempo de partida anclado a la interrupción de vídeo (12-12-2026)

- Reproducido lo de Esteban: nota 480 ms pantallas 1/3,
  240 ms pantallas 2/5, mixto pantalla 9. Tick de 1 frame en
  pantallas ligeras con avance fijo de 40 ms/tick = música al
  doble; en pesadas tick de 2-3 frames.
- Avance diferido proporcional a frames reales:
  `musica_avanzar_frames` tras el HALT de `paso_juego` usa
  FRAMES (23672, IM1 50 Hz), 2 unidades de 10 ms por frame.
  HALT de alineación en `musica_espera_juego` antes de la
  rodaja de 10 ms para que el BEEPER (DI) no se coma el pulso
  (sin él, en pantallas pesadas FRAMES contaba 1 de cada
  2 frames y la nota se iba a ~680-880 ms). Tick nominal
  2 frames como OFF. Ancla reiniciada en partida y al pulsar
  ENTER; pitidos gota/bombilla compensan 1 pulso y alarma 2.
- Sitio en 64K: fuera código muerto (`suelo_libre`, entrada
  `dibujar_sprite_pixel_masc`, `laser_masc`) y textos
  duplicados de música/test. Binario 32.752 bytes
  (32768..65519, margen 16 bytes); TAP 32.905.
- Verificado `verify30.mjs` OK: medianas 440/480/440/480/440
  ms en pantallas 1/2/3/5/9 y 440/480 moviéndose en 1/2;
  título 17 cambios/6 s. `verify29.mjs` OK: ON = OFF =
  73,1 px/s pantalla 1. Atracción build temporal scroll
  corto: 16 cambios/6 s, corchea ~300 ms, OFF 0 muestras.
  `verify28.mjs` OK: flecha 42, rayos 60/0, clima 144,
  pared 0 amarillos/137 rojos.
- No subido a GitHub en esta ronda; enlace temporal pendiente
  de regenerar al entregar.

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

## Texto de la muestra: COMENZAR (12-12-2026)

- Abajo en la muestra de pantallas: «PULSE UNA TECLA PARA
  COMENZAR» (antes EMPEZAR), fila 21, INK 6, columna 2;
  29 caracteres, márgenes de 2 y 1 celdas. Coincide con el
  rótulo del título.
- Binario 32.766 bytes (32768..65533, margen 2 bytes);
  TAP 32.905 bytes.
- Verificado `verify32.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR, atracción con scroll acortado temporal):
  texto en el binario sin rastro de EMPEZAR, 627 píxeles
  amarillos en fila 21, x 48-278. Captura
  atraccion-comenzar.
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

- Esteban aprobó la pantalla original sin pintar ni rellenar,
  solo con copyright «(C)2008 - 2026 Esteban P.A.», y pidió
  añadirla al TAP con el programa llamado Johnny, para que al
  cargar la cinta el Spectrum anuncie Johnny.
- `build.py` construye ahora un TAP clásico (antes SAVETAP
  comprimido de sjasmplus con cabeceras LOADER/loader): BASIC
  **Johnny** autoarranque línea 10 con LOAD ""SCREEN$ y
  LOAD ""CODE, SCREEN$ `datos/pantalla-carga-2026.scr`
  (6912 bytes) y CODE en 32768; las tres cabeceras se llaman
  Johnny. Directiva SAVETAP retirada de `src/johnny.asm`.
- TAP 39.768 bytes; binario 32.743 bytes sin cambios; HTML
  regenerado con el TAP nuevo.
- Verificado `verify36.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR): estructura y checksums OK, pantalla de
  carga visible durante la carga («Bytes: Johnn…» en la
  captura carga-tap) y título después (carga-titulo).
- No subido a GitHub en esta ronda; enlace/TAP pendientes de
  pasar a Esteban.

## Mensaje «Bytes: Johnny» invisible (12-12-2026)

- Esteban: en la pantalla de carga se veía «Bytes: Johnny» y
  sugirió poner INK 7 para que no se viera. El cargador BASIC
  de `build.py` ahora empieza `INK 7: PAPER 7:` antes de
  CLEAR/LOAD SCREEN$/LOAD CODE. El fondo de la pantalla
  original es PAPER 7, así que el mensaje ROM sale blanco
  sobre blanco sin alterar el dibujo ni el arranque.
- TAP 39.786 bytes (cargador 18 bytes más); binario 32.743
  bytes sin cambios; HTML regenerado con el TAP nuevo.
- Verificado `verify37.mjs` (JSSpeccy móvil 390x844, toque
  real en JUGAR): 6 bloques/checksums OK, tres cabeceras
  Johnny, INK 7/PAPER 7 antes de LOAD SCREEN$, SCREEN$
  idéntico al .scr, pantalla de carga visible con 0 píxeles
  negros en filas 184-191 cols 0-127 (franja del mensaje) y
  título después. Capturas carga-sin-bytes(-titulo).
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Mensaje de carga suprimido sin borrar la cucaracha (12-12-2026)

- Esteban: con el nombre corto el mensaje de carga había
  borrado la araña/cucaracha. Causa: INK 7 hacía invisible
  «Bytes: Johnny», pero la ROM lo imprimía igual sobre el
  SCREEN$ y machacaba el bitmap del dibujo.
- Solución en `build.py`: cargador BASIC Johnny con
  `POKE 23739,111` tras CLEAR y antes de LOAD SCREEN$/CODE,
  truco clásico Spectrum que desvía la salida del canal de
  pantalla y suprime los mensajes de carga; restauración
  `POKE 23739,244` tras LOAD CODE, antes de RANDOMIZE USR.
  INK 7/PAPER 7 se mantiene. Nombre Johnny y dibujo intactos.
- TAP 39.832 bytes; HTML regenerado; binario 32.743 sin cambios.
- Verificado `verify38.mjs` OK (JSSpeccy móvil 390x844,
  toque real en JUGAR): 6 bloques/checksums, tres cabeceras
  Johnny, POKE presente, SCREEN$ idéntico al .scr, captura
  durante la carga con cucaracha completa revisada
  visualmente (1.733 píxeles negros en su zona), 0 en la
  franja del mensaje y título después.
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Salpicadura de la gota tipo Abu Simbel (12-12-2026)

- Esteban: le gusta la gota al caer, pero al salpicar prefiere
  la del Abu Simbel Profanation; aprobó la imagen de frames
  (impacto, coronita, gotitas, charquito) y dijo «probemos
  esto».
- Implementada en `datos/generar_datos.py` sustituyendo la
  salpicadura de puntitos: 4 frames cian 24x8 extraídos de la
  imagen aprobada, dibujo propio sin copiar el gráfico de
  Dinamic. Gota cayendo original intacta; lógica sin cambios
  (12 pasos, no mata salpicando, mismo sonido).
- Binario 32.759 bytes (32768..65526, margen 9 bytes);
  TAP 39.848 bytes; HTML regenerado.
- Verificado `verify39.mjs` OK (JSSpeccy móvil 390x844, toque
  real en JUGAR/TEST/8): TAP Johnny/SCREEN$ intactos, carga
  visible sin mensaje ROM, título después, caída estrecha y
  4 frames exactos en pantalla 8. Capturas gota-abu-* en
  your_files.
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Salpicadura estrecha de la gota (12-12-2026)

- Esteban: la salpicadura ancha de 24 px se veía demasiado
  ancha; aprobó la prueba estrecha y dijo «probamos».
- Implementada en `datos/generar_datos.py` con el arte 16x8
  de `datos/generar_gota_estrecha.py` (impacto, coronita,
  gotitas, charquito corto); `src/johnny.asm` dibuja y borra
  2 celdas centradas (x = columna*8-4). Gota cayendo
  original intacta; lógica/sonido sin cambios (12 pasos, no
  mata salpicando, mismo `pitido_corto`).
- Binario 32.725 bytes (32768..65492, margen 43); TAP
  39.814 bytes; HTML regenerado.
- Verificado `verify40.mjs` OK (JSSpeccy móvil 390x844,
  toque real JUGAR/TEST/8): TAP Johnny/SCREEN$ intactos,
  carga visible sin mensaje ROM, título después, caída
  estrecha y 4 frames exactos 16x8 en pantalla 8 con 0
  píxeles cian fuera. Capturas gota-estrecha-* en
  your_files, zoom revisado visualmente.
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Salpicadura muy estrecha de la gota (13-12-2026)

- Esteban: la salpicadura de 16 px aún sobresalía; aprobó la
  prueba de solo un poco más ancha que la gota y dijo «si».
- Implementada en `datos/generar_datos.py` con el arte 12x8
  de `datos/generar_gota_muy_estrecha.py` (impacto, coronita,
  gotitas, charquito corto; 10 px visibles como máximo por
  fila) mediante `arte12` sin desplazamiento interno;
  `src/johnny.asm` dibuja y borra 2 celdas centradas
  (x = columna*8-2). Gota cayendo original intacta;
  lógica/sonido sin cambios (12 pasos, no mata salpicando,
  mismo `pitido_corto`).
- Binario 32.725 bytes (32768..65492, margen 43, mismo tamaño
  que la de 16 px); TAP 39.814 bytes; HTML regenerado.
- Verificado `verify41.mjs` OK (JSSpeccy móvil 390x844, toque
  real JUGAR/TEST/8): TAP Johnny/SCREEN$ intactos, carga
  visible sin mensaje ROM, título después, caída estrecha y
  4 frames exactos 12x8 en pantalla 8 con diferencia 0,
  ancho máximo 10 px/fila, sobresale del ladrillo x48..55
  máx. 2 px izquierda / 1 px derecha, 0 cian fuera.
  Capturas gota-muy-estrecha-* en your_files, zoom revisado
  visualmente.
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Centrado gota/ladrillo (13-12-2026)

- Esteban: ajustar el ladrillo de las pantallas 3 y 8 para que
  esté centrado con la gota, y en la pantalla 1 poner la gota
  1 o 2 píxeles para que quede centrada con el ladrillo.
- Medidas previas: el ladrillo destino es una plataforma de
  2 celdas con dibujo visible de 14 px. Pantalla 3: visible
  x49..62 (centro 55,5) frente a gota en columna 6 (centro
  51,5). Pantalla 8: visible x41..54 (centro 47,5) frente a la
  misma gota. Pantalla 1: ladrillo columnas 21-22 visible
  x169..182 (centro 175,5) frente a gota en columna 22
  (centro 179,5).
- Cambios: en `datos/generar_datos.py` el dibujo del ladrillo
  de las pantallas 3 y 8 se desplaza 4 px hacia la gota
  (visible x45..58, centro 51,5 en ambas); al quedar a caballo
  de las columnas 5-7 de la fila 9, las tres celdas llevan
  INK 2 y la plataforma sigue colisionando/soportando igual.
  En la pantalla 1 la gota se desplaza 2 px a la izquierda
  (centro 177,5) mediante el nuevo parámetro `e2_dx` (byte 29
  de params, -2 solo en esa pantalla), que `src/johnny.asm`
  suma al dibujarla, al borrar su zona y en su colisión píxel;
  la lógica de celdas del BASIC no cambia.
- Binario 32.758 bytes (32768..65525, margen 10; 3 glifos
  nuevos del ladrillo desplazado); TAP 39.847 bytes; HTML
  regenerado.
- Verificado `verify42.mjs` OK (JSSpeccy móvil 390x844, toque
  real JUGAR/TEST/1/3/8 con REINICIAR entre pantallas): TAP
  Johnny/SCREEN$ intactos, carga sin mensaje ROM, título
  después; centros medidos en canvas: pantalla 1 ladrillo
  175,5 / gota 177,5 / salpicadura 177,5; pantallas 3 y 8
  ladrillo 51,5 / gota 51,5 / salpicadura 51,5. Capturas
  gota-centrada-* en your_files, zoom revisado visualmente.
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Colisiones pixel perfect contra enemigos (13-12-2026)

- Esteban preguntó si sería muy difícil y concretó «contra
  enemigos». Implementado solo contra enemigos/peligros que
  matan; paredes y plataformas siguen AABB.
- Método: nueva rutina `toca_pixel` en `src/johnny.asm` que
  compara píxeles reales de bitmap (no las máscaras rellenas
  de dibujo, que matarían también en huecos transparentes).
  Toma el frame actual de Johnny según dirección/animación,
  desplaza las filas del enemigo según dx/dy píxel a píxel y
  hace AND fila a fila solo en las filas solapadas.
  `colisiones_enemigos_pixel` la aplica a cucaracha, gota
  cayendo (salpicadura no mata), enemigo vertical, patrulla
  oficina, rayos de armarios (decisión: solo fase visible
  del parpadeo, como se dibujan) y láser por segmentos.
  Agua, termómetro, puerta, interruptor y máquina igual.
- Compactación para caber (margen inicial 10): dibujo lento
  solo XOR (solo lo usa la salpicadura), fuera listas de
  glifos/máscaras sin uso del generador, variables reutilizadas.
  La verificación cazó un bug real: el bucle del láser perdía
  la x del segmento porque `toca_pixel` destruye B; se guarda
  en memoria.
- Binario 32.755 bytes (32768..65522, margen 13); TAP 39.844
  bytes; HTML 568.698 bytes.
- Verificado `verify43.mjs` OK (JSSpeccy móvil 390x844, toque
  real JUGAR/TEST/REINICIAR, poke/peek de variables solo en
  la verificación): TAP Johnny/SCREEN$ intactos; modo normal
  con los seis peligros: roce de cajas sin píxeles no mata,
  contacto de píxeles mata 5->4 vidas; modo TEST no quita
  vidas; velocidad 75 px/s con música ON. Capturas
  pixelperfect-* en your_files.
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Gota, tecla en atracción y recorrido cucaracha (17-12-2026)

- Esteban probó la pixel perfect y reportó tres cosas: la gota
  no le detectaba, en las pantallas de muestra una tecla volvía
  al título en vez de empezar, y la cucaracha no hacía todo el
  recorrido original (un carácter más a la derecha).
- Gota: causa en `colisiones_enemigos_pixel`: tras
  `call glifo_gota / ex de,hl` se sumaba `e2_dx` con
  `ld hl,params_ram+29`, pisando HL; `toca_pixel` leía el
  sprite desde params_ram+29. En pantallas 3 y 8 (e2_dx=0) el
  índice era el glifo 0, vacío: la gota nunca mataba. En la 1
  (e2_dx=254) leía bits ajenos y mataba solo a veces. Ahora
  e2_dx se suma antes y BC se guarda alrededor de glifo_gota.
  Salpicadura sigue sin matar.
- Atracción: la tecla hacía `jp titulo`; ahora salta a
  `.ti_empieza`, el mismo código de empezar partida del título
  (pantalla 1, 5 vidas), como dice PULSE UNA TECLA PARA
  COMENZAR. ENTER sigue alternando música sin salir.
- Cucaracha: el BASIC 2500 la imprime en w=dw+1 antes de girar
  (y en iw-1 a la izquierda, eso ya estaba). El ASM retrocedía
  el mismo tick y su máximo era dw. Ahora se queda un paso en
  dw+1 con sprite de izquierda, como el original, en las
  pantallas 1, 4, 5, 6 y 7 (las que tienen cucaracha); las
  celdas del extremo son fondo vacío, sin pared.
- Binario 32.758 bytes (32768..65525, margen 10); TAP 39.847
  bytes; HTML 568.702 bytes.
- Verificado `verify44.mjs` OK (JSSpeccy móvil 390x844, toque
  real en JUGAR, poke/peek solo en la verificación): los tres
  fallos reproducidos antes (gota en caída natural en pantalla
  3 no mataba, tecla en atracción volvía al título, cucaracha
  máximo dw) y corregidos después (roce dx=11 no mata,
  contacto dx=7 mata 5->4, salpicadura no mata; tecla en
  atracción empieza partida; cucaracha w iw-1..dw+1 y píxel
  exacto en las cinco pantallas). `verify43.mjs` sigue OK:
  seis peligros roce/contacto, TEST y velocidad 75 px/s.
  Capturas atraccion-*, gota-mata y cucaracha-pant* en
  your_files.
- No subido a GitHub en esta ronda; enlaces pendientes de
  regenerar al entregar.

## Bombillas al píxel y silueta sobre objetos (17-12-2026)

- Esteban confirmó que las bombillas también tienen que
  encenderse al píxel. Antes `recoger_bombilla` escaneaba solo
  la fila de celdas sobre la cabeza (jy-1): se encendía al rozar
  la celda sin tocar píxeles (jpy=88, 1 px bajo la bombilla) y
  no detectaba el contacto real con la cabeza en la fila de la
  bombilla (jpy=84). Ahora escanea 3 filas desde (jpy-1)/8 y
  exige solape de píxeles con `toca_pixel` (glifo bombilla).
  Encendida: parpadea 3 veces, queda INK 6 BRIGHT, suma una vez.
- Para caber con margen 10: las variables de parámetros de
  pantalla son alias `equ` de `params_ram` y se borró el bloque
  que las desempaquetaba a celdas propias (~140 bytes libres).
- Silueta sobre objetos: la máscara de Johnny se dilata 1 px en
  todas direcciones en el generador (sprite y atributos sin
  cambios), así al pasar por delante de un objeto se ve su
  contorno negro recortado y no se mezcla con él. Ladrillos:
  colisión y gráfico sin cambios; solo el contorno recorta 1 px
  al pasar y el fondo se restaura al salir.
- Binario 32.636 bytes (32768..65403, margen 132); TAP 39.725
  bytes; HTML 568.538 bytes.
- Verificado `verify45.mjs` (roce no enciende, contacto enciende
  y puntúa una vez, queda INK 6 BRIGHT), capturas antes/después
  silueta-antes/despues-zoom en your_files, y regresión
  `verify44.mjs` + `verify43.mjs` OK.
- No subido a GitHub; pendiente prueba en el móvil de Esteban.

## Rayo pantalla 9 apagado 0,5 s más (18-12-2026)

- Esteban: en la última pantalla el rayo/láser de climatización
  debe estar desconectado 0,5 s más, porque si no Johnny no
  puede pasar cogiendo la bombilla y siempre lo matan.
- Ciclo medido antes en emulador: encendido 1,20 s (e3_g<10,
  10 pasos de enemigo de 6 frames) y apagado 1,32 s (g=10..20,
  11 pasos, reinicio en 21). Ahora el reinicio es en 25:
  apagado g=10..24, 15 pasos = 90 frames = 1,80 s medidos
  (1,79/1,80), +0,48 s; la granularidad del paso de enemigo
  es 6 frames (0,12 s), así que es el +0,5 s pedido.
  Encendido sin cambio (1,19-1,21 s medidos), rayo continuo
  esfera a esfera (verde 144 encendido, 0 apagado).
- Travesía guionizada en modo normal: desde el suelo a la
  izquierda del rayo, al empezar la fase apagada Johnny corre,
  salta bajo la bombilla (col 10, fila 11), la coge (puntos 1)
  y cruza hasta x=119 en 1,35 s sin morir: antes esa misma
  travesía no cabía en los 1,32 s apagados.
- Binario 32.636 bytes (margen 132, mismo tamaño: solo cambia
  la constante); TAP 39.725 bytes; HTML 568.538 bytes.
- Verificado `verify47.mjs` OK y regresión
  `verify45.mjs`/`verify44.mjs`/`verify43.mjs` OK.
- No subido a GitHub en esta ronda (subida pausada, se retomará
  con esta versión); pendiente prueba en el móvil de Esteban.
