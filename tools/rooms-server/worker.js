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
    if (path === "/privacy") return privacy();
    const s = path.match(/^\/s\/([a-z]{3,4})\/([0-9a-f]{16})$/);
    if (s) {
      if (crowded(req.headers.get("CF-Connecting-IP") || "")) return new Response('{"e":"busy"}', { status: 429 });
      return env.VAULT.get(env.VAULT.idFromName("p:" + s[2])).fetch(req);
    }
    if (path.startsWith("/b/")) return env.BOARD.get(env.BOARD.idFromName("main")).fetch(req);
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

// Too many calls from one address in a minute (kept in memory only, never stored).
const calls = new Map();
let callsAt = 0;
function crowded(ip) {
  const now = Date.now();
  if (now - callsAt > 60000) { calls.clear(); callsAt = now; }
  const n = (calls.get(ip) || 0) + 1;
  calls.set(ip, n);
  return n > 120;
}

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

// ------------------------------------------------------------------ Leaderboard (opt-in, weekly)
// Kept per player: a random id, a hash of a random key made on the phone, a ready-made name (three numbers),
// the country the player picked, the character shown, and the best time of the week on each track.
// Daily challenge: one track for everybody each day; the movement recording of the day's leader is kept for that day.
// No typed text, no device identifier, no IP address is stored. Two weeks of times; players idle for 90 days are erased.
const TRACKS = {      // len: metres, best: seconds of a very good run at the fast pace, vmax: m/s over two seconds (measured: tools/pace_ref.gd, plus a margin)
  waterfalls: { len: 1430, best: 84, vmax: 34 }, forest: { len: 1570, best: 91, vmax: 34 }, desert: { len: 1570, best: 90, vmax: 35 },
  city: { len: 1590, best: 91, vmax: 36 }, snow: { len: 1500, best: 81, vmax: 41 }, volcano: { len: 1874, best: 100, vmax: 53 },
};
const IDS = Object.keys(TRACKS);
const DAY = 86400000;
const TICKET = 30 * 60000;
const TOP = 50;
const weekOf = (t) => Math.floor((t / DAY + 3) / 7);      // weeks start on Monday, UTC
const weekEnd = (w) => (w * 7 + 4) * DAY;

const dayOf = (t) => Math.floor(t / DAY);
export const dailyTrack = (day) => IDS[(day * 7 + 3) % IDS.length];

export const points = (track, ms) => (ms > 0 ? Math.round(1000 * Math.min(1.5, (TRACKS[track].best * 950) / ms) ** 2) : 0);

// Is this recording a possible race? rec = [time in 1/100 s, progress in 1/10 m, ...]
export function check(track, ms, rec) {
  const T = TRACKS[track];
  if (!T || !Number.isInteger(ms) || ms < T.best * 750 || ms > 900000) return "time";
  if (!Array.isArray(rec) || rec.length % 2 || rec.length < ms / 500 || rec.length > 4000 || !rec.every(Number.isInteger)) return "rec";
  const n = rec.length / 2;
  if (rec[0] > 200 || rec[1] > 400) return "start";
  if (Math.abs(rec[2 * n - 2] * 10 - ms) > 1500 || rec[2 * n - 1] < T.len * 10 - 300) return "end";
  let back = 0;
  for (let i = 1; i < n; i++) {
    const dt = rec[2 * i] - rec[2 * i - 2];
    const dp = rec[2 * i + 1] - rec[2 * i - 1];
    if (dt <= 0 || dt > 300) return "gap";
    if (dp < 0) back -= dp;
  }
  if (back > 3000) return "back";
  for (let i = 0, j = 0; j < n; j++) {
    while (rec[2 * j] - rec[2 * i] >= 200) {
      if ((rec[2 * j + 1] - rec[2 * i + 1]) / 10 > (T.vmax * (rec[2 * j] - rec[2 * i])) / 100) return "speed";
      i++;
    }
  }
  return "";
}

const hex = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");
const sha = async (s) => hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)));
const int = (v, lo, hi) => Math.min(hi, Math.max(lo, Number.isFinite(+v) ? Math.floor(+v) : lo));

export class Board extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec(`CREATE TABLE IF NOT EXISTS players(id TEXT PRIMARY KEY, k TEXT, a INT, b INT, n INT, cc TEXT, ch TEXT, co INT, seen INT) WITHOUT ROWID`);
    this.sql.exec(`CREATE TABLE IF NOT EXISTS times(week INT, track TEXT, id TEXT, ms INT, PRIMARY KEY(week, track, id)) WITHOUT ROWID`);
    this.sql.exec(`CREATE TABLE IF NOT EXISTS days(day INT, id TEXT, ms INT, PRIMARY KEY(day, id)) WITHOUT ROWID`);
    this.sql.exec(`CREATE TABLE IF NOT EXISTS ghosts(day INT PRIMARY KEY, id TEXT, ms INT, data TEXT)`);
    this.day = -1;
    this.hits = new Map();
    this.week = -1;
    ctx.blockConcurrencyWhile(async () => {
      this.secret = await ctx.storage.get("secret");
      if (!this.secret) await ctx.storage.put("secret", (this.secret = crypto.randomUUID() + crypto.randomUUID()));
    });
  }

  // Everything of the current week lives in memory while the object is awake: ranks cost no database reads.
  load(now) {
    const w = weekOf(now);
    if (w === this.week) return;
    if (this.sql.exec("SELECT 1 FROM times WHERE week < ? LIMIT 1", w - 1).toArray().length) this.sql.exec("DELETE FROM times WHERE week < ?", w - 1);
    this.sql.exec("DELETE FROM players WHERE seen < ?", Math.floor(now / DAY) - 90);
    this.week = w;
    this.who = new Map();
    for (const p of this.sql.exec("SELECT * FROM players")) this.who.set(p.id, p);
    this.now = this.read(w);
    this.old = null;
  }

  today(day) {
    if (this.day === day) return;
    if (this.day >= 0 || this.sql.exec("SELECT 1 FROM days WHERE day < ? LIMIT 1", day).toArray().length) {
      this.sql.exec("DELETE FROM days WHERE day < ?", day);
      this.sql.exec("DELETE FROM ghosts WHERE day < ?", day);
    }
    this.day = day;
    this.dl = [];
    for (const r of this.sql.exec("SELECT id, ms FROM days WHERE day = ?", day)) if (this.who.has(r.id)) this.dl.push([r.ms, r.id]);
    this.dl.sort((x, y) => x[0] - y[0]);
  }

  read(w) {
    const B = { all: [] };
    for (const t of IDS) B[t] = [];
    const best = new Map();
    for (const r of this.sql.exec("SELECT track, id, ms FROM times WHERE week = ?", w)) {
      if (!B[r.track] || !this.who.has(r.id)) continue;
      B[r.track].push([r.ms, r.id]);
      if (!best.has(r.id)) best.set(r.id, {});
      best.get(r.id)[r.track] = r.ms;
    }
    for (const [id, m] of best) B.all.push([-this.total(m), id]);
    for (const t in B) B[t].sort((x, y) => x[0] - y[0]);
    B.best = best;
    return B;
  }

  total(m) {
    let s = 0;
    for (const t in m) s += points(t, m[t]);
    return s;
  }

  move(list, id, v) {      // smaller is better
    const i = list.findIndex((e) => e[1] === id);
    if (i >= 0) list.splice(i, 1);
    let lo = 0, hi = list.length;
    while (lo < hi) {
      const m = (lo + hi) >> 1;
      if (list[m][0] <= v) lo = m + 1; else hi = m;
    }
    list.splice(lo, 0, [v, id]);
  }

  row(e, r) {
    const p = this.who.get(e[1]);
    return { id: e[1], r, v: Math.abs(e[0]), a: p.a, b: p.b, n: p.n, cc: p.cc, ch: p.ch, co: p.co };
  }

  // The first places, my own place, and the player just above me.
  view(list, me, keep) {
    const top = [];
    let r = 0, mine = null, up = null, prev = null;
    for (const e of list) {
      if (!keep(e[1])) continue;
      r++;
      if (top.length < TOP) top.push(this.row(e, r));
      if (e[1] === me) {
        mine = this.row(e, r);
        up = prev && this.row(prev, r - 1);
      }
      prev = e;
    }
    return { top, me: mine, up, total: r };
  }

  busy(key, max, span, now) {
    if (this.hits.size > 20000) this.hits.clear();
    const h = this.hits.get(key);
    if (!h || now - h.t > span) this.hits.set(key, { t: now, n: 1 });
    else if (++h.n > max) return true;
    return false;
  }

  async sign(s) {
    return (await sha(this.secret + "|" + s)).slice(0, 32);
  }

  face(d) {
    return {
      a: int(d.a, 0, 19), b: int(d.b, 0, 19), n: int(d.n, 1, 999),
      cc: /^[A-Z]{2}$/.test(d.cc) ? d.cc : "", ch: /^[a-z]{2,8}$/.test(d.ch) ? d.ch : "fox", co: int(d.co, 0, 6),
    };
  }

  async fetch(req) {
    const out = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });
    if (req.method !== "POST") return out({ e: "post" }, 405);
    const raw = await req.text();
    if (raw.length > 60000) return out({ e: "size" }, 413);
    let d;
    try { d = JSON.parse(raw); } catch (e) { return out({ e: "json" }, 400); }
    if (!d || typeof d !== "object") return out({ e: "json" }, 400);
    const now = Date.now();
    const act = new URL(req.url).pathname.slice(3);
    this.load(now);
    this.today(dayOf(now));
    const dleft = Math.max(0, Math.floor(((this.day + 1) * DAY - now) / 1000));
    const left = Math.max(0, Math.floor((weekEnd(this.week) - now) / 1000));
    if (act === "new") {
      if (this.busy("ip" + req.headers.get("CF-Connecting-IP"), 60, 3600000, now) || this.busy("new", 3000, 3600000, now)) return out({ e: "busy" }, 429);
      if (typeof d.key !== "string" || !/^[0-9a-f]{32}$/.test(d.key)) return out({ e: "key" }, 400);
      const id = hex(crypto.getRandomValues(new Uint8Array(8)));
      const p = { id, k: await sha(d.key), ...this.face(d), seen: Math.floor(now / DAY) };
      this.sql.exec("INSERT INTO players VALUES (?,?,?,?,?,?,?,?,?)", p.id, p.k, p.a, p.b, p.n, p.cc, p.ch, p.co, p.seen);
      this.who.set(id, p);
      return out({ id, week: this.week });
    }
    const p = this.who.get(d.id);
    if (!p || typeof d.key !== "string" || p.k !== (await sha(d.key))) return out({ e: "who" }, 401);
    if (this.busy(p.id, 90, 60000, now)) return out({ e: "busy" }, 429);
    const today = Math.floor(now / DAY);
    if (p.seen !== today) {
      p.seen = today;
      this.sql.exec("UPDATE players SET seen=? WHERE id=?", today, p.id);
    }
    if (act === "me") {
      const f = this.face(d);
      if (Object.keys(f).some((k) => f[k] !== p[k])) {
        Object.assign(p, f);
        this.sql.exec("UPDATE players SET a=?,b=?,n=?,cc=?,ch=?,co=? WHERE id=?", p.a, p.b, p.n, p.cc, p.ch, p.co, p.id);
      }
      return out({ ok: 1 });
    }
    if (act === "del") {
      this.sql.exec("DELETE FROM times WHERE id=?", p.id);
      this.sql.exec("DELETE FROM days WHERE id=?", p.id);
      this.sql.exec("DELETE FROM ghosts WHERE id=?", p.id);
      this.sql.exec("DELETE FROM players WHERE id=?", p.id);
      this.day = -1;
      this.who.delete(p.id);
      this.now = this.read(this.week);
      this.old = null;
      return out({ ok: 1 });
    }
    if (act === "go") {
      if (!TRACKS[d.track]) return out({ e: "track" }, 400);
      const s = `${p.id}|${d.track}|${now}`;
      return out({ ticket: `${now}.${await this.sign(s)}` });
    }
    if (act === "run") {
      if (!TRACKS[d.track]) return out({ e: "track" }, 400);
      const [t0, sig] = String(d.ticket).split(".");
      if (sig !== (await this.sign(`${p.id}|${d.track}|${t0}`)) || now - t0 > TICKET + d.ms) return out({ e: "ticket" }, 403);
      if (now - t0 < d.ms - 1000) return out({ e: "clock" }, 403);
      const bad = check(d.track, d.ms, d.rec);
      if (bad) return out({ e: bad }, 422);
      const m = this.now.best.get(p.id) || {};
      const was = m[d.track] || 0;
      const better = !was || d.ms < was;
      if (better) {
        m[d.track] = d.ms;
        this.now.best.set(p.id, m);
        this.sql.exec("INSERT OR REPLACE INTO times VALUES (?,?,?,?)", this.week, d.track, p.id, d.ms);
        this.move(this.now[d.track], p.id, d.ms);
        this.move(this.now.all, p.id, -this.total(m));
      }
      const v = this.view(this.now[d.track], p.id, () => true);
      const res = { better, was, best: m[d.track], me: v.me, up: v.up, total: v.total, left };
      if (d.daily && dayOf(+t0) === this.day && d.track === dailyTrack(this.day)) {
        const mine = this.dl.find((e) => e[1] === p.id);
        const first = this.dl[0];
        const good = !mine || d.ms < mine[0];
        if (good) {
          this.sql.exec("INSERT OR REPLACE INTO days VALUES (?,?,?)", this.day, p.id, d.ms);
          this.move(this.dl, p.id, d.ms);
          if ((!first || d.ms < first[0]) && typeof d.ghost === "string" && d.ghost.length < 40000 && /^[A-Za-z0-9+/]+=*$/.test(d.ghost))
            this.sql.exec("INSERT OR REPLACE INTO ghosts VALUES (?,?,?,?)", this.day, p.id, d.ms, d.ghost);
        }
        const w = this.view(this.dl, p.id, () => true);
        Object.assign(res, { daily: 1, better: good, best: w.me.v, me: w.me, up: w.up, total: w.total, first: !mine });
      }
      return out(res);
    }
    if (act === "top") {
      const daily = d.track === "day";
      const list = daily ? this.dl : this.now[d.track === "all" || TRACKS[d.track] ? d.track : "all"];
      const pals = new Set([p.id, ...(Array.isArray(d.pals) ? d.pals.slice(0, 200) : [])]);
      const keep = d.scope === "country" ? (id) => this.who.get(id).cc === p.cc : d.scope === "friends" ? (id) => pals.has(id) : () => true;
      return out({ ...this.view(list, p.id, keep), mine: this.now.best.get(p.id) || {}, left: daily ? dleft : left, week: this.week, day: this.day, dtrack: dailyTrack(this.day) });
    }
    if (act === "ghost") {
      const g = this.sql.exec("SELECT id, ms, data FROM ghosts WHERE day = ?", this.day).toArray()[0];
      return out(g && g.id !== p.id && this.who.has(g.id) ? { ms: g.ms, data: g.data, by: this.row([g.ms, g.id], 1) } : { none: 1 });
    }
    if (act === "last") {      // my place last week, for the reward
      this.old = this.old || this.read(this.week - 1);
      const v = this.view(this.old.all, p.id, () => true);
      return out({ week: this.week - 1, r: v.me ? v.me.r : 0, v: v.me ? v.me.v : 0, total: v.total });
    }
    return out({ e: "what" }, 404);
  }
}

// ------------------------------------------------------------------ Saved progress and gem packs
// One object per save code ("p:" + id). The phone derives id and key from the code; only a hash of the key is kept.
// Holds the last progress sent by the phone (no name, no device identifier, no address) and the gem packs paid for it.
// One object per receipt ("t:" + hash) remembers which save it was used for: a receipt pays once, for one save.
// مفتاح ترخيص التطبيق في بلاي كونسول: عام، يتحقق من توقيع الإيصال ولا يستطيع صنع واحد.
const PLAY_KEY = "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAzPYIqyRspRBqhJZ0gvJURfOKOB9HQ+1DpiRh85D5SdLoiuIEJYbaeN0L7Q2fyqM3DuebQyCnBO1uoEHjbAmxB2vZDlpsQeVNqkFKWO3dFDDkf2Tck8aqvhTstHNFs0Ci9LzITsm7loOsEYXaUzAd/oSQ6tzVeankeuPrWpLfL/uIMw0320QZg++iidT0aiu7Nvls4Jer+3dQ/jAvNjl+ZhY2ENOr89YqUpPHCCpSXBbF6PL3jmh36zYY5vGaUUchiFpcqCONcujaazD87ikilrUuYpBj26LB5ukcG2Vdo4S4TNvlfnigAwemgbPtzrrxoFa9P9RD2CgTGLykwG4v4QIDAQAB";
const PACKS = { gems_50: 50, gems_140: 140, gems_300: 300, gems_650: 650, gems_1400: 1400, gems_3000: 3000 };
const PACKAGE = "com.crazyrush.game";
const IDLE_DAYS = 400;

// The receipt must carry Google Play's signature, made with a private key only Google has. SHA1withRSA, app licence key.
export async function genuine(json, sig, pub) {
  try {
    const raw = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
    const key = await crypto.subtle.importKey("spki", raw(pub), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-1" }, false, ["verify"]);
    return await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, raw(sig), new TextEncoder().encode(json));
  } catch (e) {
    return false;
  }
}

export class Vault extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec("CREATE TABLE IF NOT EXISTS me(k INT PRIMARY KEY, hash TEXT, dev TEXT, rev INT, at INT, sum TEXT, data TEXT)");
    this.sql.exec("CREATE TABLE IF NOT EXISTS buys(tok TEXT PRIMARY KEY, sku TEXT, n INT, at INT, got INT) WITHOUT ROWID");
    this.sql.exec("CREATE TABLE IF NOT EXISTS owner(k INT PRIMARY KEY, id TEXT)");
  }

  // Called on the receipt's own object: the first save that asks keeps it.
  claim(id) {
    const o = this.sql.exec("SELECT id FROM owner").toArray()[0];
    if (!o) this.sql.exec("INSERT INTO owner VALUES (1, ?)", id);
    return o ? o.id : id;
  }

  async alarm() {      // a save nobody opened for a long time is erased, unless something was bought with it
    const m = this.sql.exec("SELECT at FROM me").toArray()[0];
    if (!m) return;
    if (Date.now() - m.at < IDLE_DAYS * DAY || this.sql.exec("SELECT 1 FROM buys LIMIT 1").toArray().length) return this.ctx.storage.setAlarm(Date.now() + 60 * DAY);
    this.sql.exec("DELETE FROM me");
  }

  owed() {
    return this.sql.exec("SELECT tok, sku, n FROM buys WHERE got = 0").toArray();
  }

  async fetch(req) {
    const out = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });
    if (req.method !== "POST") return out({ e: "post" }, 405);
    const raw = await req.text();
    if (raw.length > 90000) return out({ e: "size" }, 413);
    let d;
    try { d = JSON.parse(raw); } catch (e) { return out({ e: "json" }, 400); }
    if (!d || typeof d.key !== "string" || !/^[0-9a-f]{32}$/.test(d.key) || typeof d.dev !== "string" || !/^[0-9a-f]{16}$/.test(d.dev)) return out({ e: "key" }, 400);
    const [, , act, id] = new URL(req.url).pathname.split("/");
    const now = Date.now();
    const hash = await sha(d.key);
    let m = this.sql.exec("SELECT * FROM me").toArray()[0];
    if (!m) {
      if (act !== "put" && act !== "buy") return out({ e: "who" }, 404);
      m = { hash, dev: d.dev, rev: 0, at: now, sum: "{}", data: "" };
      this.sql.exec("INSERT INTO me VALUES (1,?,?,?,?,?,?)", m.hash, m.dev, m.rev, m.at, m.sum, m.data);
      await this.ctx.storage.setAlarm(now + IDLE_DAYS * DAY);
    }
    if (m.hash !== hash) return out({ e: "key" }, 401);
    if (act === "look" || act === "take") {      // look: what is saved. take: this phone continues it, the former phone stops
      if (act === "take") this.sql.exec("UPDATE me SET dev = ?", d.dev);
      return out({ rev: m.rev, at: m.at, sum: JSON.parse(m.sum), ...(act === "take" ? { data: m.data } : {}) });
    }
    if (act === "wipe") {
      this.sql.exec("DELETE FROM me");
      this.sql.exec("DELETE FROM buys");
      return out({ ok: 1 });
    }
    if (m.dev !== d.dev) return out({ e: "moved" }, 409);
    if (act === "put") {
      if (typeof d.data !== "string" || !/^[A-Za-z0-9+/]+=*$/.test(d.data) || typeof d.sum !== "object") return out({ e: "data" }, 400);
      const sum = {};
      for (const k of ["coins", "gems", "races", "wins", "xp", "stars"]) sum[k] = int(d.sum[k], 0, 1e9);
      this.sql.exec("UPDATE me SET rev = ?, at = ?, sum = ?, data = ?", m.rev + 1, now, JSON.stringify(sum), d.data);
      for (const t of Array.isArray(d.got) ? d.got.slice(0, 50) : []) this.sql.exec("UPDATE buys SET got = 1 WHERE tok = ?", String(t));
      return out({ ok: 1, rev: m.rev + 1, at: now, owed: this.owed(), shop: (this.env.GP_KEY || PLAY_KEY) ? 1 : 0 });
    }
    if (act === "buy") {
      if (!(this.env.GP_KEY || PLAY_KEY)) return out({ e: "setup" }, 503);
      if (typeof d.json !== "string" || typeof d.sig !== "string" || !(await genuine(d.json, d.sig, (this.env.GP_KEY || PLAY_KEY)))) return out({ e: "fake" }, 403);
      let b;
      try { b = JSON.parse(d.json); } catch (e) { return out({ e: "json" }, 400); }
      const n = PACKS[b.productId];
      if (b.packageName !== PACKAGE || !n || (b.purchaseState || 0) !== 0 || typeof b.purchaseToken !== "string") return out({ e: "fake" }, 403);
      const tok = (await sha(b.purchaseToken)).slice(0, 32);
      const own = await this.env.VAULT.get(this.env.VAULT.idFromName("t:" + tok)).claim(id);
      if (own !== id) return out({ e: "used" }, 409);
      this.sql.exec("INSERT OR IGNORE INTO buys VALUES (?,?,?,?,0)", tok, b.productId, n * int(b.quantity || 1, 1, 10), now);
      return out({ ok: 1, tok, owed: this.owed() });
    }
    return out({ e: "what" }, 404);
  }
}

// The privacy policy (PRIVACY.md), at a public address that does not depend on the code repository.
function privacy() {
  return new Response(POLICY, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600" } });
}
const POLICY = "<!doctype html><html lang=\"ar\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Crazy Rush: Privacy</title><style>body{margin:0;background:#f4f7ff;color:#14204a;font:17px/1.7 system-ui,sans-serif}article{max-width:760px;margin:auto;padding:24px 20px}h1{font-size:28px}h2{font-size:20px;margin-top:30px}a{color:#1f63d8;word-break:break-all}hr{border:0;border-top:1px solid #c5d0ee}</style><p style=\"text-align:center;margin:18px 0 0\"><a href=\"#en\">English</a></p><article dir=\"rtl\"><h1>سياسة الخصوصية — Crazy Rush</h1><p>آخر تحديث: 28 ديسمبر 2026</p><p><b>Crazy Rush</b> لعبة سباق مجانية يطوّرها Ali Derbal. وُضعت هذه السياسة لتشرح ببساطة ما الذي يحدث لبياناتك.</p><h2>ما تحفظه اللعبة</h2><ul><li>على هاتفك: تقدّمك (العملات، الجواهر، الأزياء، الشخصيات، أفضل الأزمنة وتسجيل أفضل سباق) والإعدادات والاسم الذي تختاره. لا حسابات ولا كلمات سر.</li><li>الاسم الذي تكتبه والإعدادات وتسجيل السباقات تبقى <b>على هاتفك فقط</b>.</li></ul><h2>حفظ التقدم على الإنترنت</h2><ul><li>كي لا يضيع تقدمك أو ما اشتريته عند تغيير الهاتف أو حذف اللعبة، نحفظ نسخة من <b>التقدم وحده</b> (العملات والجواهر والأزياء والنجوم والأزمنة) على خادمنا (Cloudflare) تحت <b>رمز عشوائي</b> تصنعه اللعبة. النسخة لا تحوي اسمك، ولا معرّف جهازك، ولا بريدك، ولا عنوان IP.</li><li>يُحفظ الرمز نفسه في خدمة Block Store من Google على هاتفك (ومع النسخ الاحتياطي لهاتفك إن كان مفعّلًا) كي تستعيد اللعبة تقدمك وحدها. من يملك الرمز يستطيع فتح تقدمك، فلا تعطه لأحد.</li><li>يمكنك إيقاف هذا الحفظ وحذف النسخة فورًا: حسابي ← حفظ التقدم ← «احذف النسخة من الخادم». والنسخة التي لا تُفتح مدة 400 يوم تُمحى وحدها (إلا إن كان فيها شراء بالمال).</li></ul><h2>الشراء (اختياري)</h2><ul><li>يمكن شراء الجواهر بالمال من Google Play. الدفع كله عند Google: <b>لا نرى بطاقتك ولا اسمك ولا بريدك</b>.</li><li>يصلنا من Google إيصال الشراء (رقم الطلب والمنتج ورمز الشراء والوقت) فنتحقق منه على خادمنا، ونحفظ بصمة الرمز والمنتج والوقت مع نسخة تقدمك كي لا يُستعمل الإيصال مرتين. سياسة Google: <a href=\"https://policies.google.com/privacy\">https://policies.google.com/privacy</a></li><li>ننصح الأهل بتفعيل طلب كلمة السر لكل عملية شراء في متجر Google Play.</li></ul><h2>التذكير اليومي</h2><p>إشعار واحد في اليوم على الأكثر، يصنعه هاتفك نفسه ولا يُرسل من خادم. يتوقف وحده بعد أيام قليلة بلا لعب، ويمكنك إيقافه من الإعدادات ← خيارات متقدمة.</p><h2>مقطع أجمل لقطة</h2><p>يُصنع على هاتفك، ولا يخرج منه إلا إذا شاركته أنت.</p><h2>اللعب مع الأصدقاء عبر الواي فاي</h2><p>حين تفتح غرفة أو تدخلها، تتبادل الهواتف على الشبكة نفسها مباشرة: الاسم الذي اخترته، وشخصيتك وزيّك، وحركة السباق. لا تمر هذه البيانات بالإنترنت ولا تُحفظ بعد السباق.</p><h2>اللعب مع الأصدقاء عبر الإنترنت</h2><ul><li>إن أنشأت «غرفة أصدقاء» أو دخلتها برمزها، يمر الاسم الذي اخترته وشخصيتك وزيّك وحركة السباق عبر خادم وسيط (Cloudflare) إلى اللاعبين الموجودين في غرفتك وحدهم. الخادم ينقلها لحظتها <b>ولا يحفظها</b>.</li><li>لا يدخل الغرفة إلا من يعرف رمزها. لا دردشة مفتوحة (عبارات جاهزة فقط)، ولا صور، ولا بحث عن غرباء.</li><li>لإتمام الاتصال تعالج Cloudflare عنوان IP: <a href=\"https://www.cloudflare.com/privacypolicy/\">https://www.cloudflare.com/privacypolicy/</a></li><li>إن لم تستعمل هذه الميزة فلا يحدث أي من ذلك.</li></ul><h2>الصدارة (اختيارية)</h2><ul><li>لا يبدأ شيء من هذا إلا إذا ضغطت «انضم» في شاشة الصدارة.</li><li>نحفظ على خادمنا (Cloudflare): رقمًا عشوائيًا أنشأناه لك، واسمًا <b>جاهزًا</b> تختاره اللعبة (مثل «الثعلب السريع 482») لا اسمك، والبلد <b>الذي تختاره أنت</b> من قائمة، وشخصيتك في اللعبة، وأفضل زمن لك هذا الأسبوع في كل حلبة. يرى اللاعبون الآخرون الاسم الجاهز والبلد والشخصية والزمن.</li><li>يُرسل تسجيل مختصر لتقدمك في السباق للتحقق من الزمن، ثم <b>لا يُحفظ</b>. والاستثناء هو «تحدي اليوم»: نحفظ تسجيل حركة شخصية المتصدر حتى نهاية اليوم ليسابقه الآخرون كطيف.</li><li>لا نأخذ موقعك، ولا معرّف جهازك، ولا نحفظ عنوان IP (تعالجه Cloudflare لإتمام الاتصال، ونعدّ به مؤقتًا في الذاكرة لمنع التسجيل الآلي).</li><li>إن دخلت غرفة أصدقاء، يتبادل هاتفك مع هواتفهم رقم الصدارة العشوائي ليظهروا في لوحة «أصدقائي». تبقى هذه القائمة على هاتفك، ويُرسل ما فيها من أرقام لعرض اللوحة دون أن يُحفظ.</li><li>الأزمنة تُمحى بعد أسبوعين على الأكثر، والسجل كله بعد 90 يومًا بلا لعب. ولمحوه فورًا: الصدارة ← ملفي ← «احذف بياناتي من الصدارة». امحه قبل حذف اللعبة، أو اتركه يُمحى بعد 90 يومًا.</li></ul><h2>تقرير الأداء</h2><p>زر «أرسل تقرير الأداء» في الإعدادات يكتب نوع الهاتف وسرعة اللعبة في رسالة <b>ترسلها أنت بنفسك</b> إن شئت. لا تُرسل اللعبة شيئًا وحدها.</p><h2>الإعلانات</h2><ul><li>الإعلانات <b>اختيارية</b>: لا يظهر أي إعلان إلا إذا ضغطت أنت زر «شاهد إعلانًا» لتحصل على مكافأة.</li><li>يعرضها Google AdMob. كل طلب إعلان من اللعبة موسوم بأنه موجّه للأطفال، وبمحتوى مناسب للجميع (G)، فلا تُعرض إعلانات مخصّصة. واللعبة لا تطلب إذن معرّف الإعلانات في أندرويد.</li><li>لعرض الإعلان ومنع الاحتيال قد تعالج Google بيانات تقنية مثل عنوان IP (ومنه موقع تقريبي)، ومعرّفات تقنية للجهاز، ومعلومات تشخيص عن الأداء، والتفاعل مع الإعلان. التفاصيل: <a href=\"https://policies.google.com/technologies/partner-sites\">https://policies.google.com/technologies/partner-sites</a></li></ul><h2>الأطفال</h2><p>اللعبة مناسبة لكل الأعمار. لا نطلب من الأطفال ولا من غيرهم أي معلومات شخصية. ننصح الطفل ألا يكتب اسمه الحقيقي الكامل كاسم لاعب.</p><h2>الأذونات</h2><p>الإنترنت وحالة الشبكة والواي فاي (للإعلانات ولغرفة الأصدقاء وللصدارة ولحفظ التقدم) والاهتزاز والشراء من Google Play والإشعارات (إن سمحت بها). لا كاميرا، ولا ميكروفون، ولا موقع، ولا جهات اتصال، ولا ملفات.</p><h2>التواصل</h2><p>لأي سؤال: derbalali.bjtr@gmail.com</p><p>إن تغيّرت هذه السياسة فستُنشر النسخة الجديدة في هذه الصفحة مع تاريخها.</p></article><hr><article id=\"en\" lang=\"en\" dir=\"ltr\"><h1>Privacy Policy — Crazy Rush</h1><p>Last updated: 28 December 2026</p><p><b>Crazy Rush</b> is a free racing game developed by Ali Derbal. This policy explains what happens to your data.</p><h2>What the game stores</h2><ul><li>On your phone: your progress (coins, gems, costumes, characters, best times and the recording of your best run), your settings and the player name you choose. There are no accounts and no passwords.</li><li>The name you type, your settings and race recordings stay <b>on your phone only</b>.</li></ul><h2>Progress saved online</h2><ul><li>So that your progress and purchases are not lost when you change phones or uninstall the game, we keep a copy of the <b>progress only</b> (coins, gems, costumes, stars, times) on our server (Cloudflare) under a <b>random code</b> made by the game. The copy contains no name, no device identifier, no e-mail and no IP address.</li><li>The code itself is kept in Google's Block Store on your phone (and in your phone's own backup if it is on), so the game can bring your progress back by itself. Anyone who has the code can open your progress, so do not share it.</li><li>You can stop this and delete the copy at once: My account → Saved progress → \"Delete the copy from the server\". A copy that is not opened for 400 days is erased by itself (unless it holds something bought with money).</li></ul><h2>Purchases (optional)</h2><ul><li>Gems can be bought with money through Google Play. Payment is handled entirely by Google: <b>we never see your card, name or e-mail</b>.</li><li>We receive the purchase receipt from Google (order number, product, purchase token and time), check it on our server, and keep a fingerprint of the token, the product and the time with your saved progress so that a receipt cannot be used twice. Google's policy: <a href=\"https://policies.google.com/privacy\">https://policies.google.com/privacy</a></li><li>We advise parents to require the password for every purchase in the Google Play store.</li></ul><h2>Daily reminder</h2><p>One notification a day at most, made by your phone itself and not sent from a server. It stops by itself after a few days without playing, and you can turn it off in Settings → Advanced options.</p><h2>Best-moment clip</h2><p>It is made on your phone and leaves it only if you share it.</p><h2>Playing with friends over Wi-Fi</h2><p>When you open or join a room, the phones on the same network exchange directly the player name you chose, your character and costume, and the movement of the race. This data does not go through the internet and is not kept after the race.</p><h2>Playing with friends over the internet</h2><ul><li>If you create a \"friends room\" or join one with its code, the player name you chose, your character and costume, and the movement of the race pass through a relay server (Cloudflare) to the players in your room only. The server forwards this data instantly and <b>does not store it</b>.</li><li>Only people who know the code can enter. There is no free chat (only a few preset phrases), no pictures and no search for strangers.</li><li>To make the connection, Cloudflare processes your IP address: <a href=\"https://www.cloudflare.com/privacypolicy/\">https://www.cloudflare.com/privacypolicy/</a></li><li>If you do not use this feature, none of this happens.</li></ul><h2>Leaderboard (optional)</h2><ul><li>None of this starts unless you press \"Join\" on the leaderboard screen.</li><li>We keep on our server (Cloudflare): a random number we create for you, a <b>ready-made</b> name chosen by the game (such as \"Swift Fox 482\"), not your name, the country <b>you pick</b> from a list, your game character, and your best time of the week on each track. Other players see the ready-made name, country, character and time.</li><li>A short recording of your progress in the race is sent to check the time and is <b>not stored</b>. The one exception is the daily challenge: the movement of the leader's character is kept until the end of that day so others can race against it as a ghost.</li><li>We do not take your location or any device identifier, and we do not store your IP address (Cloudflare processes it to make the connection, and we count it briefly in memory to stop automatic sign-ups).</li><li>In a friends room, phones exchange this random leaderboard number so friends appear on the \"Friends\" board. That list stays on your phone; its numbers are sent to show the board and are not stored.</li><li>Times are erased after two weeks at most, and the whole record after 90 days without playing. To erase it at once: Leaderboard → My profile → \"Delete my leaderboard data\". Do this before uninstalling, or let it expire after 90 days.</li></ul><h2>Performance report</h2><p>The \"Send performance report\" button in the settings writes your phone model and the game's speed into a message that <b>you</b> choose to send. The game never sends it by itself.</p><h2>Ads</h2><ul><li>Ads are <b>optional</b>: an ad is shown only when you press a \"watch an ad\" button to get a reward.</li><li>They are served by Google AdMob. Every ad request from the game is tagged as child-directed and limited to content rated G (general audiences), so no personalised ads are shown. The game does not request the Android advertising ID permission.</li><li>To deliver an ad and prevent fraud, Google may process technical data such as the IP address (and the approximate location derived from it), technical device identifiers, performance diagnostics, and interactions with the ad. Details: <a href=\"https://policies.google.com/technologies/partner-sites\">https://policies.google.com/technologies/partner-sites</a></li></ul><h2>Children</h2><p>The game is suitable for all ages. We do not ask children, or anyone else, for personal information. We advise children not to use their full real name as a player name.</p><h2>Permissions</h2><p>Internet, network and Wi-Fi state (for ads, the friends room, the leaderboard and saved progress), vibration, Google Play purchases, and notifications (if you allow them). No camera, microphone, location, contacts or files.</p><h2>Contact</h2><p>Any question: derbalali.bjtr@gmail.com</p><p>If this policy changes, the new version will be published on this page with its date.</p></article></html>";      // filled by build.py
