// Généré par tool/gen_web.py depuis agent/web/index.html : ne pas modifier.
// Web app pour l'iPhone, servie par l'agent sur http://<ordinateur>:47800/
// ignore_for_file: lines_longer_than_80_chars

const webAppHtml = r'''<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover, user-scalable=no">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="L House">
<meta name="theme-color" content="#0d0d10">
<link rel="apple-touch-icon" href="/app/icon.png">
<link rel="manifest" href="/app/manifest.json">
<title>L House</title>
<style>
  :root {
    --bg: #0d0d10; --surface: rgba(255,255,255,.07); --surface-hi: rgba(255,255,255,.14);
    --border: rgba(255,255,255,.08); --text: #fff; --muted: #8e8e93; --blue: #0a84ff;
    --red: #ff453a; --green: #30d158;
    --safe-top: env(safe-area-inset-top); --safe-bottom: env(safe-area-inset-bottom);
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  html, body { margin: 0; height: 100%; background: var(--bg); color: var(--text);
    font: 16px -apple-system, BlinkMacSystemFont, "SF Pro Text", system-ui, sans-serif;
    -webkit-user-select: none; user-select: none; overscroll-behavior: none; }
  body { background: radial-gradient(120% 60% at 50% 0%, #1d2233 0%, var(--bg) 70%) fixed; }
  button { font: inherit; color: inherit; border: 0; background: none; cursor: pointer; }
  input { font: inherit; }
  .hidden { display: none !important; }

  header { padding: calc(var(--safe-top) + 14px) 20px 6px; }
  h1 { margin: 0; font-size: 34px; font-weight: 800; letter-spacing: -.5px; }
  .sub { color: var(--muted); font-size: 15px; margin-top: 2px; }
  h2 { font-size: 20px; margin: 22px 20px 10px; }
  main { padding-bottom: calc(var(--safe-bottom) + 90px); }

  .card { background: var(--surface); border: 1px solid var(--border); border-radius: 18px;
    margin: 0 16px 10px; overflow: hidden; }
  .row { display: flex; align-items: center; gap: 12px; padding: 13px 16px; min-height: 52px; }
  .row + .row { border-top: 1px solid var(--border); }
  .row .grow { flex: 1; min-width: 0; }
  .row .name { font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .row .detail { color: var(--muted); font-size: 13px; margin-top: 2px; }
  .check { color: var(--blue); font-weight: 700; }
  .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; margin: 0 16px; }
  .tile { background: var(--surface); border: 1px solid var(--border); border-radius: 18px;
    padding: 16px; text-align: left; min-height: 96px; display: flex; flex-direction: column;
    justify-content: space-between; }
  .tile .ic { font-size: 26px; }
  .tile.danger .ic { color: var(--red); }
  .tile:active, .row.tap:active { background: var(--surface-hi); }
  .btn { display: block; width: calc(100% - 32px); margin: 0 16px 10px; padding: 15px;
    border-radius: 14px; background: var(--blue); font-weight: 700; text-align: center; }
  .btn.ghost { background: var(--surface); }
  .bar { height: 5px; border-radius: 3px; background: var(--surface-hi); margin-top: 6px; overflow: hidden; }
  .bar > div { height: 100%; background: var(--blue); width: 0; }
  .switch { width: 51px; height: 31px; border-radius: 16px; background: #39393d; position: relative;
    transition: background .2s; flex: none; }
  .switch::after { content: ""; position: absolute; top: 2px; left: 2px; width: 27px; height: 27px;
    border-radius: 50%; background: #fff; transition: transform .2s; }
  .switch.on { background: var(--green); }
  .switch.on::after { transform: translateX(20px); }
  .empty { color: var(--muted); margin: 0 20px; font-size: 15px; }

  nav { position: fixed; left: 0; right: 0; bottom: 0; display: flex;
    padding: 6px 0 calc(var(--safe-bottom) + 4px); background: rgba(20,20,24,.82);
    -webkit-backdrop-filter: blur(20px); backdrop-filter: blur(20px);
    border-top: 1px solid var(--border); z-index: 5; }
  nav button { flex: 1; display: flex; flex-direction: column; align-items: center; gap: 2px;
    font-size: 11px; color: #636366; padding: 4px 0; }
  nav button .ic { font-size: 22px; line-height: 26px; }
  nav button.active { color: #fff; }

  /* Écran du PC */
  #screen-wrap { position: relative; margin: 0 8px; border-radius: 12px; overflow: hidden;
    background: #000; touch-action: none; }
  #screen { display: block; width: 100%; height: auto; min-height: 160px; pointer-events: none; }
  #screen-msg { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center;
    color: var(--muted); font-size: 15px; text-align: center; padding: 20px; }
  .toolbar { display: flex; gap: 8px; margin: 10px 8px; flex-wrap: wrap; }
  .toolbar button { flex: 1; min-width: 64px; padding: 11px 6px; border-radius: 12px;
    background: var(--surface); border: 1px solid var(--border); font-size: 14px; font-weight: 600; }
  .toolbar button.on { background: var(--blue); }
  #kbd { position: fixed; left: -100px; top: 0; width: 10px; height: 10px; opacity: 0; }
  .chips { display: flex; gap: 8px; margin: 0 16px 10px; overflow-x: auto; }
  .chip { padding: 8px 14px; border-radius: 18px; background: var(--surface); white-space: nowrap;
    font-size: 14px; font-weight: 600; }
  .chip.on { background: #fff; color: #000; }
  body.fullscreen header, body.fullscreen nav, body.fullscreen .chips { display: none; }
  body.fullscreen #screen-wrap { margin: calc(var(--safe-top)) 0 0; border-radius: 0; }

  /* Connexion */
  #login { padding: calc(var(--safe-top) + 60px) 24px 24px; text-align: center; }
  #login img { width: 84px; height: 84px; border-radius: 20px; }
  #login input { width: 100%; padding: 15px; border-radius: 14px; border: 1px solid var(--border);
    background: var(--surface); color: #fff; text-align: center; letter-spacing: 3px; margin: 22px 0 12px;
    -webkit-user-select: text; user-select: text; }
  #login .btn { width: 100%; margin: 0; }
  #login p { color: var(--muted); font-size: 14px; line-height: 1.4; }
  #toast { position: fixed; left: 50%; bottom: calc(var(--safe-bottom) + 84px); transform: translateX(-50%);
    background: rgba(60,60,66,.95); padding: 10px 16px; border-radius: 14px; font-size: 14px;
    max-width: 90%; text-align: center; z-index: 10; transition: opacity .3s; opacity: 0; pointer-events: none; }
  #toast.show { opacity: 1; }
</style>
</head>
<body>

<section id="login" class="hidden">
  <img src="/app/icon.png" alt="">
  <h1 style="font-size:28px;margin-top:16px">L House</h1>
  <p id="login-host"></p>
  <input id="code" inputmode="text" autocomplete="off" autocapitalize="characters" placeholder="Code de l'agent">
  <button class="btn" id="login-btn">Se connecter</button>
  <p>Le code est affiché dans L House sur l'ordinateur : Réglages › Code agent.</p>
</section>

<div id="app" class="hidden">
  <header>
    <h1 id="title">Écran</h1>
    <div class="sub" id="subtitle"></div>
  </header>
  <main>
    <!-- Écran -->
    <section data-tab="screen">
      <div class="chips" id="displays"></div>
      <div id="screen-wrap">
        <img id="screen" alt="">
        <div id="screen-msg">Connexion à l'écran…</div>
      </div>
      <div class="toolbar">
        <button id="t-kbd">⌨︎ Clavier</button>
        <button id="t-right">Clic droit</button>
        <button id="t-esc">Échap</button>
        <button id="t-full">⤢ Agrandir</button>
      </div>
      <p class="empty">Touche pour cliquer, glisse pour déplacer, appui long pour un clic droit, deux doigts pour faire défiler.</p>
      <input id="kbd" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false">
    </section>

    <!-- Partage -->
    <section data-tab="share" class="hidden">
      <p class="empty" style="margin-bottom:14px">Les fichiers envoyés arrivent dans les Téléchargements de l'ordinateur.
        Ceux qu'il t'envoie apparaissent ici : touche pour les enregistrer dans Fichiers.</p>
      <button class="btn" id="pick">Envoyer des photos ou fichiers</button>
      <input type="file" id="files" multiple class="hidden">
      <h2>À recevoir</h2>
      <div id="inbox"></div>
      <h2 id="transfers-title" class="hidden">Transferts</h2>
      <div class="card hidden" id="transfers"></div>
    </section>

    <!-- Son -->
    <section data-tab="audio" class="hidden">
      <h2>Sortie audio</h2>
      <div class="card" id="outputs"><div class="row"><div class="grow detail">Chargement…</div></div></div>
      <h2 id="bt-title" class="hidden">Bluetooth</h2>
      <div class="card hidden" id="bluetooth"></div>
    </section>

    <!-- Ordinateur -->
    <section data-tab="pc" class="hidden">
      <h2>Alimentation</h2>
      <div class="grid">
        <button class="tile" data-power="lock"><span class="ic">🔒</span><span>Verrouiller</span></button>
        <button class="tile" data-power="sleep"><span class="ic">🌙</span><span>Veille</span></button>
        <button class="tile" data-power="restart"><span class="ic">↻</span><span>Redémarrer</span></button>
        <button class="tile danger" data-power="shutdown"><span class="ic">⏻</span><span>Éteindre</span></button>
      </div>
      <h2 id="mon-title">Écrans</h2>
      <div class="card" id="monitors"></div>
      <h2>Cette web app</h2>
      <button class="btn ghost" id="logout">Se déconnecter</button>
    </section>
  </main>
  <nav>
    <button data-go="screen" class="active"><span class="ic">🖥︎</span>Écran</button>
    <button data-go="share"><span class="ic">⇅</span>Partage</button>
    <button data-go="audio"><span class="ic">♪</span>Son</button>
    <button data-go="pc"><span class="ic">⏻</span>Ordinateur</button>
  </nav>
</div>
<div id="toast"></div>

<script>
"use strict";
const $ = (s) => document.querySelector(s);
const $$ = (s) => [...document.querySelectorAll(s)];
let token = localStorage.getItem("lh.token") || "";
let phoneId = localStorage.getItem("lh.phone");
if (!phoneId) {
  phoneId = "web" + Math.random().toString(36).slice(2, 12);
  localStorage.setItem("lh.phone", phoneId);
}
const phoneName = /iPhone/.test(navigator.userAgent) ? "iPhone"
  : /iPad/.test(navigator.userAgent) ? "iPad" : "Navigateur";
let hostname = "";
let tab = "screen";

function toast(msg) {
  const t = $("#toast");
  t.textContent = msg;
  t.classList.add("show");
  clearTimeout(toast.timer);
  toast.timer = setTimeout(() => t.classList.remove("show"), 2600);
}

async function api(method, path, body) {
  const res = await fetch(path, {
    method,
    headers: { authorization: "Bearer " + token, ...(body ? { "content-type": "application/json" } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  const data = text ? JSON.parse(text) : null;
  if (res.status === 401) { logout(); throw new Error("Code incorrect"); }
  if (!res.ok) throw new Error((data && data.error) || "Erreur " + res.status);
  return data;
}

function esc(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}

function size(n) {
  if (n < 1024) return n + " o";
  const u = ["Ko", "Mo", "Go"];
  let v = n / 1024, i = 0;
  while (v >= 1024 && i < 2) { v /= 1024; i++; }
  return v.toFixed(v < 10 ? 1 : 0).replace(".", ",") + " " + u[i];
}

// ── Connexion ──────────────────────────────────────────────────────────
async function login() {
  const code = $("#code").value.trim();
  if (!code) return;
  token = code;
  try {
    const st = await api("GET", "/status");
    localStorage.setItem("lh.token", token);
    start(st);
  } catch (e) {
    token = "";
    toast(e.message);
  }
}
function logout() {
  localStorage.removeItem("lh.token");
  token = "";
  stopStream();
  $("#app").classList.add("hidden");
  $("#login").classList.remove("hidden");
}
$("#login-btn").onclick = login;
$("#code").onkeydown = (e) => { if (e.key === "Enter") login(); };
$("#logout").onclick = logout;

function start(st) {
  hostname = st.hostname || location.hostname;
  $("#login").classList.add("hidden");
  $("#app").classList.remove("hidden");
  go(tab);
}

// ── Onglets ────────────────────────────────────────────────────────────
const titles = { screen: "Écran", share: "Partage", audio: "Son", pc: "Ordinateur" };
function go(name) {
  tab = name;
  $$("section[data-tab]").forEach((s) => s.classList.toggle("hidden", s.dataset.tab !== name));
  $$("nav button").forEach((b) => b.classList.toggle("active", b.dataset.go === name));
  $("#title").textContent = titles[name];
  $("#subtitle").textContent = hostname;
  if (name === "screen") loadDisplays(); else stopStream();
  if (name === "share") pollInbox();
  if (name === "audio") loadAudio();
  if (name === "pc") loadMonitors();
}
$$("nav button").forEach((b) => (b.onclick = () => go(b.dataset.go)));

// Flux vidéo seulement quand l'écran est visible (moins de charge sur le PC).
document.addEventListener("visibilitychange", () => {
  if (document.hidden) stopStream();
  else if (token && tab === "screen") startStream();
});

// ── Écran et contrôle ──────────────────────────────────────────────────
let displays = [], displayId = null, ws = null;

async function loadDisplays() {
  try {
    displays = (await api("GET", "/displays")).filter((d) => d.active);
    displays.sort((a, b) => (b.primary ? 1 : 0) - (a.primary ? 1 : 0));
    if (!displays.some((d) => d.id === displayId)) displayId = displays[0] && displays[0].id;
    $("#displays").innerHTML = displays.length > 1 ? displays.map((d) =>
      `<button class="chip ${d.id === displayId ? "on" : ""}" data-id="${esc(d.id)}">${esc(d.name)}</button>`).join("") : "";
    $$("#displays .chip").forEach((c) => (c.onclick = () => { displayId = c.dataset.id; loadDisplays(); }));
    startStream();
  } catch (e) {
    $("#screen-msg").textContent = e.message;
  }
}

function startStream() {
  if (!displayId) return;
  const w = Math.min(1600, Math.round(window.innerWidth * (window.devicePixelRatio || 2)));
  const img = $("#screen");
  $("#screen-msg").classList.remove("hidden");
  $("#screen-msg").textContent = "Connexion à l'écran…";
  img.onload = () => $("#screen-msg").classList.add("hidden");
  img.onerror = () => { $("#screen-msg").classList.remove("hidden"); $("#screen-msg").textContent = "Écran indisponible"; };
  img.src = `/displays/${encodeURIComponent(displayId)}/stream?w=${w}&fps=15&q=60&token=${encodeURIComponent(token)}&t=${Date.now()}`;
  openSocket();
}
function stopStream() {
  const img = $("#screen");
  img.removeAttribute("src");
  img.src = "data:image/gif;base64,R0lGODlhAQABAAAAACw=";
  if (ws) { ws.close(); ws = null; }
}

function openSocket() {
  if (ws && ws.readyState <= 1) return;
  const proto = location.protocol === "https:" ? "wss" : "ws";
  ws = new WebSocket(`${proto}://${location.host}/input/ws?token=${encodeURIComponent(token)}`);
  ws.onclose = () => { ws = null; };
}
function send(ev) {
  const msg = JSON.stringify({ display: displayId, ...ev });
  if (ws && ws.readyState === 1) ws.send(msg);
  else {
    openSocket();
    fetch("/input", { method: "POST", headers: { authorization: "Bearer " + token, "content-type": "application/json" }, body: msg });
  }
}

// Toucher : glisser = déplacer, toucher = clic, appui long = clic droit,
// deux doigts = défilement, double toucher puis glisser = sélection.
const wrap = $("#screen-wrap");
let touch = null, lastTap = 0, rightNext = false;
function norm(t) {
  const r = wrap.getBoundingClientRect();
  return { x: Math.min(1, Math.max(0, (t.clientX - r.left) / r.width)),
           y: Math.min(1, Math.max(0, (t.clientY - r.top) / r.height)) };
}
wrap.addEventListener("touchstart", (e) => {
  e.preventDefault();
  if (e.touches.length === 2) {
    if (touch && touch.long) clearTimeout(touch.long);
    touch = { scroll: true, y: (e.touches[0].clientY + e.touches[1].clientY) / 2, acc: 0 };
    return;
  }
  const p = norm(e.touches[0]);
  const now = Date.now();
  const drag = now - lastTap < 300; // double toucher : maintenir le clic
  touch = { start: p, sx: e.touches[0].clientX, sy: e.touches[0].clientY, moved: false, drag, t: now };
  send({ type: "move", ...p });
  if (drag) send({ type: "down", button: "left" });
  touch.long = setTimeout(() => {
    if (touch && !touch.moved && !touch.drag) {
      send({ type: "click", button: "right" });
      touch.done = true;
      if (navigator.vibrate) navigator.vibrate(10);
    }
  }, 550);
}, { passive: false });

let lastMove = 0;
wrap.addEventListener("touchmove", (e) => {
  e.preventDefault();
  if (!touch) return;
  if (touch.scroll && e.touches.length >= 2) {
    const y = (e.touches[0].clientY + e.touches[1].clientY) / 2;
    touch.acc += touch.y - y;
    touch.y = y;
    const notches = Math.trunc(touch.acc / 30);
    if (notches) { send({ type: "scroll", delta: -notches }); touch.acc -= notches * 30; }
    return;
  }
  const t = e.touches[0];
  if (Math.hypot(t.clientX - touch.sx, t.clientY - touch.sy) > 8) touch.moved = true;
  const now = Date.now();
  if (now - lastMove < 30) return;
  lastMove = now;
  send({ type: "move", ...norm(t) });
}, { passive: false });

wrap.addEventListener("touchend", (e) => {
  e.preventDefault();
  if (!touch) return;
  clearTimeout(touch.long);
  if (touch.scroll) { if (e.touches.length === 0) touch = null; return; }
  if (touch.drag) {
    send({ type: "up", button: "left" });
  } else if (!touch.moved && !touch.done) {
    send({ type: "click", button: rightNext ? "right" : "left" });
    if (rightNext) { rightNext = false; $("#t-right").classList.remove("on"); }
    lastTap = Date.now();
  }
  touch = null;
}, { passive: false });

$("#t-right").onclick = () => { rightNext = !rightNext; $("#t-right").classList.toggle("on", rightNext); };
$("#t-esc").onclick = () => send({ type: "key", vk: 0x1b });
$("#t-full").onclick = () => {
  document.body.classList.toggle("fullscreen");
  $("#t-full").classList.toggle("on", document.body.classList.contains("fullscreen"));
};

// Clavier : champ caché qui garde toujours un caractère pour détecter l'effacement.
const kbd = $("#kbd");
$("#t-kbd").onclick = () => { kbd.value = " "; kbd.focus(); };
kbd.addEventListener("input", () => {
  const v = kbd.value;
  if (v.length === 0) send({ type: "key", vk: 0x08 });
  else if (v.length > 1) send({ type: "text", text: v.slice(1) });
  kbd.value = " ";
});
kbd.addEventListener("keydown", (e) => {
  if (e.key === "Enter") { e.preventDefault(); send({ type: "key", vk: 0x0d }); }
});

// ── Partage ────────────────────────────────────────────────────────────
const transfers = [];
function renderTransfers() {
  $("#transfers").classList.toggle("hidden", !transfers.length);
  $("#transfers-title").classList.toggle("hidden", !transfers.length);
  $("#transfers").innerHTML = transfers.map((t) => `
    <div class="row"><div class="grow">
      <div class="name">${esc(t.name)}</div>
      <div class="detail">${t.error ? esc(t.error) : t.done ? (t.incoming ? "Reçu" : "Envoyé") : size(t.sent) + " sur " + size(t.total)}</div>
      ${t.done || t.error ? "" : `<div class="bar"><div style="width:${t.total ? (100 * t.sent / t.total).toFixed(1) : 0}%"></div></div>`}
    </div></div>`).join("");
}

$("#pick").onclick = () => $("#files").click();
$("#files").onchange = async () => {
  const list = [...$("#files").files];
  $("#files").value = "";
  for (const f of list) await upload(f);
};

function upload(file) {
  const t = { name: file.name, total: file.size, sent: 0 };
  transfers.unshift(t);
  renderTransfers();
  return new Promise((resolve) => {
    const xhr = new XMLHttpRequest();
    xhr.open("POST", `/files?name=${encodeURIComponent(file.name)}&from=${encodeURIComponent(phoneName)}`);
    xhr.setRequestHeader("authorization", "Bearer " + token);
    xhr.upload.onprogress = (e) => { t.sent = e.loaded; renderTransfers(); };
    xhr.onload = () => {
      if (xhr.status < 400) { t.done = true; toast("« " + file.name + " » envoyé"); }
      else { try { t.error = JSON.parse(xhr.responseText).error; } catch (_) { t.error = "Erreur " + xhr.status; } }
      renderTransfers();
      resolve();
    };
    xhr.onerror = () => { t.error = "Envoi interrompu"; renderTransfers(); resolve(); };
    xhr.send(file);
  });
}

let inboxTimer = null;
async function pollInbox() {
  clearTimeout(inboxTimer);
  if (tab !== "share" || !token) return;
  try {
    const files = await api("GET", `/files/inbox?phone=${phoneId}&name=${encodeURIComponent(phoneName)}`);
    $("#inbox").innerHTML = files.length ? `<div class="card">${files.map((f) => `
      <div class="row tap" data-id="${esc(f.id)}" data-name="${esc(f.name)}">
        <div style="font-size:26px">⬇︎</div>
        <div class="grow"><div class="name">${esc(f.name)}</div><div class="detail">${size(f.size)} · touche pour enregistrer</div></div>
      </div>`).join("")}</div>`
      : `<p class="empty">Rien pour l'instant. Depuis l'ordinateur, onglet Partage, choisis « ${esc(phoneName)} ».</p>`;
    $$("#inbox .row").forEach((r) => (r.onclick = () => receive(r.dataset.id, r.dataset.name)));
  } catch (e) {
    $("#inbox").innerHTML = `<p class="empty">${esc(e.message)}</p>`;
  }
  inboxTimer = setTimeout(pollInbox, 4000);
}

async function receive(id, name) {
  const t = { name, incoming: true, total: 0, sent: 0 };
  transfers.unshift(t);
  renderTransfers();
  try {
    const res = await fetch(`/files/inbox/${id}?phone=${phoneId}`, { headers: { authorization: "Bearer " + token } });
    if (!res.ok) throw new Error("Fichier indisponible");
    t.total = +res.headers.get("content-length") || 0;
    const reader = res.body.getReader();
    const chunks = [];
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      chunks.push(value);
      t.sent += value.length;
      renderTransfers();
    }
    const blob = new Blob(chunks, { type: res.headers.get("content-type") || "application/octet-stream" });
    const file = new File([blob], name, { type: blob.type });
    // iPhone : feuille de partage (« Enregistrer dans Fichiers », Photos…),
    // sinon téléchargement classique.
    if (navigator.canShare && navigator.canShare({ files: [file] })) {
      try { await navigator.share({ files: [file] }); } catch (_) {}
    } else {
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob);
      a.download = name;
      document.body.appendChild(a);
      a.click();
      setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 30000);
    }
    await api("DELETE", `/files/inbox/${id}?phone=${phoneId}`);
    t.done = true;
  } catch (e) {
    t.error = e.message;
  }
  renderTransfers();
  pollInbox();
}

// ── Son ────────────────────────────────────────────────────────────────
async function loadAudio() {
  try {
    const a = await api("GET", "/audio");
    $("#outputs").innerHTML = (a.outputs || []).map((o) => `
      <div class="row tap" data-id="${esc(o.id)}"><div class="grow name">${esc(o.name)}</div>
      ${o.default ? '<span class="check">✓</span>' : ""}</div>`).join("") ||
      '<div class="row"><div class="detail">Aucune sortie</div></div>';
    $$("#outputs .row[data-id]").forEach((r) => (r.onclick = async () => {
      try { await api("POST", "/audio/output", { id: r.dataset.id }); loadAudio(); } catch (e) { toast(e.message); }
    }));
    const bt = (a.bluetooth || []).filter((b) => b.kind !== "other");
    $("#bt-title").classList.toggle("hidden", !bt.length);
    $("#bluetooth").classList.toggle("hidden", !bt.length);
    $("#bluetooth").innerHTML = bt.map((b) => `
      <div class="row"><div class="grow"><div class="name">${esc(b.name)}</div>
      <div class="detail">${b.connected ? "Connecté" : "Déconnecté"}</div></div>
      <div class="switch ${b.connected ? "on" : ""}" data-addr="${esc(b.address)}" data-on="${b.connected}"></div></div>`).join("");
    $$("#bluetooth .switch").forEach((s) => (s.onclick = async () => {
      const on = s.dataset.on !== "true";
      s.classList.toggle("on", on);
      try { await api("POST", `/bluetooth/${encodeURIComponent(s.dataset.addr)}/${on ? "connect" : "disconnect"}`, {}); }
      catch (e) { toast(e.message); }
      loadAudio();
    }));
  } catch (e) {
    $("#outputs").innerHTML = `<div class="row"><div class="detail">${esc(e.message)}</div></div>`;
  }
}

// ── Ordinateur ─────────────────────────────────────────────────────────
const powerLabels = { lock: "Verrouiller", sleep: "Mettre en veille", restart: "Redémarrer", shutdown: "Éteindre" };
$$("[data-power]").forEach((b) => (b.onclick = async () => {
  const a = b.dataset.power;
  if (a !== "lock" && !confirm(powerLabels[a] + " l'ordinateur ?")) return;
  try { await api("POST", "/power/" + a, {}); toast(powerLabels[a] + " : c'est fait"); } catch (e) { toast(e.message); }
}));

async function loadMonitors() {
  try {
    const list = await api("GET", "/displays");
    $("#monitors").innerHTML = list.map((d) => `
      <div class="row"><div class="grow"><div class="name">${esc(d.name)}</div>
      <div class="detail">${d.active && d.width ? `${d.width} × ${d.height} · ${d.hz} Hz` : "Éteint"}</div></div>
      <div class="switch ${d.active ? "on" : ""}" data-id="${esc(d.id)}" data-on="${d.active}"></div></div>`).join("");
    $$("#monitors .switch").forEach((s) => (s.onclick = async () => {
      const on = s.dataset.on !== "true";
      s.classList.toggle("on", on);
      try { await api("POST", `/displays/${encodeURIComponent(s.dataset.id)}/${on ? "enable" : "disable"}`, {}); }
      catch (e) { toast(e.message); }
      setTimeout(loadMonitors, 1500);
    }));
  } catch (e) {
    $("#monitors").innerHTML = `<div class="row"><div class="detail">${esc(e.message)}</div></div>`;
  }
}

// ── Démarrage ──────────────────────────────────────────────────────────
$("#login-host").textContent = location.host;
(async () => {
  if (!token) { $("#login").classList.remove("hidden"); return; }
  try { start(await api("GET", "/status")); }
  catch (_) { if (!token) return; $("#login").classList.remove("hidden"); }
})();
</script>
</body>
</html>
''';

const webAppIconBase64 =
    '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';
