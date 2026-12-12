#!/usr/bin/env python3
"""HTML autocontenido JSSpeccy 3 + TAP CM (adaptado del proyecto anterior)."""
import base64, json, pathlib

def build(EMU, TAP, OUT):
    def b64(p): return base64.b64encode(pathlib.Path(p).read_bytes()).decode()

    files = {}
    for p in sorted((EMU / "roms").glob("*.rom")):
        files[f"roms/{p.name}"] = b64(p)
    for p in sorted((EMU / "tapeloaders").glob("*.szx")):
        files[f"tapeloaders/{p.name}"] = b64(p)
    files["johnny-chispas-pixel.tap"] = b64(TAP)

    wasm_b64 = b64(EMU / "jsspeccy-core.wasm")
    worker_src = (EMU / "jsspeccy-worker.js").read_text()
    # Worker preamble: serve the embedded WASM core instead of fetching it.
    worker_preamble = (
        "const __WASM_B64=" + json.dumps(wasm_b64) + ";\n"
        "const __origFetch=self.fetch.bind(self);\n"
        "self.fetch=(u,o)=>{const s=String(u&&u.url?u.url:u);"
        "if(s.endsWith('jsspeccy-core.wasm')){"
        "const bin=atob(__WASM_B64);const buf=new Uint8Array(bin.length);"
        "for(let i=0;i<bin.length;i++)buf[i]=bin.charCodeAt(i);"
        "return Promise.resolve(new Response(buf,{headers:{'Content-Type':'application/wasm'}}));}"
        "return __origFetch(u,o);};\n"
    )
    worker_full = worker_preamble + worker_src
    jsspeccy_js = (EMU / "jsspeccy.js").read_text()
    # Inline script has no src; use page URL as base for relative resource URLs
    # (all such fetches are intercepted and served from embedded data).
    # JSSpeccy crea el AudioContext de forma asíncrona (tras cargar
    # ROM/cinta) y nunca llama a resume(): en Chrome móvil queda
    # suspendido y no suena nada. Forzamos resume() al crearlo.
    jsspeccy_js = jsspeccy_js.replace(
        'this.audioContext=new e({latencyHint:"interactive"})',
        'this.audioContext=new e({latencyHint:"interactive"}),'
        'window.__registrarAudio&&window.__registrarAudio(this.audioContext)')
    assert "document.currentScript.src" in jsspeccy_js
    jsspeccy_js = jsspeccy_js.replace("document.currentScript.src", "location.href")

    html = """<!DOCTYPE html>
    <html lang="es">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
    <title>Johnny Chispas píxel — ZX Spectrum</title>
    <style>
      body{margin:0;background:#111;color:#eee;font-family:system-ui,sans-serif;text-align:center;
           -webkit-user-select:none;user-select:none;-webkit-tap-highlight-color:transparent}
      h1{font-size:20px;margin:10px 0 2px}
      p.sub{margin:0 0 8px;color:#aaa;font-size:13px}
      #wrap{display:flex;justify-content:center}
      #jsspeccy{max-width:100vw}
      #jsspeccy canvas{max-width:100vw;height:auto}
      #start{font-size:22px;padding:16px 42px;margin:18px;border:0;border-radius:12px;
             background:#d00;color:#fff;font-weight:bold;cursor:pointer}
      #controls{display:none;flex-wrap:wrap;justify-content:space-between;align-items:center;
                max-width:640px;margin:10px auto;padding:0 12px;gap:10px}
      #row2,#row3{flex-basis:100%;display:flex;gap:6px;align-items:stretch;min-width:0}
      #test{flex:1;font-size:18px;padding:14px 0;background:#153;border-color:#2a6}
      #musica{flex:1.2;font-size:18px;padding:14px 0;background:#335;border-color:#66a}
      #reiniciar{flex:1.4;font-size:18px;padding:14px 0;background:#530;border-color:#a62}
      .num{flex:1 1 0;min-width:0;font-size:16px;padding:14px 0}
      .btn{flex:1;min-width:0;box-sizing:border-box;font-size:26px;padding:26px 0;border-radius:14px;border:2px solid #555;
           background:#222;color:#fff;touch-action:none}
      .btn:active{background:#d00}
      #jump{flex:1.2;background:#333}
      p.keys{color:#aaa;font-size:13px;margin:6px 12px 20px}
    </style>
    </head>
    <body>
    <h1>JOHNNY CHISPAS <small>píxel a píxel</small></h1>
    <p class="sub">Juego de Esteban Porqueras (2008), versión en código máquina Z80 · ZX Spectrum 48K · JSSpeccy 3</p>
    <button id="start">▶ JUGAR</button>
    <div id="wrap"><div id="jsspeccy"></div></div>
    <div id="controls">
      <button class="btn" data-key="79" data-name="o">◀ O</button>
      <button class="btn" id="jump" data-key="81" data-name="q">▲ Q SALTAR</button>
      <button class="btn" data-key="80" data-name="p">P ▶</button>
      <div id="row2">
        <button class="btn" id="test" data-key="84" data-name="t" data-caps="1">TEST</button>
        <button class="btn" id="reiniciar" data-key="82" data-name="r">REINICIAR</button>
        <button class="btn" id="musica" data-key="13" data-name="enter">MÚSICA</button>
      </div>
      <div id="row3">
        <button class="btn num" data-key="49" data-name="1" data-caps="1">1</button><button class="btn num" data-key="50" data-name="2" data-caps="1">2</button><button class="btn num" data-key="51" data-name="3" data-caps="1">3</button><button class="btn num" data-key="52" data-name="4" data-caps="1">4</button><button class="btn num" data-key="53" data-name="5" data-caps="1">5</button><button class="btn num" data-key="54" data-name="6" data-caps="1">6</button><button class="btn num" data-key="55" data-name="7" data-caps="1">7</button><button class="btn num" data-key="56" data-name="8" data-caps="1">8</button><button class="btn num" data-key="57" data-name="9" data-caps="1">9</button>
      </div>
    </div>
    <p class="keys">Controles: <b>O</b> izquierda · <b>P</b> derecha · <b>Q</b> saltar.
    En la pantalla de título pulsa cualquier tecla (o un botón) para empezar.
    Botón <b>TEST</b> en el título (CAPS SHIFT+T): modo invencible ON/OFF · botones <b>1-9</b> (CAPS SHIFT+1-9): empezar en esa pantalla ·
    botón <b>REINICIAR</b> durante la partida: volver a la pantalla de inicio (conserva TEST ON/OFF) ·
    botón <b>MÚSICA</b> (tecla ENTER): melodía ON/OFF en el título y durante la partida.
    En ordenador usa el teclado físico O / P / Q / R / ENTER, y SHIFT+T / SHIFT+1-9 en el título.</p>

    <script>
    "use strict";
    // --- Embedded files (ROMs, tape loaders, game TAP) served via fetch interception ---
    const __FILES = __FILES_JSON__;
    function __b64buf(s){const bin=atob(s);const buf=new Uint8Array(bin.length);
      for(let i=0;i<bin.length;i++)buf[i]=bin.charCodeAt(i);return buf;}
    const __origFetch = window.fetch.bind(window);
    window.fetch = function(u, o){
      const s = String(u && u.url ? u.url : u);
      for (const name in __FILES){
        if (s.endsWith(name)){
          return Promise.resolve(new Response(__b64buf(__FILES[name]),
            {headers:{'Content-Type':'application/octet-stream'}}));
        }
      }
      return __origFetch(u, o);
    };
    // --- Embedded worker (with embedded WASM core) ---
    const __WORKER_SRC = __WORKER_JSON__;
    const __OrigWorker = window.Worker;
    window.Worker = function(url, opts){
      if (String(url).includes('jsspeccy-worker')){
        const blob = new Blob([__WORKER_SRC], {type:'text/javascript'});
        return new __OrigWorker(URL.createObjectURL(blob), opts);
      }
      return new __OrigWorker(url, opts);
    };
    </script>
    <p class="keys" id="audiostate">🔇 Sonido: pulsa ▶ JUGAR para activarlo</p>
    <script>
    // --- Desbloqueo de audio móvil ---
    // Chrome/WhatsApp suspenden el AudioContext si no se crea/resume
    // dentro de un gesto. Registramos todos los contextos, los
    // reanudamos en cada toque/clic/tecla y mostramos el estado.
    window.__audioContexts = [];
    window.__registrarAudio = function(ctx){
      if (!window.__audioContexts.includes(ctx)) {
        window.__audioContexts.push(ctx);
        ctx.addEventListener && ctx.addEventListener('statechange', window.__actualizarAudio);
      }
      window.__desbloquearAudio();
    };
    window.__actualizarAudio = function(){
      const el = document.getElementById('audiostate');
      if (!el) return;
      const ok = window.__audioContexts.some(c => c.state === 'running');
      el.textContent = ok ? '🔊 Sonido activado · botón MÚSICA: melodía ON/OFF'
                          : '🔇 Sonido bloqueado: toca ▶ JUGAR o cualquier botón';
    };
    window.__desbloquearAudio = function(){
      for (const ctx of window.__audioContexts) {
        if (ctx.state === 'suspended' && ctx.resume) ctx.resume().then(window.__actualizarAudio).catch(()=>{});
      }
      window.__actualizarAudio();
    };
    ['pointerdown','touchstart','click','keydown'].forEach(ev =>
      document.addEventListener(ev, window.__desbloquearAudio, true));
    </script>
    <script>
    __JSSPECCY_JS__
    </script>
    <script>
    "use strict";
    const container = document.getElementById('jsspeccy');
    let emu = null;
    function startEmu(){
      if (emu) return;
      // Crear y reanudar un AudioContext SÍNCRONO dentro del gesto
      // JUGAR: da activación de usuario a la página para que el
      // contexto de JSSpeccy (creado luego, asíncrono) no nazca
      // suspendido en Chrome móvil / navegador de WhatsApp.
      try {
        const AC = window.AudioContext || window.webkitAudioContext;
        if (AC) {
          const unlock = new AC();
          window.__registrarAudio(unlock);
          const buf = unlock.createBuffer(1, 1, 22050);
          const src = unlock.createBufferSource();
          src.buffer = buf; src.connect(unlock.destination); src.start(0);
          if (unlock.resume) unlock.resume();
        }
      } catch(e) {}
      let intentos = 0;
      const reintento = setInterval(() => {
        window.__desbloquearAudio();
        if (++intentos > 40 || window.__audioContexts.some(c => c.state === 'running' && window.__audioContexts.length > 1))
          clearInterval(reintento);
      }, 250);
      document.getElementById('start').style.display = 'none';
      document.getElementById('controls').style.display = 'flex';
      emu = JSSpeccy(container, {
        machine: 48,
        autoStart: true,
        autoLoadTapes: true,
        openUrl: 'johnny-chispas-pixel.tap',
        sandbox: true,
        zoom: (window.innerWidth >= 700 ? 2 : 1)
      });
    }
    document.getElementById('start').addEventListener('click', startEmu);
    if (location.search.includes('auto')) startEmu();

    // Touch controls -> synthetic Spectrum key events (JSSpeccy reads evt.keyCode)
    function sendKey(keyCode, name, down){
      const evt = new KeyboardEvent(down ? 'keydown' : 'keyup',
        {key:name, code:(/^[0-9]$/.test(name)?'Digit'+name:'Key'+name.toUpperCase()), bubbles:true, cancelable:true});
      Object.defineProperty(evt, 'keyCode', {get:()=>keyCode});
      Object.defineProperty(evt, 'which', {get:()=>keyCode});
      (container.querySelector('canvas') || container).dispatchEvent(evt);
    }
    document.querySelectorAll('.btn').forEach(btn=>{
      const code = parseInt(btn.dataset.key, 10), name = btn.dataset.name;
      // TEST y 1-9 equivalen a CAPS SHIFT+tecla en el Spectrum
      const caps = btn.dataset.caps === '1';
      const down = e=>{e.preventDefault(); if (caps) sendKey(16, 'shift', true); sendKey(code, name, true);};
      const up   = e=>{e.preventDefault(); sendKey(code, name, false); if (caps) sendKey(16, 'shift', false);};
      btn.addEventListener('touchstart', down, {passive:false});
      btn.addEventListener('touchend', up, {passive:false});
      btn.addEventListener('touchcancel', up, {passive:false});
      btn.addEventListener('mousedown', down);
      btn.addEventListener('mouseup', up);
      btn.addEventListener('mouseleave', up);
    });
    </script>
    </body>
    </html>
    """

    html = (html.replace("__FILES_JSON__", json.dumps(files))
                .replace("__WORKER_JSON__", json.dumps(worker_full))
                .replace("__JSSPECCY_JS__", jsspeccy_js))

    out = OUT
    out.write_text(html)
    print(out, out.stat().st_size, "bytes")

