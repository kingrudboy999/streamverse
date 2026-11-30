// Mirror a device's FCM token into Firestore (server-side, Firebase Admin), so
// the admin broadcaster can reach every device. Also stores the owner uid +
// platform. Client calls this on push-enable (in addition to Supabase).
//
// POST /api/register-token  { uid, token, platform }
const fb = require('./_fb');

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }
  if (req.method !== 'POST') { res.status(405).json({ error: 'POST only' }); return; }
  if (!fb.serviceAccount()) { res.status(503).json({ configured: false }); return; }

  let p = req.body;
  if (typeof p === 'string') { try { p = JSON.parse(p); } catch (_) { p = {}; } }
  p = p || {};
  const uid = String(p.uid || '').trim();
  const token = String(p.token || '').trim();
  if (!uid || !token) { res.status(400).json({ error: 'uid and token required' }); return; }

  try {
    const at = await fb.accessToken();
    // doc id = token (prevents duplicates; one doc per device)
    const existing = await fb.fsGet(at, `user_device_tokens/${encodeURIComponent(token)}`);
    const doc = {
      uid,
      token,
      platform: String(p.platform || 'web'),
      updatedAt: new Date(),
    };
    if (!existing || !existing.createdAt) doc.createdAt = new Date();
    await fb.fsSet(at, `user_device_tokens/${encodeURIComponent(token)}`, doc);
    res.status(200).json({ ok: true });
  } catch (e) {
    res.status(502).json({ error: String((e && e.message) || e) });
  }
};
