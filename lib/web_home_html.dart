// Généré par tool/gen_web.py depuis web/home.html : ne pas modifier.
// ignore_for_file: lines_longer_than_80_chars

const webHomeHtml = r'''<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover, user-scalable=no">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="L House">
<meta name="theme-color" content="#2c2c30">
<link rel="apple-touch-icon" href="/app/icon.png">
<link rel="manifest" href="/app/manifest.json">
<title>L House</title>
<style>
  :root {
    --surface: rgba(255,255,255,.071); --surface-hi: rgba(255,255,255,.141);
    --border: rgba(255,255,255,.078); --muted: #8e8e93; --grey2: #636366;
    --key: rgba(255,255,255,.122); --key-hi: rgba(255,255,255,.2);
    --blue: #0a84ff; --red: #ff453a; --green: #30d158; --yellow: #ffd60a; --indigo: #5e5ce6;
    --st: env(safe-area-inset-top); --sb: env(safe-area-inset-bottom);
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  html { background: #050505; }
  body { margin: 0; min-height: 100vh; color: #fff; overscroll-behavior-y: none;
    font: 17px -apple-system, BlinkMacSystemFont, "SF Pro Text", system-ui, sans-serif;
    -webkit-user-select: none; user-select: none;
    background:
      radial-gradient(90% 55% at 50% 0%, rgba(255,255,255,.07), rgba(255,255,255,0) 70%),
      linear-gradient(180deg, #2c2c30 0%, #141416 55%, #050505 100%) fixed; }
  button { font: inherit; color: inherit; border: 0; background: none; padding: 0; cursor: pointer; }
  svg { display: block; }
  .hidden { display: none !important; }
  .view { padding: calc(var(--st) + 8px) 0 calc(var(--sb) + 96px); min-height: 100vh; }

  /* Barre du haut façon iOS */
  .nav { display: flex; align-items: center; justify-content: space-between; height: 44px; padding: 0 12px; }
  .nav .back { display: flex; align-items: center; gap: 2px; color: var(--blue); font-size: 17px; }
  .nav .title { font-weight: 600; font-size: 17px; }
  .nav .icon-btn { width: 36px; height: 36px; display: flex; align-items: center; justify-content: center; color: var(--muted); }
  h1 { margin: 2px 20px 0; font-size: 34px; font-weight: 700; letter-spacing: .3px; }
  .sub { margin: 2px 20px 0; color: var(--muted); font-size: 15px; }
  .section { margin: 22px 20px 10px; font-size: 20px; font-weight: 700; }
  .label { margin: 26px 22px 10px; font-size: 13px; color: var(--muted); text-transform: uppercase; letter-spacing: .4px; }

  /* Scènes */
  .scenes { display: flex; gap: 8px; overflow-x: auto; padding: 14px 16px 0; scrollbar-width: none; }
  .scenes::-webkit-scrollbar { display: none; }
  .chip { display: flex; align-items: center; gap: 8px; height: 44px; padding: 0 14px; border-radius: 22px;
    background: rgba(255,255,255,.122); white-space: nowrap; font-size: 15px; font-weight: 600; flex: none; }
  .chip:active { background: rgba(255,255,255,.2); }

  /* Tuiles */
  .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 12px; padding: 0 16px; }
  .tile { height: 150px; padding: 14px; border-radius: 20px; background: var(--surface); text-align: left;
    display: flex; flex-direction: column; transition: background .22s; position: relative; }
  .tile.active { background: var(--surface-hi); }
  .tile .top { display: flex; align-items: flex-start; justify-content: space-between; }
  .tile .dot { width: 40px; height: 40px; border-radius: 50%; display: flex; align-items: center; justify-content: center;
    background: rgba(142,142,147,.15); color: #8e8e93; transition: all .22s; }
  .tile .chev { color: #48484a; padding: 4px; }
  .tile .name { margin-top: auto; font-size: 15px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .tile .st { margin-top: 2px; font-size: 12.5px; color: var(--muted); display: -webkit-box; -webkit-line-clamp: 2;
    -webkit-box-orient: vertical; overflow: hidden; }
  .tile:active { transform: scale(.97); }

  /* Listes groupées */
  .group { margin: 0 16px; background: rgba(255,255,255,.071); border-radius: 12px; overflow: hidden; }
  .group-head { margin: 22px 32px 6px; color: var(--muted); font-size: 13px; text-transform: uppercase; }
  .group-foot { margin: 6px 32px 0; color: var(--muted); font-size: 13px; }
  .row { display: flex; align-items: center; gap: 12px; padding: 0 16px; min-height: 48px; }
  .row + .row { box-shadow: inset 16px 1px 0 -15.5px rgba(84,84,88,.6); }
  .row .grow { flex: 1; min-width: 0; padding: 11px 0; }
  .row .name { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .row .detail { color: var(--muted); font-size: 13px; margin-top: 2px; }
  .row .info { color: var(--muted); font-size: 15px; }
  .row.tap:active { background: rgba(255,255,255,.08); }
  .check { color: var(--blue); }
  .switch { width: 51px; height: 31px; border-radius: 16px; background: rgba(120,120,128,.32); position: relative;
    transition: background .2s; flex: none; }
  .switch::after { content: ""; position: absolute; top: 2px; left: 2px; width: 27px; height: 27px; border-radius: 50%;
    background: #fff; transition: transform .2s; box-shadow: 0 2px 6px rgba(0,0,0,.25); }
  .switch.on { background: var(--green); }
  .switch.on::after { transform: translateX(20px); }
  .busy { opacity: .5; pointer-events: none; }

  /* Bas de page */
  .tabbar { position: fixed; left: 0; right: 0; bottom: 0; display: flex; z-index: 5;
    padding: 6px 0 calc(var(--sb) + 2px); background: rgba(20,20,22,.72);
    -webkit-backdrop-filter: blur(24px) saturate(1.6); backdrop-filter: blur(24px) saturate(1.6);
    border-top: .5px solid rgba(255,255,255,.12); }
  .tabbar button { flex: 1; display: flex; flex-direction: column; align-items: center; gap: 3px; font-size: 10.5px;
    color: var(--grey2); font-weight: 500; }
  .tabbar button.on { color: #fff; }

  /* Ordinateur */
  .hero { display: flex; flex-direction: column; align-items: center; padding: 10px 20px 0; }
  .hero .screen { width: 220px; height: 136px; border-radius: 12px; border: 6px solid #2c2c2e; background: #000;
    display: flex; align-items: center; justify-content: center; color: #48484a; overflow: hidden; }
  .hero .screen.on { background: linear-gradient(135deg, #1c3d6e, #3a2a6b); color: rgba(255,255,255,.8); }
  .hero .stand { width: 60px; height: 22px; background: #2c2c2e; clip-path: polygon(20% 0, 80% 0, 100% 100%, 0 100%); }
  .hero .devname { margin-top: 14px; font-size: 22px; font-weight: 700; }
  .hero .devstatus { color: var(--muted); margin-top: 2px; font-size: 15px; }
  .big-btn { display: flex; align-items: center; justify-content: center; gap: 8px; margin: 22px 16px 0; height: 50px; width: calc(100% - 32px); box-sizing: border-box;
    border-radius: 14px; background: #fff; color: #000; font-weight: 600; }
  .big-btn.dark { background: rgba(255,255,255,.12); color: #fff; }
  .modes { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin: 0 16px; }
  .mode { padding: 14px 8px; border-radius: 16px; background: var(--surface); display: flex; flex-direction: column;
    align-items: center; gap: 8px; font-size: 14px; font-weight: 600; color: #c7c7cc; }
  .mode.on { background: #fff; color: #000; }
  .power { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; margin: 0 16px; }
  .power button { display: flex; flex-direction: column; align-items: center; gap: 8px; font-size: 12px; color: #c7c7cc; }
  .power .circle { width: 56px; height: 56px; border-radius: 50%; background: var(--key); display: flex;
    align-items: center; justify-content: center; color: #fff; }
  .power .danger .circle { color: var(--red); }

  /* Télécommande */
  body.tv { background: #000; }
  .tv-top { display: flex; align-items: center; gap: 12px; margin: 14px 22px 0; }
  .tv-top .grow { flex: 1; color: var(--muted); font-size: 14px; }
  .rk { width: 64px; height: 64px; border-radius: 50%; background: var(--key); display: flex; align-items: center;
    justify-content: center; color: #fff; flex: none; }
  .rk.sm { width: 46px; height: 46px; }
  .rk.red { background: var(--red); }
  .rk:active, .rocker button:active, .pill:active, .dpad button:active { background: var(--key-hi); }
  .keys { display: flex; justify-content: space-between; margin: 20px 22px 0; }
  .dpad { position: relative; width: 250px; height: 250px; border-radius: 50%; background: var(--key); margin: 26px auto 0; }
  .dpad .arr { position: absolute; width: 70px; height: 70px; display: flex; align-items: center; justify-content: center;
    color: #8e8e93; border-radius: 50%; }
  .dpad .up { top: 0; left: 90px; } .dpad .down { bottom: 0; left: 90px; }
  .dpad .left { left: 0; top: 90px; } .dpad .right { right: 0; top: 90px; }
  .dpad .ok { position: absolute; left: 77px; top: 77px; width: 96px; height: 96px; border-radius: 50%;
    background: var(--key-hi); font-size: 18px; font-weight: 600; }
  .rockers { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; margin: 18px 22px 0; }
  .rocker { display: flex; align-items: center; justify-content: space-between; height: 56px; border-radius: 28px;
    background: var(--key); padding: 0 6px; }
  .rocker button { width: 44px; height: 44px; border-radius: 50%; display: flex; align-items: center; justify-content: center; }
  .rocker span { font-size: 14px; color: #c7c7cc; }
  .pills { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin: 0 22px; }
  .pill { height: 44px; border-radius: 22px; background: var(--key); font-size: 15px; font-weight: 600; }
  .pill.wide { display: block; width: calc(100% - 44px); margin: 8px 22px 0; }
  .apps { display: flex; justify-content: space-between; margin: 0 22px; }
  .apps button { display: flex; flex-direction: column; align-items: center; gap: 6px; font-size: 12px; color: #c7c7cc; }
  .apps img { width: 64px; height: 64px; border-radius: 16px; }
  .banner { margin: 16px 22px 0; padding: 14px 16px; border-radius: 16px; background: rgba(255,159,10,.15);
    color: #ffd60a; font-size: 15px; }
  .banner button { display: block; margin-top: 10px; color: #fff; font-weight: 600; }

  /* Lumière */
  .bulb { width: 120px; height: 120px; border-radius: 50%; margin: 18px auto 0; display: flex; align-items: center;
    justify-content: center; background: rgba(142,142,147,.15); color: #8e8e93; transition: all .25s; }
  .bright { margin: 26px 16px 0; height: 56px; border-radius: 16px; background: var(--key); position: relative;
    overflow: hidden; touch-action: none; }
  .bright .fill { position: absolute; inset: 0 auto 0 0; background: #fff; }
  .bright .txt { position: absolute; inset: 0; display: flex; align-items: center; padding: 0 18px; font-weight: 600;
    mix-blend-mode: difference; color: #fff; }
  .swatches { display: grid; grid-template-columns: repeat(5, 1fr); gap: 14px; margin: 0 22px; }
  .sw { aspect-ratio: 1; border-radius: 50%; border: 3px solid transparent; }
  .sw.on { border-color: #fff; }
  .whites { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin: 0 16px; }
  .white { height: 64px; border-radius: 16px; color: #000; font-weight: 600; font-size: 15px; border: 3px solid transparent; }
  .white.on { border-color: #0a84ff; }

  /* Écran du PC */
  #screen-wrap { position: relative; margin: 8px 8px 0; border-radius: 12px; overflow: hidden; background: #000; touch-action: none; }
  #screen { display: block; width: 100%; min-height: 160px; pointer-events: none; }
  #screen-msg { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; color: var(--muted); font-size: 15px; }
  .toolbar { display: flex; gap: 8px; margin: 10px 8px; }
  .toolbar button { flex: 1; padding: 11px 4px; border-radius: 12px; background: var(--key); font-size: 14px; font-weight: 600; }
  .toolbar button.on { background: var(--blue); }
  .hint { margin: 4px 20px; color: var(--muted); font-size: 14px; }
  #kbd { position: fixed; left: -100px; top: 0; width: 10px; height: 10px; opacity: 0; }
  .disp-chips { display: flex; gap: 8px; margin: 6px 8px 0; overflow-x: auto; }
  .disp-chips button { padding: 7px 13px; border-radius: 16px; background: var(--key); font-size: 14px; font-weight: 600; white-space: nowrap; }
  .disp-chips button.on { background: #fff; color: #000; }
  body.full .nav, body.full .tabbar, body.full .disp-chips, body.full .hint { display: none; }
  body.full #screen-wrap { margin: var(--st) 0 0; border-radius: 0; }

  /* Feuilles et messages */
  .sheet-bg { position: fixed; inset: 0; background: rgba(0,0,0,.4); z-index: 20; display: flex; align-items: flex-end;
    padding: 0 8px calc(var(--sb) + 8px); }
  .sheet { width: 100%; max-width: 520px; margin: 0 auto; }
  .sheet .box { background: rgba(44,44,46,.96); border-radius: 14px; overflow: hidden; }
  .sheet .head { padding: 14px 16px; text-align: center; color: var(--muted); font-size: 13px; }
  .sheet .head b { display: block; font-size: 13px; font-weight: 600; margin-bottom: 2px; }
  .sheet .act { display: block; width: 100%; height: 57px; color: var(--blue); font-size: 20px; border-top: .5px solid rgba(84,84,88,.65); }
  .sheet .act.def { font-weight: 600; }
  .sheet .act.red { color: var(--red); }
  .sheet .cancel { margin-top: 8px; font-weight: 600; border: 0; background: rgba(44,44,46,.96); border-radius: 14px; }
  .sheet input { display: block; width: calc(100% - 32px); margin: 0 16px 14px; padding: 12px; border-radius: 10px; border: 0;
    background: rgba(118,118,128,.24); color: #fff; font-size: 20px; text-align: center; letter-spacing: 4px;
    text-transform: uppercase; -webkit-user-select: text; user-select: text; }
  #toast { position: fixed; left: 50%; bottom: calc(var(--sb) + 90px); transform: translateX(-50%); z-index: 30;
    background: rgba(58,58,60,.96); padding: 11px 16px; border-radius: 14px; font-size: 14px; max-width: 88%;
    text-align: center; transition: opacity .3s; opacity: 0; pointer-events: none; }
  #toast.show { opacity: 1; }

  /* Connexion */
  #login { padding: calc(var(--st) + 70px) 28px 0; text-align: center; }
  #login img { width: 90px; height: 90px; border-radius: 21px; }
  #login input { width: 100%; height: 52px; margin: 26px 0 12px; border-radius: 14px; border: 0; text-align: center;
    background: rgba(118,118,128,.24); color: #fff; font-size: 18px; letter-spacing: 3px;
    -webkit-user-select: text; user-select: text; }
  #login p { color: var(--muted); font-size: 14px; line-height: 1.4; }
</style>
</head>
<body>
<svg width="0" height="0" style="position:absolute">
  <defs>
    <symbol id="i-pc" viewBox="0 0 24 24"><rect x="2.5" y="3.5" width="19" height="13" rx="2" fill="none" stroke="currentColor" stroke-width="2"/><path d="M8 21h8M12 17v4" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></symbol>
    <symbol id="i-tv" viewBox="0 0 24 24"><rect x="2.5" y="5" width="19" height="13" rx="2" fill="none" stroke="currentColor" stroke-width="2"/><path d="M8 21h8" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></symbol>
    <symbol id="i-light" viewBox="0 0 24 24"><path d="M12 2.5a6.5 6.5 0 0 0-3.9 11.7c.6.5.9 1.2.9 1.9V17h6v-.9c0-.7.3-1.4.9-1.9A6.5 6.5 0 0 0 12 2.5Z" fill="currentColor"/><rect x="9" y="18.3" width="6" height="2" rx="1" fill="currentColor"/><rect x="10" y="21" width="4" height="1.6" rx=".8" fill="currentColor"/></symbol>
    <symbol id="i-chev" viewBox="0 0 24 24"><path d="m9 5 7 7-7 7" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-back" viewBox="0 0 24 24"><path d="m15 4-8 8 8 8" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-up" viewBox="0 0 24 24"><path d="m5 15 7-7 7 7" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-down" viewBox="0 0 24 24"><path d="m5 9 7 7 7-7" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-left" viewBox="0 0 24 24"><path d="m15 5-7 7 7 7" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-right" viewBox="0 0 24 24"><path d="m9 5 7 7-7 7" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-power" viewBox="0 0 24 24"><path d="M12 3v8M6.3 6.3a8 8 0 1 0 11.4 0" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/></symbol>
    <symbol id="i-home" viewBox="0 0 24 24"><path d="M3 11 12 3l9 8v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1Z" fill="currentColor"/></symbol>
    <symbol id="i-ret" viewBox="0 0 24 24"><path d="M9 14 4 9l5-5" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/></symbol>
    <symbol id="i-play" viewBox="0 0 24 24"><path d="M3 5v14l9-7Z M14 5h3v14h-3Z M19 5h3v14h-3Z" fill="currentColor"/></symbol>
    <symbol id="i-sound" viewBox="0 0 24 24"><path d="M3 9h4l5-4v14l-5-4H3Z" fill="currentColor"/><path d="M16 8.5a5 5 0 0 1 0 7M18.5 6a8.5 8.5 0 0 1 0 12" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></symbol>
    <symbol id="i-mute" viewBox="0 0 24 24"><path d="M3 9h4l5-4v14l-5-4H3Z" fill="currentColor"/><path d="m16 9 6 6m0-6-6 6" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></symbol>
    <symbol id="i-plus" viewBox="0 0 24 24"><path d="M12 5v14M5 12h14" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"/></symbol>
    <symbol id="i-minus" viewBox="0 0 24 24"><path d="M5 12h14" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"/></symbol>
    <symbol id="i-moon" viewBox="0 0 24 24"><path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5Z" fill="currentColor"/></symbol>
    <symbol id="i-game" viewBox="0 0 24 24"><path d="M7 7h10a5 5 0 0 1 4.8 6.4l-1.1 3.8a2.5 2.5 0 0 1-4.3.9L14.5 16h-5l-1.9 2.1a2.5 2.5 0 0 1-4.3-.9l-1.1-3.8A5 5 0 0 1 7 7Z" fill="currentColor"/><path d="M8 10v4M6 12h4" stroke="#1c1c1e" stroke-width="1.8" stroke-linecap="round"/><circle cx="15.5" cy="11" r="1.2" fill="#1c1c1e"/><circle cx="17.5" cy="13.2" r="1.2" fill="#1c1c1e"/></symbol>
    <symbol id="i-lock" viewBox="0 0 24 24"><rect x="5" y="10.5" width="14" height="10.5" rx="2.5" fill="currentColor"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5" fill="none" stroke="currentColor" stroke-width="2.2"/></symbol>
    <symbol id="i-restart" viewBox="0 0 24 24"><path d="M20 12a8 8 0 1 1-2.3-5.7M20 4v5h-5" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-share" viewBox="0 0 24 24"><path d="M8 4v13M4 8l4-4 4 4M16 20V7M12 16l4 4 4-4" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></symbol>
    <symbol id="i-house" viewBox="0 0 24 24"><path d="M3 11 12 3l9 8v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1Z" fill="currentColor"/></symbol>
    <symbol id="i-eye" viewBox="0 0 24 24"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="12" cy="12" r="3" fill="currentColor"/></symbol>
    <symbol id="i-refresh" viewBox="0 0 24 24"><path d="M20 12a8 8 0 1 1-2.3-5.7M20 4v5h-5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></symbol>
  </defs>
</svg>

<section id="login" class="hidden">
  <img src="/app/icon.png" alt="">
  <h1 style="margin:16px 0 0;font-size:28px">L House</h1>
  <input id="code" autocomplete="off" autocapitalize="characters" placeholder="Code agent">
  <button class="big-btn" id="login-btn" style="margin:0;width:100%">Se connecter</button>
  <p>Le code est dans L House sur l'ordinateur : Réglages › Code agent.</p>
</section>

<div id="root" class="hidden"></div>
<nav class="tabbar hidden" id="tabbar">
  <button data-tab="home" class="on"><svg width="26" height="26"><use href="#i-house"/></svg>Maison</button>
  <button data-tab="share"><svg width="26" height="26"><use href="#i-share"/></svg>Partage</button>
</nav>
<div id="toast"></div>
<input id="kbd" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false">
<input type="file" id="files" multiple class="hidden">

<script>
"use strict";
const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];
const icon = (id, size = 22) => `<svg width="${size}" height="${size}"><use href="#i-${id}"/></svg>`;
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const hexA = (hex, a) => { const n = parseInt(hex.slice(1), 16); return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${a})`; };

let token = localStorage.getItem("lh.token") || "";
let phoneId = localStorage.getItem("lh.phone");
if (!phoneId) { phoneId = "web" + Math.random().toString(36).slice(2, 12); localStorage.setItem("lh.phone", phoneId); }
const phoneName = /iPhone/.test(navigator.userAgent) ? "iPhone" : /iPad/.test(navigator.userAgent) ? "iPad" : "Navigateur";

let state = null;
let route = { name: "home" }; // home | device | screen | share
const stack = [];

function toast(msg) {
  const t = $("#toast");
  t.textContent = msg;
  t.classList.add("show");
  clearTimeout(toast.t);
  toast.t = setTimeout(() => t.classList.remove("show"), 2800);
}
function haptic() { if (navigator.vibrate) navigator.vibrate(8); }

async function api(method, path, body) {
  const res = await fetch(path, {
    method,
    headers: { authorization: "Bearer " + token, ...(body !== undefined ? { "content-type": "application/json" } : {}) },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch (_) {}
  if (res.status === 401) { logout(); throw new Error("Code incorrect"); }
  if (!res.ok) throw new Error((data && data.error) || "Erreur " + res.status);
  return data;
}
const run = async (p, okMsg) => { try { const r = await p; if (okMsg) toast(okMsg); return r; } catch (e) { toast(e.message); } };

// ── Connexion ──────────────────────────────────────────────────────────
async function login() {
  token = $("#code").value.trim().toUpperCase();
  if (!token) return;
  try {
    state = await api("GET", "/api/state");
    localStorage.setItem("lh.token", token);
    showApp();
  } catch (e) { token = ""; toast(e.message); }
}
function logout() {
  localStorage.removeItem("lh.token"); token = "";
  stopScreen();
  $("#root").classList.add("hidden"); $("#tabbar").classList.add("hidden");
  $("#login").classList.remove("hidden");
}
$("#login-btn").onclick = login;
$("#code").onkeydown = (e) => { if (e.key === "Enter") login(); };

function showApp() {
  $("#login").classList.add("hidden");
  $("#root").classList.remove("hidden");
  $("#tabbar").classList.remove("hidden");
  render();
  poll();
}

// Actualisation : toutes les 3 s tant que la page est visible.
let pollTimer = null;
async function poll() {
  clearTimeout(pollTimer);
  if (!token) return;
  if (!document.hidden && route.name !== "screen") {
    try { state = await api("GET", "/api/state"); render(); } catch (_) {}
  }
  pollTimer = setTimeout(poll, 3000);
}
document.addEventListener("visibilitychange", () => {
  if (document.hidden) stopScreen();
  else { poll(); if (route.name === "screen") startScreen(); }
});

// ── Navigation ─────────────────────────────────────────────────────────
function go(r) { stack.push(route); route = r; window.scrollTo(0, 0); render(); }
function back() { stopScreen(); route = stack.pop() || { name: "home" }; render(); }
$$("#tabbar button").forEach((b) => (b.onclick = () => {
  stopScreen(); stack.length = 0;
  route = { name: b.dataset.tab }; window.scrollTo(0, 0); render();
}));

const dev = (id) => state.devices.find((d) => d.id === id);
const room = (id) => state.rooms.find((r) => r.id === id);

function render() {
  if (!state) return;
  document.body.classList.toggle("tv", route.name === "device" && dev(route.id)?.kind === "tv");
  $$("#tabbar button").forEach((b) => b.classList.toggle("on", b.dataset.tab === (route.name === "share" ? "share" : "home")));
  $("#tabbar").classList.toggle("hidden", route.name === "screen" && document.body.classList.contains("full"));
  const root = $("#root");
  if (route.name === "screen") { if (!$("#screen-wrap")) renderScreen(root); else updateScreenChips(); return; }
  const y = window.scrollY;
  if (route.name === "home") renderHome(root);
  else if (route.name === "share") renderShare(root);
  else if (route.name === "device") {
    const d = dev(route.id);
    if (!d) { route = { name: "home" }; return render(); }
    ({ tv: renderTv, light: renderLight, computer: renderPc })[d.kind](root, d);
  }
  window.scrollTo(0, y);
}

const navBar = (title, right = "") => `
  <div class="nav"><button class="back" data-back>${icon("back", 22)}<span>Retour</span></button>
  <div class="title">${esc(title)}</div><div style="min-width:70px;display:flex;justify-content:flex-end">${right}</div></div>`;
function wire(root) { $$("[data-back]", root).forEach((b) => (b.onclick = back)); }

// ── Maison ─────────────────────────────────────────────────────────────
function tile(d) {
  const r = room(d.roomId);
  const ic = { computer: "pc", tv: "tv", light: "light" }[d.kind];
  const style = d.active ? `background:${hexA(d.accent, .18)};color:${d.accent}` : "";
  return `<button class="tile ${d.active ? "active" : ""}" data-dev="${esc(d.id)}">
    <div class="top"><div class="dot" style="${style}">${icon(ic, 21)}</div>
    <div class="chev" data-open="${esc(d.id)}">${icon("chev", 15)}</div></div>
    <div class="name">${esc(d.name)}</div>
    <div class="st">${r ? esc(r.name) + " · " : ""}${esc(d.status)}</div></button>`;
}

function renderHome(root) {
  const online = state.devices.filter((d) => d.online).length;
  const scenes = [["evening", "Soirée", "moon"]];
  if (state.scenePc) scenes.push(["gaming", "Mode jeu", "game"], ["desk", "Bureau", "pc"], ["tv", "TV seule", "tv"]);
  scenes.push(["off", "Tout éteindre", "power"]);
  let html = `<div class="view">
    <div class="nav"><div></div><button class="icon-btn" id="refresh">${icon("refresh", 22)}</button></div>
    <h1>Maison</h1><div class="sub">${online} sur ${state.devices.length} en ligne</div>
    <div class="scenes">${scenes.map(([k, n, i]) => `<button class="chip" data-scene="${k}">${icon(i, 18)}${n}</button>`).join("")}</div>`;
  for (const r of state.rooms) {
    const list = state.devices.filter((d) => d.roomId === r.id);
    if (!list.length) continue;
    html += `<div class="section">${esc(r.name)}</div><div class="grid">${list.map(tile).join("")}</div>`;
  }
  root.innerHTML = html + "</div>";
  $("#refresh").onclick = async () => { $("#refresh").classList.add("busy"); state = await run(api("POST", "/api/refresh")) || state; render(); };
  $$("[data-dev]", root).forEach((t) => (t.onclick = (e) => {
    const d = dev(t.dataset.dev);
    haptic();
    if (!e.target.closest("[data-open]") && d.kind === "light" && d.online) {
      d.light.on = !d.light.on; d.active = d.light.on; render();
      run(api("POST", "/api/light/" + d.id, { on: d.light.on }));
    } else go({ name: "device", id: d.id });
  }));
  $$("[data-scene]", root).forEach((b) => (b.onclick = () => scene(b.dataset.scene, b)));
}

const eveningApps = [["YouTube", "https://www.youtube.com"], ["Netflix", "https://www.netflix.com/title"],
  ["Spotify", "https://open.spotify.com"], ["Prime Video", "https://app.primevideo.com"], ["Disney+", "https://www.disneyplus.com"]];

async function scene(k, btn) {
  let call;
  if (k === "evening") {
    const link = await sheet("Soirée", "Lumières tamisées et TV allumée sur…",
      [...eveningApps.map(([n, l], i) => ({ label: n, value: l, def: i === 0 })), { label: "Juste la TV allumée", value: "" }]);
    if (link === undefined) return;
    call = api("POST", "/api/scene/evening", { link });
  } else if (k === "off") call = api("POST", "/api/scene/off", {});
  else call = api("POST", `/api/pc/${state.scenePc}/mode`, { mode: k });
  btn.classList.add("busy");
  const r = await run(call);
  btn.classList.remove("busy");
  if (r && r.problems && r.problems.length) toast(r.problems.join(" · "));
  poll();
}

// Feuille d'actions façon iOS ; résout avec la valeur choisie (undefined = annulé).
function sheet(title, message, actions, withInput) {
  return new Promise((resolve) => {
    const bg = document.createElement("div");
    bg.className = "sheet-bg";
    bg.innerHTML = `<div class="sheet"><div class="box"><div class="head"><b>${esc(title)}</b>${esc(message || "")}</div>
      ${withInput ? `<input id="sheet-in" maxlength="8" autocomplete="off">` : ""}
      ${actions.map((a, i) => `<button class="act ${a.def ? "def" : ""} ${a.red ? "red" : ""}" data-i="${i}">${esc(a.label)}</button>`).join("")}</div>
      <button class="act cancel">Annuler</button></div>`;
    const done = (v) => { bg.remove(); resolve(v); };
    bg.onclick = (e) => { if (e.target === bg) done(undefined); };
    $(".cancel", bg).onclick = () => done(undefined);
    $$("[data-i]", bg).forEach((b) => (b.onclick = () => {
      const a = actions[+b.dataset.i];
      done(withInput ? $("#sheet-in", bg).value : a.value);
    }));
    document.body.appendChild(bg);
    if (withInput) setTimeout(() => $("#sheet-in", bg).focus(), 50);
  });
}

// ── Télévision ─────────────────────────────────────────────────────────
const tvApps = [["Prime Video", "https://app.primevideo.com", "prime"], ["YouTube", "https://www.youtube.com", "youtube"],
  ["Netflix", "https://www.netflix.com/title", "netflix"], ["Disney+", "https://www.disneyplus.com", "disney"]];
const K = { home: 3, back: 4, up: 19, down: 20, left: 21, right: 22, ok: 23, volUp: 24, volDown: 25, power: 26,
  playPause: 85, mute: 164, chUp: 166, chDown: 167, input: 178 };
let tvConnecting = {};

function renderTv(root, d) {
  const t = d.tv || {};
  if (!t.connected && !tvConnecting[d.id] && d.online && t.paired) {
    tvConnecting[d.id] = true;
    api("POST", `/api/tv/${d.id}/connect`, {}).catch(() => {}).finally(() => { tvConnecting[d.id] = false; poll(); });
  }
  const status = !d.online ? "Hors ligne" : !t.connected ? (t.paired ? "Connexion…" : "") :
    t.isOn === false ? "En veille" : t.volume != null ? `Volume ${t.volume}${t.muted ? " · muet" : ""}` : "Connectée";
  let banner = "";
  if (!t.paired && d.online) banner = `<div class="banner">Cette TV n'est pas encore associée à l'ordinateur.<button id="pair">Associer la TV</button></div>`;
  else if (!d.online) banner = `<div class="banner">La TV est éteinte ou injoignable.<button id="wake">Allumer la TV</button></div>`;
  root.innerHTML = `<div class="view">${navBar(d.name)}
    ${banner}
    <div class="tv-top"><div class="grow">${esc(status)}</div>
      <button class="rk sm ${t.isOn !== false && t.connected ? "red" : ""}" data-k="power">${icon("power", 21)}</button></div>
    <div class="dpad">
      <button class="arr up" data-k="up">${icon("up", 26)}</button><button class="arr down" data-k="down">${icon("down", 26)}</button>
      <button class="arr left" data-k="left">${icon("left", 26)}</button><button class="arr right" data-k="right">${icon("right", 26)}</button>
      <button class="ok" data-k="ok">OK</button></div>
    <div class="keys">
      <button class="rk" data-k="back">${icon("ret")}</button><button class="rk" data-k="home">${icon("home")}</button>
      <button class="rk" data-k="playPause">${icon("play", 20)}</button>
      <button class="rk" data-k="mute">${icon(t.muted ? "mute" : "sound")}</button></div>
    <div class="rockers">
      <div class="rocker"><button data-k="volDown">${icon("minus", 20)}</button><span>Volume</span><button data-k="volUp">${icon("plus", 20)}</button></div>
      <div class="rocker"><button data-k="chDown">${icon("down", 20)}</button><span>Chaîne</span><button data-k="chUp">${icon("up", 20)}</button></div></div>
    <div class="label">Source</div>
    <div class="pills">${[1, 2, 3, 4].map((i) => `<button class="pill" data-hdmi="${i}">HDMI ${i}</button>`).join("")}</div>
    <button class="pill wide" data-k="input">Choisir sur la TV</button>
    <div class="label">Applications</div>
    <div class="apps">${tvApps.map(([n, l, img]) => `<button data-app="${esc(l)}"><img src="/app/apps/${img}.png" alt="">${esc(n)}</button>`).join("")}</div>
  </div>`;
  wire(root);
  $$("[data-k]", root).forEach((b) => (b.onclick = () => {
    haptic();
    const k = b.dataset.k;
    if (k === "power" && t.isOn === false) return run(api("POST", `/api/tv/${d.id}/power-on`, {})).then(poll);
    run(api("POST", `/api/tv/${d.id}/key`, { key: K[k] })).then(() => { if (/vol|mute|power/.test(k)) setTimeout(poll, 400); });
  }));
  $$("[data-hdmi]", root).forEach((b) => (b.onclick = () => { haptic(); run(api("POST", `/api/tv/${d.id}/hdmi`, { n: +b.dataset.hdmi })); }));
  $$("[data-app]", root).forEach((b) => (b.onclick = () => { haptic(); run(api("POST", `/api/tv/${d.id}/app`, { link: b.dataset.app })); }));
  const pair = $("#pair", root);
  if (pair) pair.onclick = () => pairTv(d);
  const wake = $("#wake", root);
  if (wake) wake.onclick = () => run(api("POST", `/api/tv/${d.id}/power-on`, {}), "Allumage demandé").then(poll);
}

async function pairTv(d) {
  if (!(await run(api("POST", `/api/tv/${d.id}/pair/start`, {})))) return;
  const code = await sheet("Associer la TV", "Saisis le code affiché sur la TV", [{ label: "Valider", def: true }], true);
  if (!code) return;
  const r = await run(api("POST", `/api/tv/${d.id}/pair/finish`, { code }));
  if (r) toast("TV associée");
  poll();
}

// ── Lumière ────────────────────────────────────────────────────────────
const presets = [[255, 59, 48], [255, 149, 0], [255, 204, 0], [52, 199, 89], [0, 199, 190],
  [0, 122, 255], [88, 86, 214], [175, 82, 222], [255, 45, 85], [255, 255, 255]];
const whites = [["Chaud", 2700], ["Neutre", 4500], ["Froid", 6500]];
const kColor = (k) => { const t = Math.min(1, Math.max(0, (k - 2000) / 7000));
  const a = [255, 181, 92], b = [220, 235, 255];
  return `rgb(${a.map((v, i) => Math.round(v + (b[i] - v) * t)).join(",")})`; };

function renderLight(root, d) {
  const l = d.light || { on: false, brightness: 100, rgb: [255, 255, 255], kelvin: 0 };
  const col = l.kelvin ? kColor(l.kelvin) : `rgb(${l.rgb.join(",")})`;
  root.innerHTML = `<div class="view">${navBar(d.name, `<button class="switch ${l.on ? "on" : ""}" id="onoff"></button>`)}
    <button class="bulb" id="bulb" style="${l.on ? `background:${col};color:#000;box-shadow:0 0 60px ${col}` : ""}">${icon("light", 56)}</button>
    <div class="hero" style="padding-top:0"><div class="devstatus" style="margin-top:12px">${esc(d.status)}</div></div>
    <div class="bright ${d.online ? "" : "busy"}" id="bright"><div class="fill" style="width:${l.on ? l.brightness : 0}%"></div>
      <div class="txt">${icon("light", 18)}&nbsp;${l.on ? l.brightness + " %" : "Éteinte"}</div></div>
    <div class="label">Couleurs</div>
    <div class="swatches">${presets.map((p) => `<button class="sw ${!l.kelvin && l.on && p.join() === l.rgb.join() ? "on" : ""}" style="background:rgb(${p.join(",")})" data-rgb="${p.join(",")}"></button>`).join("")}</div>
    <div class="label">Blancs</div>
    <div class="whites">${whites.map(([n, k]) => `<button class="white ${l.kelvin === k && l.on ? "on" : ""}" style="background:${kColor(k)}" data-k="${k}">${n}</button>`).join("")}</div>
  </div>`;
  wire(root);
  const set = (body) => { Object.assign(l, body.on === undefined ? { on: true } : {}, body); d.light = l; run(api("POST", "/api/light/" + d.id, body)); };
  $("#onoff", root).onclick = () => { haptic(); set({ on: !l.on }); l.on = !l.on; render(); };
  $("#bulb", root).onclick = () => { haptic(); const on = !l.on; set({ on }); l.on = on; render(); };
  $$("[data-rgb]", root).forEach((b) => (b.onclick = () => { haptic(); const rgb = b.dataset.rgb.split(",").map(Number); l.rgb = rgb; l.kelvin = 0; set({ rgb }); render(); }));
  $$(".white", root).forEach((b) => (b.onclick = () => { haptic(); l.kelvin = +b.dataset.k; set({ kelvin: l.kelvin }); render(); }));
  // Glisser sur la barre : luminosité (envoyée au relâchement).
  const bar = $("#bright", root);
  const pct = (e) => { const r = bar.getBoundingClientRect(); return Math.round(Math.min(100, Math.max(1, ((e.touches ? e.touches[0] : e).clientX - r.left) / r.width * 100))); };
  let val = null;
  const move = (e) => { e.preventDefault(); val = pct(e); $(".fill", bar).style.width = val + "%"; $(".txt", bar).lastChild.textContent = "\u00a0" + val + " %"; };
  bar.addEventListener("touchstart", move, { passive: false });
  bar.addEventListener("touchmove", move, { passive: false });
  bar.addEventListener("mousedown", (e) => { move(e); const mm = (ev) => move(ev); document.addEventListener("mousemove", mm);
    document.addEventListener("mouseup", () => { document.removeEventListener("mousemove", mm); end(); }, { once: true }); });
  const end = () => { if (val == null) return; l.brightness = val; l.on = true; set({ brightness: val }); val = null; };
  bar.addEventListener("touchend", end);
}

// ── Ordinateur ─────────────────────────────────────────────────────────
function renderPc(root, d) {
  const p = d.pc || {};
  const on = d.online;
  const ready = on && p.agent;
  root.innerHTML = `<div class="view">${navBar(d.name)}
    <div class="hero"><div class="screen ${on ? "on" : ""}">${icon(p.mac ? "pc" : "pc", 40)}</div><div class="stand"></div>
      <div class="devname">${esc(d.name)}</div><div class="devstatus">${esc(d.status)}</div></div>
    ${on ? (ready ? `<button class="big-btn" id="open-screen">${icon("eye", 20)} Voir et contrôler l'écran</button>` : "")
         : (p.canWake ? `<button class="big-btn" id="wake">${icon("power", 20)} Allumer</button>` : "")}
    ${ready && !p.mac && p.tv ? `<div class="label">Mode</div><div class="modes">
      ${[["desk", "Bureau", "pc"], ["gaming", "Jeu", "game"], ["tv", "TV seule", "tv"]].map(([m, n, i]) =>
        `<button class="mode ${p.mode === m ? "on" : ""}" data-mode="${m}">${icon(i, 24)}${n}</button>`).join("")}</div>` : ""}
    ${ready ? `<div class="group-head">Son</div><div class="group" id="audio"><div class="row"><div class="grow detail">Chargement…</div></div></div>
      <div class="group-head">Écrans</div><div class="group" id="mons"><div class="row"><div class="grow detail">Chargement…</div></div></div>` : ""}
    ${ready ? `<div class="label">Alimentation</div><div class="power">
      <button data-pw="lock"><span class="circle">${icon("lock", 22)}</span>Verrouiller</button>
      <button data-pw="sleep"><span class="circle">${icon("moon", 22)}</span>Veille</button>
      <button data-pw="restart"><span class="circle">${icon("restart", 22)}</span>Redémarrer</button>
      <button data-pw="shutdown" class="danger"><span class="circle">${icon("power", 22)}</span>Éteindre</button></div>` : ""}
  </div>`;
  wire(root);
  const sc = $("#open-screen", root);
  if (sc) sc.onclick = () => go({ name: "screen", id: d.id });
  const wk = $("#wake", root);
  if (wk) wk.onclick = () => run(api("POST", `/api/pc/${d.id}/wake`, {}), "Réveil envoyé").then(poll);
  $$("[data-mode]", root).forEach((b) => (b.onclick = async () => {
    haptic(); b.classList.add("busy");
    const r = await run(api("POST", `/api/pc/${d.id}/mode`, { mode: b.dataset.mode }));
    if (r) { state = r; render(); }
    b.classList.remove("busy");
  }));
  const labels = { lock: "Verrouiller", sleep: "Mettre en veille", restart: "Redémarrer", shutdown: "Éteindre" };
  $$("[data-pw]", root).forEach((b) => (b.onclick = async () => {
    const a = b.dataset.pw;
    if (a !== "lock") {
      const ok = await sheet(`${labels[a]} ${d.name} ?`, "", [{ label: labels[a], value: true, red: a === "shutdown" }]);
      if (!ok) return;
    }
    run(api("POST", `/api/pc/${d.id}/power`, { action: a }), labels[a] + " : c'est fait");
  }));
  if (ready) { loadAudio(d); loadMonitors(d); }
}

const agentApi = (d, method, path, body) => api(method, `/api/pc/${d.id}/agent${path}`, body);

async function loadAudio(d) {
  const box = $("#audio"); if (!box) return;
  try {
    const a = await agentApi(d, "GET", "/audio");
    box.innerHTML = (a.outputs || []).map((o) => `<button class="row tap" style="width:100%" data-out="${esc(o.id)}">
      <div class="grow name" style="text-align:left">${esc(o.name)}</div>${o.default ? `<span class="check">✓</span>` : ""}</button>`).join("")
      || `<div class="row"><div class="grow detail">Aucune sortie</div></div>`;
    $$("[data-out]", box).forEach((r) => (r.onclick = async () => { await run(agentApi(d, "POST", "/audio/output", { id: r.dataset.out })); loadAudio(d); }));
  } catch (e) { box.innerHTML = `<div class="row"><div class="grow detail">${esc(e.message)}</div></div>`; }
}

async function loadMonitors(d) {
  const box = $("#mons"); if (!box) return;
  try {
    const list = await agentApi(d, "GET", "/displays");
    box.innerHTML = list.map((m) => `<div class="row"><div class="grow"><div class="name">${esc(m.name)}</div>
      <div class="detail">${m.active && m.width ? `${m.width} × ${m.height} · ${m.hz} Hz` : "Éteint"}</div></div>
      ${d.pc.mac ? "" : `<button class="switch ${m.active ? "on" : ""}" data-mon="${esc(m.id)}" data-on="${m.active}"></button>`}</div>`).join("");
    $$("[data-mon]", box).forEach((s) => (s.onclick = async () => {
      const on = s.dataset.on !== "true"; s.classList.toggle("on", on);
      await run(agentApi(d, "POST", `/displays/${encodeURIComponent(s.dataset.mon)}/${on ? "enable" : "disable"}`, {}));
      setTimeout(() => loadMonitors(d), 1200);
    }));
  } catch (e) { box.innerHTML = `<div class="row"><div class="grow detail">${esc(e.message)}</div></div>`; }
}

// ── Écran et contrôle à distance ───────────────────────────────────────
let displays = [], displayId = null, ws = null, rightNext = false;
const agentBase = (d) => d.pc.isHost ? location.host : `${d.pc.ip}:47800`;
const agentToken = (d) => d.pc.isHost ? token : d.pc.token;

function renderScreen(root) {
  const d = dev(route.id);
  root.innerHTML = `<div class="view" style="padding-bottom:calc(var(--sb) + 20px)">${navBar(d.name)}
    <div class="disp-chips" id="disp"></div>
    <div id="screen-wrap"><img id="screen" alt=""><div id="screen-msg">Connexion à l'écran…</div></div>
    <div class="toolbar"><button id="t-kbd">Clavier</button><button id="t-right">Clic droit</button>
      <button id="t-esc">Échap</button><button id="t-full">Agrandir</button></div>
    <p class="hint">Touche pour cliquer, glisse pour déplacer, appui long pour un clic droit, double toucher puis glisser pour sélectionner, deux doigts pour défiler.</p></div>`;
  wire(root);
  $("#t-right").onclick = () => { rightNext = !rightNext; $("#t-right").classList.toggle("on", rightNext); };
  $("#t-esc").onclick = () => send({ type: "key", vk: 0x1b });
  $("#t-full").onclick = () => { document.body.classList.toggle("full"); $("#t-full").classList.toggle("on"); render(); };
  $("#t-kbd").onclick = () => { const k = $("#kbd"); k.value = " "; k.focus(); };
  bindTouch($("#screen-wrap"));
  agentApi(d, "GET", "/displays").then((list) => {
    displays = list.filter((x) => x.active).sort((a, b) => (b.primary ? 1 : 0) - (a.primary ? 1 : 0));
    if (!displays.some((x) => x.id === displayId)) displayId = displays[0] && displays[0].id;
    updateScreenChips(); startScreen();
  }).catch((e) => { $("#screen-msg").textContent = e.message; });
}
function updateScreenChips() {
  const box = $("#disp"); if (!box) return;
  box.innerHTML = displays.length > 1 ? displays.map((x) => `<button class="${x.id === displayId ? "on" : ""}" data-id="${esc(x.id)}">${esc(x.name)}</button>`).join("") : "";
  $$("button", box).forEach((b) => (b.onclick = () => { displayId = b.dataset.id; updateScreenChips(); startScreen(); }));
}
function startScreen() {
  const d = dev(route.id);
  if (!d || !displayId || route.name !== "screen") return;
  const w = Math.min(1600, Math.round(innerWidth * (devicePixelRatio || 2)));
  const img = $("#screen"), msg = $("#screen-msg");
  msg.classList.remove("hidden"); msg.textContent = "Connexion à l'écran…";
  img.onload = () => msg.classList.add("hidden");
  img.onerror = () => { msg.classList.remove("hidden"); msg.textContent = "Écran indisponible"; };
  img.src = `http://${agentBase(d)}/displays/${encodeURIComponent(displayId)}/stream?w=${w}&fps=15&q=60&token=${encodeURIComponent(agentToken(d))}&t=${Date.now()}`;
  openSocket(d);
}
function stopScreen() {
  const img = $("#screen");
  if (img) img.src = "data:image/gif;base64,R0lGODlhAQABAAAAACw=";
  if (ws) { ws.close(); ws = null; }
  document.body.classList.remove("full");
}
function openSocket(d) {
  if (ws && ws.readyState <= 1) return;
  ws = new WebSocket(`ws://${agentBase(d)}/input/ws?token=${encodeURIComponent(agentToken(d))}`);
  ws.onclose = () => { ws = null; };
}
function send(ev) {
  const d = dev(route.id);
  if (!d) return;
  const msg = { display: displayId, ...ev };
  if (ws && ws.readyState === 1) ws.send(JSON.stringify(msg));
  else { openSocket(d); agentApi(d, "POST", "/input", msg).catch(() => {}); }
}
function bindTouch(wrap) {
  let touch = null, lastTap = 0, lastMove = 0;
  const norm = (t) => { const r = wrap.getBoundingClientRect();
    return { x: Math.min(1, Math.max(0, (t.clientX - r.left) / r.width)), y: Math.min(1, Math.max(0, (t.clientY - r.top) / r.height)) }; };
  wrap.addEventListener("touchstart", (e) => {
    e.preventDefault();
    if (e.touches.length === 2) { if (touch) clearTimeout(touch.long); touch = { scroll: true, y: (e.touches[0].clientY + e.touches[1].clientY) / 2, acc: 0 }; return; }
    const p = norm(e.touches[0]);
    const drag = Date.now() - lastTap < 300;
    touch = { sx: e.touches[0].clientX, sy: e.touches[0].clientY, moved: false, drag };
    send({ type: "move", ...p });
    if (drag) send({ type: "down", button: "left" });
    touch.long = setTimeout(() => { if (touch && !touch.moved && !touch.drag) { send({ type: "click", button: "right" }); touch.done = true; haptic(); } }, 550);
  }, { passive: false });
  wrap.addEventListener("touchmove", (e) => {
    e.preventDefault();
    if (!touch) return;
    if (touch.scroll && e.touches.length >= 2) {
      const y = (e.touches[0].clientY + e.touches[1].clientY) / 2;
      touch.acc += touch.y - y; touch.y = y;
      const n = Math.trunc(touch.acc / 30);
      if (n) { send({ type: "scroll", delta: -n }); touch.acc -= n * 30; }
      return;
    }
    const t = e.touches[0];
    if (Math.hypot(t.clientX - touch.sx, t.clientY - touch.sy) > 8) touch.moved = true;
    if (Date.now() - lastMove < 30) return;
    lastMove = Date.now();
    send({ type: "move", ...norm(t) });
  }, { passive: false });
  wrap.addEventListener("touchend", (e) => {
    e.preventDefault();
    if (!touch) return;
    clearTimeout(touch.long);
    if (touch.scroll) { if (!e.touches.length) touch = null; return; }
    if (touch.drag) send({ type: "up", button: "left" });
    else if (!touch.moved && !touch.done) {
      send({ type: "click", button: rightNext ? "right" : "left" });
      if (rightNext) { rightNext = false; $("#t-right")?.classList.remove("on"); }
      lastTap = Date.now();
    }
    touch = null;
  }, { passive: false });
  wrap.addEventListener("click", (e) => { // souris (Mac, PC)
    const r = wrap.getBoundingClientRect();
    send({ type: "move", x: (e.clientX - r.left) / r.width, y: (e.clientY - r.top) / r.height });
    send({ type: "click", button: "left" });
  });
}
const kbd = $("#kbd");
kbd.addEventListener("input", () => {
  const v = kbd.value;
  if (v.length === 0) send({ type: "key", vk: 0x08 });
  else if (v.length > 1) send({ type: "text", text: v.slice(1) });
  kbd.value = " ";
});
kbd.addEventListener("keydown", (e) => { if (e.key === "Enter") { e.preventDefault(); send({ type: "key", vk: 0x0d }); } });

// ── Partage ────────────────────────────────────────────────────────────
const transfers = [];
let inbox = [], shareTarget = null, inboxBusy = false;

function renderShare(root) {
  const pcs = state.devices.filter((d) => d.kind === "computer" && d.pc && d.pc.agent);
  root.innerHTML = `<div class="view"><div class="nav"></div><h1>Partage</h1>
    <div class="sub">Touche un ordinateur pour lui envoyer des photos ou des fichiers : ils arrivent dans ses Téléchargements.</div>
    <div class="section">Envoyer à</div>
    <div class="grid">${pcs.map((d) => `<button class="tile ${d.online ? "active" : ""}" data-to="${esc(d.id)}">
      <div class="top"><div class="dot" style="${d.online ? `background:${hexA("#0a84ff", .18)};color:#0a84ff` : ""}">${icon("pc", 21)}</div></div>
      <div class="name">${esc(d.name)}</div><div class="st">${d.online ? "Prêt à recevoir" : "Hors ligne"}</div></button>`).join("")}</div>
    <div class="section">À recevoir</div>
    ${inbox.length ? `<div class="group">${inbox.map((f, i) => `<button class="row tap" style="width:100%" data-in="${i}">
      <div style="color:#0a84ff">${icon("down", 22)}</div><div class="grow" style="text-align:left"><div class="name">${esc(f.name)}</div>
      <div class="detail">${size(f.size)} · de ${esc(f.from)} · touche pour enregistrer</div></div></button>`).join("")}</div>`
      : `<div class="sub">Rien pour l'instant. Depuis l'ordinateur, onglet Partage, choisis « ${esc(phoneName)} ».</div>`}
    ${transfers.length ? `<div class="section">Transferts</div><div class="group">${transfers.map((t) => `<div class="row"><div class="grow">
      <div class="name">${esc(t.name)}</div><div class="detail">${t.error ? esc(t.error) : t.done ? (t.incoming ? "Reçu" : "Envoyé à " + esc(t.peer)) : size(t.sent) + " sur " + size(t.total)}</div>
      ${t.done || t.error ? "" : `<div style="height:5px;border-radius:3px;background:var(--key);margin-top:6px;overflow:hidden"><div style="height:100%;background:#0a84ff;width:${t.total ? (100 * t.sent / t.total).toFixed(1) : 0}%"></div></div>`}
      </div></div>`).join("")}</div>` : ""}
  </div>`;
  $$("[data-to]", root).forEach((b) => (b.onclick = () => { shareTarget = dev(b.dataset.to); $("#files").click(); }));
  $$("[data-in]", root).forEach((b) => (b.onclick = () => receive(inbox[+b.dataset.in])));
  checkInbox();
}
function size(n) {
  if (n < 1024) return n + " o";
  const u = ["Ko", "Mo", "Go"]; let v = n / 1024, i = 0;
  while (v >= 1024 && i < 2) { v /= 1024; i++; }
  return v.toFixed(v < 10 ? 1 : 0).replace(".", ",") + " " + u[i];
}
$("#files").onchange = async () => {
  const list = [...$("#files").files]; $("#files").value = "";
  for (const f of list) await upload(shareTarget, f);
};
function upload(d, file) {
  const t = { name: file.name, total: file.size, sent: 0, peer: d.name };
  transfers.unshift(t); render();
  return new Promise((resolve) => {
    const xhr = new XMLHttpRequest();
    xhr.open("POST", `/api/pc/${d.id}/agent/files?name=${encodeURIComponent(file.name)}&from=${encodeURIComponent(phoneName)}`);
    xhr.setRequestHeader("authorization", "Bearer " + token);
    let last = 0;
    xhr.upload.onprogress = (e) => { t.sent = e.loaded; if (Date.now() - last > 200) { last = Date.now(); render(); } };
    xhr.onload = () => {
      if (xhr.status < 400) t.done = true;
      else { try { t.error = JSON.parse(xhr.responseText).error; } catch (_) { t.error = "Erreur " + xhr.status; } }
      render(); resolve();
    };
    xhr.onerror = () => { t.error = "Envoi interrompu"; render(); resolve(); };
    xhr.send(file);
  });
}
let inboxTimer = null;
async function checkInbox() {
  clearTimeout(inboxTimer);
  if (route.name !== "share" || inboxBusy) return;
  inboxBusy = true;
  const found = [];
  for (const d of state.devices.filter((x) => x.kind === "computer" && x.pc && x.pc.agent && x.online)) {
    try {
      const list = await agentApi(d, "GET", `/files/inbox?phone=${phoneId}&name=${encodeURIComponent(phoneName)}`);
      for (const f of list) found.push({ ...f, from: d.name, pc: d.id });
    } catch (_) {}
  }
  inboxBusy = false;
  const changed = JSON.stringify(found) !== JSON.stringify(inbox);
  inbox = found;
  if (changed && route.name === "share") render();
  inboxTimer = setTimeout(checkInbox, 4000);
}
async function receive(f) {
  const d = dev(f.pc);
  const t = { name: f.name, incoming: true, total: f.size, sent: 0 };
  transfers.unshift(t); render();
  try {
    const res = await fetch(`/api/pc/${d.id}/agent/files/inbox/${f.id}?phone=${phoneId}`, { headers: { authorization: "Bearer " + token } });
    if (!res.ok) throw new Error("Fichier indisponible");
    const reader = res.body.getReader(); const chunks = [];
    let last = 0;
    for (;;) { const { done, value } = await reader.read(); if (done) break; chunks.push(value); t.sent += value.length;
      if (Date.now() - last > 200) { last = Date.now(); render(); } }
    const blob = new Blob(chunks, { type: res.headers.get("content-type") || "application/octet-stream" });
    const file = new File([blob], f.name, { type: blob.type });
    if (navigator.canShare && navigator.canShare({ files: [file] })) { try { await navigator.share({ files: [file] }); } catch (_) {} }
    else { const a = document.createElement("a"); a.href = URL.createObjectURL(blob); a.download = f.name; document.body.appendChild(a); a.click();
      setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 30000); }
    await agentApi(d, "DELETE", `/files/inbox/${f.id}?phone=${phoneId}`);
    t.done = true;
  } catch (e) { t.error = e.message; }
  render(); checkInbox();
}

// ── Démarrage ──────────────────────────────────────────────────────────
(async () => {
  if (!token) { $("#login").classList.remove("hidden"); return; }
  try { state = await api("GET", "/api/state"); showApp(); }
  catch (_) { if (token) { $("#login").classList.remove("hidden"); } }
})();
</script>
</body>
</html>
''';
