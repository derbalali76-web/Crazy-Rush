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
