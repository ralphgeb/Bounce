// Tama's usage stats: a Cloudflare Worker with a D1 database (binding DB).
//
//   POST /tama/ping     the app reports in (anonymous install number, time played, a snapshot of its stats)
//   POST /tama/forget   the app's "Delete all my data": every row for that install number goes
//   GET  /tama/admin    the owner's page (halopro.xyz/tama): every phone, and usage per day
//   GET  /tama/health   {"ok":true} when the worker and its database answer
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
  ]);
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
  await env.DB.batch(writes);
  return json({ ok: true });
}

async function forget(req, env) {
  let b;
  try { b = await req.json(); } catch { return json({ error: "bad json" }, 400); }
  if (!validDevice(b.device)) return json({ error: "bad device" }, 400);
  await env.DB.batch([
    env.DB.prepare(`DELETE FROM usage WHERE device = ?1`).bind(b.device),
    env.DB.prepare(`DELETE FROM devices WHERE device = ?1`).bind(b.device),
  ]);
  return json({ ok: true, deleted: true });
}

async function admin(req, env) {
  if (!env.ADMIN_KEY || req.headers.get("x-tama-admin") !== env.ADMIN_KEY) return json({ error: "Wrong password" }, 401);
  const url = new URL(req.url);
  const since = url.searchParams.get("since") || new Date(Date.now() - 120 * 86400000).toISOString().slice(0, 10);
  const devices = (await env.DB.prepare(`SELECT * FROM devices ORDER BY last_seen DESC LIMIT 20000`).all()).results
    .map((d) => ({ ...d, stats: (() => { try { return JSON.parse(d.stats || "{}"); } catch { return {}; } })() }));
  const usage = (await env.DB.prepare(`SELECT day, device, seconds, sessions FROM usage WHERE day >= ?1 ORDER BY day`)
    .bind(since).all()).results;
  return json({ now: Math.floor(Date.now() / 1000), devices, usage });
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
      if (pathname === "/tama/forget" && req.method === "POST") return await forget(req, env);
      if (pathname === "/tama/admin" && req.method === "GET") return await admin(req, env);
      return json({ error: "not found" }, 404);
    } catch (e) {
      return json({ error: String(e && e.message || e) }, 500);
    }
  },
};
