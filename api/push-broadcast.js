// Admin-only broadcast: send a real FCM notification to every registered device
// (Firestore user_device_tokens), respecting per-user category/promo prefs and
// quiet hours, cleaning up invalid tokens, and writing a delivery log.
//
// POST /api/push-broadcast
//   headers: Authorization: Bearer <supabase access token of an admin>
//   body: { title, body, link?, image?, category? }   category: announcement|maintenance|promo|movies|anime|...
const fb = require('./_fb');

const SUPA = 'https://hwspyvydtcwxuxebfxpk.supabase.co';
const SUPA_ANON =
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh3c3B5dnlkdGN3eHV4ZWJmeHBrIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTU5MTIxMDUsImV4cCI6MjExMTQ4ODEwNX0.E0S5goJdniSlaaVUhpF0LolDBGJ7jmnzjxYRCrRS_pg';

async function verifyAdmin(jwt) {
  if (!jwt) return null;
  const ures = await fetch(`${SUPA}/auth/v1/user`, { headers: { apikey: SUPA_ANON, Authorization: `Bearer ${jwt}` } });
  if (!ures.ok) return null;
  const user = await ures.json();
  const uid = user && user.id;
  if (!uid) return null;
  const ares = await fetch(`${SUPA}/rest/v1/admins?user_id=eq.${uid}&select=user_id`, {
    headers: { apikey: SUPA_ANON, Authorization: `Bearer ${jwt}` },
  });
  if (!ares.ok) return null;
  const rows = await ares.json();
  return Array.isArray(rows) && rows.length ? uid : null;
}

function inQuietHours(quiet) {
  if (!quiet || quiet.start == null || quiet.end == null) return false;
  const tzOff = Number(quiet.tzOffsetMinutes || 0); // minutes to add to UTC
  const now = new Date(Date.now() + tzOff * 60000);
  const h = now.getUTCHours();
  const s = Number(quiet.start), e = Number(quiet.end);
  return s <= e ? (h >= s && h < e) : (h >= s || h < e); // handles overnight windows
}

function allowed(pref, category) {
  if (!pref) return true; // default: opted in
  if (category === 'promo' && pref.promotions === false) return false;
  if (pref.categories && pref.categories[category] === false) return false;
  if (inQuietHours(pref.quiet)) return false;
  return true;
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }
  if (req.method !== 'POST') { res.status(405).json({ error: 'POST only' }); return; }
  if (!fb.serviceAccount()) { res.status(503).json({ configured: false }); return; }

  const jwt = (req.headers.authorization || '').replace(/^Bearer\s+/i, '');
  const adminUid = await verifyAdmin(jwt);
  if (!adminUid) { res.status(403).json({ error: 'admin only' }); return; }

  let p = req.body;
  if (typeof p === 'string') { try { p = JSON.parse(p); } catch (_) { p = {}; } }
  p = p || {};
  const data = {
    title: String(p.title || 'StreamVerse'),
    body: String(p.body || ''),
    link: String(p.link || '/'),
    category: String(p.category || 'announcement'),
  };
  if (p.image) data.image = String(p.image);

  try {
    const at = await fb.accessToken();
    const [tokens, prefList] = await Promise.all([
      fb.fsList(at, 'user_device_tokens'),
      fb.fsList(at, 'user_notification_preferences'),
    ]);
    const prefByUid = {};
    for (const pr of prefList) prefByUid[pr.id] = pr;

    const targets = tokens.filter((t) => t.token && allowed(prefByUid[t.uid], data.category));
    const skipped = tokens.length - targets.length;

    let sent = 0;
    const failed = [];
    const cleaned = [];
    const CHUNK = 50;
    for (let i = 0; i < targets.length; i += CHUNK) {
      const slice = targets.slice(i, i + CHUNK);
      await Promise.all(slice.map(async (t) => {
        const r = await fb.fcmSendData(at, t.token, data);
        if (r.ok) { sent += 1; return; }
        const code = (r.body && r.body.error && r.body.error.status) || '';
        failed.push({ status: r.status, code });
        if (r.status === 404 || code === 'NOT_FOUND' || code === 'UNREGISTERED' || code === 'INVALID_ARGUMENT') {
          const ok = await fb.fsDelete(at, `user_device_tokens/${encodeURIComponent(t.token)}`);
          if (ok) cleaned.push(t.token.slice(0, 10) + '…');
        }
      }));
    }

    const log = {
      title: data.title, category: data.category, by: adminUid,
      accepted: tokens.length, targeted: targets.length, sent,
      failed: failed.length, skipped, cleaned: cleaned.length,
      at: new Date(),
    };
    await fb.fsCreate(at, 'notification_delivery_logs', log);

    res.status(200).json({ ok: true, ...log });
  } catch (e) {
    res.status(502).json({ error: String((e && e.message) || e) });
  }
};
