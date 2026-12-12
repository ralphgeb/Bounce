// Kibi's usage stats: a Cloudflare Worker with a D1 database (binding DB).
//
//   POST /tama/ping     the app reports in (anonymous install number, time played, a snapshot of its stats)
//   POST /tama/forget   the app's "Delete all my data": every row for that install number goes
//   GET  /tama/admin    the owner's page (halopro.xyz/tama): every phone, and usage per day
//   POST /tama/ping also takes "events" (taps per day) and "session" (the visit's taps in order)
//   GET  /tama/health   {"ok":true} when the worker and its database answer
//   POST /tama/playdate        a play date: the phone that scanned a friend's code leaves a card
//                              (its pet's name, animal, stage, hat) in that friend's mailbox
//   POST /tama/playdate/inbox  a phone picks up the cards left in its mailbox (they're deleted)
//
// Secrets (worker > Settings > Variables and Secrets):
//   ADMIN_KEY  password for /tama/admin (header x-tama-admin)
//   APP_KEY    optional: when set, the app must send it in x-tama-app (it ships inside the app, so it
//              only keeps casual noise out)
//
// Nothing here identifies a person: no names, emails or Apple IDs. The install number is a random
// number made by the app, and it changes when someone deletes their data.

const CORS = {
  "access-control-allow-origin": "*",
  "access-control-allow-methods": "GET, POST, OPTIONS",
  "access-control-allow-headers": "content-type, x-tama-admin, x-tama-app",
  "access-control-max-age": "86400",
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", ...CORS } });
}

let ready = false;
async function setup(db) {
  if (ready) return;
  await db.batch([
    db.prepare(`CREATE TABLE IF NOT EXISTS devices (
      device TEXT PRIMARY KEY, first_seen INTEGER, last_seen INTEGER,
      version TEXT, build TEXT, model TEXT, os TEXT, lang TEXT, region TEXT, channel TEXT,
      seconds INTEGER DEFAULT 0, sessions INTEGER DEFAULT 0, stats TEXT)`),
    db.prepare(`CREATE TABLE IF NOT EXISTS usage (
      day TEXT, device TEXT, seconds INTEGER DEFAULT 0, sessions INTEGER DEFAULT 0,
      PRIMARY KEY (day, device))`),
    db.prepare(`CREATE INDEX IF NOT EXISTS usage_day ON usage (day)`),
    db.prepare(`CREATE TABLE IF NOT EXISTS events (
      day TEXT, device TEXT, name TEXT, n INTEGER DEFAULT 0,
      PRIMARY KEY (day, device, name))`),
    db.prepare(`CREATE INDEX IF NOT EXISTS events_day ON events (day)`),
    db.prepare(`CREATE TABLE IF NOT EXISTS playdates (
      id INTEGER PRIMARY KEY AUTOINCREMENT, box TEXT, card TEXT, at INTEGER)`),
    db.prepare(`CREATE INDEX IF NOT EXISTS playdates_box ON playdates (box)`),
  ]);
  // The last visit's taps, in order (added later: the column may not be there yet).
  try { await db.prepare(`ALTER TABLE devices ADD COLUMN last_taps TEXT`).run(); } catch (e) { /* already there */ }
  ready = true;
}

const clip = (v, n = 80) => (v == null ? null : String(v).slice(0, n));
const int = (v, max) => Math.max(0, Math.min(max, Math.round(Number(v) || 0)));
const validDevice = (d) => typeof d === "string" && /^[A-Za-z0-9-]{8,64}$/.test(d);

async function ping(req, env) {
  if (env.APP_KEY && req.headers.get("x-tama-app") !== env.APP_KEY) return json({ error: "no" }, 403);
  let b;
  try { b = await req.json(); } catch { return json({ error: "bad json" }, 400); }
  if (!validDevice(b.device)) return json({ error: "bad device" }, 400);
  const now = Math.floor(Date.now() / 1000);
  const stats = JSON.stringify(b.stats || {}).slice(0, 20000);
  // Time played since the last report, per day (the app keeps it until a report goes through).
  const days = Array.isArray(b.days) ? b.days.slice(0, 60) : [];
  let addSec = 0, addSes = 0;
  const writes = [];
  for (const d of days) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(d.day || "")) continue;
    const s = int(d.seconds, 86400), n = int(d.sessions, 500);
    if (!s && !n) continue;
    addSec += s; addSes += n;
    writes.push(env.DB.prepare(
      `INSERT INTO usage (day, device, seconds, sessions) VALUES (?1, ?2, ?3, ?4)
       ON CONFLICT (day, device) DO UPDATE SET seconds = seconds + ?3, sessions = sessions + ?4`
    ).bind(d.day, b.device, s, n));
  }
  writes.push(env.DB.prepare(
    `INSERT INTO devices (device, first_seen, last_seen, version, build, model, os, lang, region, channel, seconds, sessions, stats)
     VALUES (?1, ?2, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)
     ON CONFLICT (device) DO UPDATE SET last_seen = ?2, version = ?3, build = ?4, model = ?5, os = ?6, lang = ?7,
       region = ?8, channel = ?9, seconds = seconds + ?10, sessions = sessions + ?11, stats = ?12`
  ).bind(b.device, now, clip(b.version, 20), clip(b.build, 20), clip(b.model, 40), clip(b.os, 20), clip(b.lang, 10),
         clip(b.region, 10), clip(b.channel, 20), addSec, addSes, stats));
  // Taps per day: { "2026-12-10": { "meal": 3, "game:hop": 1 } }
  const events = b.events && typeof b.events === "object" ? b.events : {};
  let rows = 0;
  for (const [day, names] of Object.entries(events)) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !names || typeof names !== "object") continue;
    for (const [name, v] of Object.entries(names)) {
      const n = int(v, 10000);
      if (!n || !/^[a-z0-9_:.-]{1,40}$/i.test(name) || rows++ > 600) continue;
      writes.push(env.DB.prepare(
        `INSERT INTO events (day, device, name, n) VALUES (?1, ?2, ?3, ?4)
         ON CONFLICT (day, device, name) DO UPDATE SET n = n + ?4`
      ).bind(day, b.device, name, n));
    }
  }
  // This visit's taps in order: { start: 1765400000, taps: ["3|meal", "40|game:hop"] }
  if (b.session && Array.isArray(b.session.taps) && b.session.taps.length) {
    const taps = b.session.taps.slice(0, 400).map((t) => String(t).slice(0, 50));
    writes.push(env.DB.prepare(`UPDATE devices SET last_taps = ?2 WHERE device = ?1`)
      .bind(b.device, JSON.stringify({ start: int(b.session.start, 4e9), taps })));
  }
  await env.DB.batch(writes);
  return json({ ok: true });
}

// A mailbox is a random code the app makes (in its play-date QR code); it says nothing about anyone.
const validBox = (b) => typeof b === "string" && /^[a-z0-9]{8,16}$/.test(b);
const SPECIES = /^[a-z]{2,12}$/;

async function playdate(req, env) {
  if (env.APP_KEY && req.headers.get("x-tama-app") !== env.APP_KEY) return json({ error: "no" }, 403);
  let b;
  try { b = await req.json(); } catch { return json({ error: "bad json" }, 400); }
  const c = b.card || {};
  if (!validBox(b.to) || typeof c.name !== "string" || !c.name.trim() || !SPECIES.test(c.species || "")) {
    return json({ error: "bad card" }, 400);
  }
  if (b.to === c.box) return json({ error: "own code" }, 400);
  const card = {
    name: clip(c.name.trim(), 24), species: c.species, stage: SPECIES.test(c.stage || "") ? c.stage : null,
    hat: typeof c.hat === "string" && /^[a-z0-9_]{1,24}$/.test(c.hat) ? c.hat : null,
    box: validBox(c.box) ? c.box : null,
  };
  const now = Math.floor(Date.now() / 1000);
  const waiting = await env.DB.prepare(`SELECT COUNT(*) AS n FROM playdates WHERE box = ?1`).bind(b.to).first();
  if ((waiting && waiting.n) >= 30) return json({ ok: true, full: true });
  await env.DB.batch([
    env.DB.prepare(`INSERT INTO playdates (box, card, at) VALUES (?1, ?2, ?3)`).bind(b.to, JSON.stringify(card), now),
    // Cards nobody picked up in two weeks are thrown away.
    env.DB.prepare(`DELETE FROM playdates WHERE at < ?1`).bind(now - 14 * 86400),
  ]);
  return json({ ok: true });
}

async function inbox(req, env) {
  if (env.APP_KEY && req.headers.get("x-tama-app") !== env.APP_KEY) return json({ error: "no" }, 403);
  let b;
  try { b = await req.json(); } catch { return json({ error: "bad json" }, 400); }
  if (!validBox(b.box)) return json({ error: "bad box" }, 400);
  const rows = (await env.DB.prepare(`SELECT id, card, at FROM playdates WHERE box = ?1 ORDER BY id LIMIT 30`)
    .bind(b.box).all()).results;
  if (rows.length) {
    await env.DB.prepare(`DELETE FROM playdates WHERE box = ?1 AND id <= ?2`).bind(b.box, rows[rows.length - 1].id).run();
  }
  const cards = rows.map((r) => { try { return { ...JSON.parse(r.card), at: r.at }; } catch { return null; } }).filter(Boolean);
  return json({ ok: true, cards });
}

async function forget(req, env) {
  let b;
  try { b = await req.json(); } catch { return json({ error: "bad json" }, 400); }
  if (!validDevice(b.device)) return json({ error: "bad device" }, 400);
  const wipes = [];
  if (validBox(b.box)) wipes.push(env.DB.prepare(`DELETE FROM playdates WHERE box = ?1`).bind(b.box));
  await env.DB.batch([
    ...wipes,
    env.DB.prepare(`DELETE FROM usage WHERE device = ?1`).bind(b.device),
    env.DB.prepare(`DELETE FROM events WHERE device = ?1`).bind(b.device),
    env.DB.prepare(`DELETE FROM devices WHERE device = ?1`).bind(b.device),
  ]);
  return json({ ok: true, deleted: true });
}

async function admin(req, env) {
  if (!env.ADMIN_KEY || req.headers.get("x-tama-admin") !== env.ADMIN_KEY) return json({ error: "Wrong password" }, 401);
  const url = new URL(req.url);
  const since = url.searchParams.get("since") || new Date(Date.now() - 120 * 86400000).toISOString().slice(0, 10);
  const devices = (await env.DB.prepare(`SELECT * FROM devices ORDER BY last_seen DESC LIMIT 20000`).all()).results
    .map((d) => ({ ...d,
      stats: (() => { try { return JSON.parse(d.stats || "{}"); } catch { return {}; } })(),
      last_taps: (() => { try { return d.last_taps ? JSON.parse(d.last_taps) : null; } catch { return null; } })() }));
  const usage = (await env.DB.prepare(`SELECT day, device, seconds, sessions FROM usage WHERE day >= ?1 ORDER BY day`)
    .bind(since).all()).results;
  // Taps: per day for everyone, and all-time per phone.
  const eventsByDay = (await env.DB.prepare(
    `SELECT day, name, SUM(n) AS n, COUNT(DISTINCT device) AS phones FROM events WHERE day >= ?1 GROUP BY day, name ORDER BY day`)
    .bind(since).all()).results;
  const eventsByDevice = (await env.DB.prepare(
    `SELECT device, name, SUM(n) AS n FROM events GROUP BY device, name`).all()).results;
  return json({ now: Math.floor(Date.now() / 1000), devices, usage, eventsByDay, eventsByDevice });
}

export default {
  async fetch(req, env) {
    if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
    const { pathname } = new URL(req.url);
    try {
      if (!env.DB) return json({ error: "The worker has no D1 database bound as DB" }, 500);
      await setup(env.DB);
      if (pathname === "/tama/health") return json({ ok: true });
      if (pathname === "/tama/ping" && req.method === "POST") return await ping(req, env);
      if (pathname === "/tama/playdate" && req.method === "POST") return await playdate(req, env);
      if (pathname === "/tama/playdate/inbox" && req.method === "POST") return await inbox(req, env);
      if (pathname === "/tama/forget" && req.method === "POST") return await forget(req, env);
      if (pathname === "/tama/admin" && req.method === "GET") return await admin(req, env);
      return json({ error: "not found" }, 404);
    } catch (e) {
      return json({ error: String(e && e.message || e) }, 500);
    }
  },
};
