// Crazy Rush: friends rooms over the internet (Cloudflare Worker + Durable Object, free plan).
// A room only relays bytes between phones; nothing is stored and no personal data is logged.
//   /new            host opens a room and receives its 5-digit code
//   /join/12345     a friend enters it
// Text frames = room control (JSON). Binary frames = game packets:
//   phone -> room : repeated [u8 count][count * u8 target][u16 size][bytes]   (count 0 = everyone else)
//   room -> phone : [u8 sender] repeated [u16 size][bytes]
import { DurableObject } from "cloudflare:workers";

const MAX_PEERS = 6;
const MAX_FRAME = 16384;
const MAX_RATE = 90;      // frames per second from one phone

export default {
  async fetch(req, env) {
    const path = new URL(req.url).pathname;
    const inv = path.match(/^\/r\/(\d{5})$/);
    if (inv) return invite(inv[1], req.headers.get("Accept-Language") || "");
    if (req.headers.get("Upgrade") !== "websocket") return new Response("Crazy Rush rooms", { status: path === "/" ? 200 : 404 });
    if (path === "/new") {
      for (let i = 0; i < 5; i++) {
        const code = String(10000 + (crypto.getRandomValues(new Uint32Array(1))[0] % 90000));
        const r = await env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(new Request("https://room/host?code=" + code, req));
        if (r.status === 101) return r;
      }
      return new Response("busy", { status: 503 });
    }
    const m = path.match(/^\/join\/(\d{5})$/);
    if (!m) return new Response("not found", { status: 404 });
    return env.ROOMS.get(env.ROOMS.idFromName(m[1])).fetch(new Request("https://room/join", req));
  },
};

// Invitation page: opens the game in the room, or Google Play if the game is missing.
const TEXT = {
  ar: ["غرفة سباق تنتظرك!", "افتح اللعبة وادخل", "رمز الغرفة", "ليست عندك اللعبة؟ حمّلها من Google Play"],
  fr: ["Une course t'attend !", "Ouvrir le jeu et entrer", "Code de la salle", "Pas encore le jeu ? Télécharge-le sur Google Play"],
  es: ["¡Una carrera te espera!", "Abrir el juego y entrar", "Código de la sala", "¿No tienes el juego? Descárgalo en Google Play"],
  zh: ["好友在等你比赛!", "打开游戏并加入", "房间码", "还没有游戏?前往Google Play下载"],
  en: ["A race is waiting for you!", "Open the game and join", "Room code", "Don't have the game? Get it on Google Play"],
};
function invite(code, lang) {
  const l = Object.keys(TEXT).find((k) => lang.toLowerCase().startsWith(k)) || "en";
  const t = TEXT[l];
  const store = "https://play.google.com/store/apps/details?id=com.crazyrush.game";
  const open = `intent://room/${code}#Intent;scheme=crazyrush;package=com.crazyrush.game;S.browser_fallback_url=${encodeURIComponent(store)};end`;
  const html = `<!doctype html><html lang="${l}" dir="${l === "ar" ? "rtl" : "ltr"}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>Crazy Rush</title><meta property="og:title" content="Crazy Rush - ${t[0]}"><meta property="og:description" content="${t[2]}: ${code}">
<style>body{margin:0;min-height:100vh;display:grid;place-items:center;background:linear-gradient(#2f8cf0,#1a2f9c);color:#fff;font:700 20px system-ui,sans-serif;text-align:center}main{padding:24px;max-width:420px}h1{font-size:30px;margin:0 0 20px}b{display:block;font-size:64px;letter-spacing:8px;color:#ffd23a;margin:4px 0 24px}a{display:block;color:#fff}.go{background:#1fa83a;border:4px solid #c8ffb0;border-radius:40px;padding:18px;font-size:24px;text-decoration:none;margin-bottom:22px}.st{font-size:16px;font-weight:500}</style>
<main><h1>${t[0]}</h1>${t[2]}<b dir="ltr">${code}</b><a class="go" href="${open}">${t[1]}</a><a class="st" href="${store}">${t[3]}</a></main></html>`;
  return new Response(html, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" } });
}

export class Room extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.rate = new Map();
  }

  peers() {
    const out = new Map();
    for (const ws of this.ctx.getWebSockets()) {
      const a = ws.deserializeAttachment();
      if (a && a.id && ws.readyState === 1) out.set(a.id, ws);
    }
    return out;
  }

  async fetch(req) {
    const url = new URL(req.url);
    const peers = this.peers();
    const host = url.pathname === "/host";
    if (host && this.ctx.getWebSockets().length) return new Response("taken", { status: 409 });
    const [client, ws] = Object.values(new WebSocketPair());
    const why = host ? "" : !peers.has(1) ? "none" : peers.size >= MAX_PEERS ? "full" : "";
    if (why) {
      ws.accept();
      ws.send(JSON.stringify({ t: "no", why }));
      setTimeout(() => { try { ws.close(4000, why); } catch (e) { /* closed */ } }, 1500);      // let the phone read the reason first
      return new Response(null, { status: 101, webSocket: client });
    }
    let id = 1;
    if (!host) {
      const last = peers.get(1).deserializeAttachment();
      id = (last.next || 2);
      while (peers.has(id)) id = id >= 250 ? 2 : id + 1;
      peers.get(1).serializeAttachment({ ...last, next: id >= 250 ? 2 : id + 1 });
    }
    this.ctx.acceptWebSocket(ws);
    ws.serializeAttachment({ id });
    ws.send(JSON.stringify({ t: "hi", id, peers: [...peers.keys()], code: url.searchParams.get("code") || "" }));
    for (const other of peers.values()) this.say(other, JSON.stringify({ t: "in", id }));
    return new Response(null, { status: 101, webSocket: client });
  }

  say(ws, data) {
    try { ws.send(data); } catch (e) { /* closing */ }
  }

  webSocketMessage(ws, msg) {
    const me = ws.deserializeAttachment();
    if (!me || !me.id) return;
    const now = Date.now();
    let r = this.rate.get(me.id);
    if (!r || now - r.t >= 1000) this.rate.set(me.id, (r = { t: now, n: 0 }));
    if (++r.n > MAX_RATE) return this.drop(ws, 4008, "rate");
    if (typeof msg === "string") {
      if (msg === '{"t":"bye"}') return this.drop(ws, 1000, "bye");
      if (me.id !== 1 || msg.length > 200) return;
      let d;
      try { d = JSON.parse(msg); } catch (e) { return; }
      if (d && d.t === "kick" && d.id !== 1) {
        const p = this.peers().get(d.id);
        if (p) this.drop(p, 4001, "kick");
      }
      return;
    }
    if (msg.byteLength > MAX_FRAME) return this.drop(ws, 4009, "size");
    const b = new Uint8Array(msg);
    const peers = this.peers();
    peers.delete(me.id);
    const out = new Map();
    let p = 0;
    while (p < b.length) {
      const n = b[p++];
      const to = n ? b.subarray(p, p + n) : [...peers.keys()];
      p += n;
      if (p + 2 > b.length) return;
      const size = b[p] | (b[p + 1] << 8);
      if (p + 2 + size > b.length) return;
      const part = b.subarray(p, p + 2 + size);
      p += 2 + size;
      for (const id of to) {
        if (!peers.has(id)) continue;
        if (!out.has(id)) out.set(id, []);
        out.get(id).push(part);
      }
    }
    for (const [id, parts] of out) {
      const buf = new Uint8Array(1 + parts.reduce((s, x) => s + x.length, 0));
      buf[0] = me.id;
      let at = 1;
      for (const x of parts) { buf.set(x, at); at += x.length; }
      this.say(peers.get(id), buf);
    }
  }

  drop(ws, code, why) {
    this.gone(ws);
    try { ws.close(code, why); } catch (e) { /* closed */ }
  }

  gone(ws) {
    const a = ws.deserializeAttachment();
    if (!a || !a.id) return;
    ws.serializeAttachment({});
    this.rate.delete(a.id);
    const peers = this.peers();
    if (a.id === 1) {
      for (const p of peers.values()) {
        p.serializeAttachment({});
        this.say(p, JSON.stringify({ t: "end" }));
        try { p.close(4002, "host left"); } catch (e) { /* closed */ }
      }
    } else {
      for (const p of peers.values()) this.say(p, JSON.stringify({ t: "out", id: a.id }));
    }
  }

  webSocketClose(ws, code) {
    this.gone(ws);
    try { ws.close(code === 1005 || code === 1006 ? 1000 : code, ""); } catch (e) { /* closed */ }
  }

  webSocketError(ws) {
    this.gone(ws);
  }
}
