// Node serverless sender for Firebase Cloud Messaging (HTTP v1).
//
// Holds the Firebase service account server-side (env FIREBASE_SERVICE_ACCOUNT =
// the full service-account JSON) and sends data-only messages to one or more
// device tokens. The service worker / foreground shim render them.
//
// POST /api/push-send  { tokens: string[] | token: string, title, body, link }
// -> { ok, sent, failed } (200), or { configured:false } (503) when no key yet.

const { createSign } = require('node:crypto');

const PROJECT_ID = 'streamverse-dccdb';
let _sa = null; // parsed service account
let _tok = null; // { access_token, exp }

function serviceAccount() {
  if (_sa) return _sa;
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!raw) return null;
  try {
    _sa = JSON.parse(raw);
  } catch (_) {
    // Allow base64-encoded JSON too.
    try { _sa = JSON.parse(Buffer.from(raw, 'base64').toString('utf8')); } catch (_) { return null; }
  }
  return _sa;
}

function b64url(input) {
  return Buffer.from(input).toString('base64').replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

async function accessToken(sa) {
  const now = Math.floor(Date.now() / 1000);
  if (_tok && _tok.exp - 60 > now) return _tok.access_token;
  const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }));
  const signer = createSign('RSA-SHA256');
  signer.update(`${header}.${claim}`);
  signer.end();
  const signature = b64url(signer.sign(sa.private_key));
  const jwt = `${header}.${claim}.${signature}`;

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `grant_type=${encodeURIComponent('urn:ietf:params:oauth:grant-type:jwt-bearer')}&assertion=${jwt}`,
  });
  const j = await res.json();
  if (!j.access_token) throw new Error('token exchange failed: ' + JSON.stringify(j));
  _tok = { access_token: j.access_token, exp: now + (j.expires_in || 3600) };
  return _tok.access_token;
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }
  if (req.method !== 'POST') { res.status(405).json({ error: 'POST only' }); return; }

  const sa = serviceAccount();
  if (!sa) { res.status(503).json({ configured: false }); return; }

  let payload = req.body;
  if (typeof payload === 'string') { try { payload = JSON.parse(payload); } catch (_) { payload = {}; } }
  payload = payload || {};

  const tokens = Array.isArray(payload.tokens)
    ? payload.tokens
    : (payload.token ? [payload.token] : []);
  if (!tokens.length) { res.status(400).json({ error: 'no tokens' }); return; }

  const data = {
    title: String(payload.title || 'StreamVerse'),
    body: String(payload.body || ''),
    link: String(payload.link || '/'),
  };

  try {
    const token = await accessToken(sa);
    const endpoint = `https://fcm.googleapis.com/v1/projects/${PROJECT_ID}/messages:send`;
    let sent = 0;
    const failed = [];
    await Promise.all(tokens.slice(0, 500).map(async (t) => {
      try {
        const r = await fetch(endpoint, {
          method: 'POST',
          headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            message: {
              token: t,
              data,
              notification: { title: data.title, body: data.body },
              android: { priority: 'high', notification: { sound: 'default' } },
              webpush: {
                notification: { title: data.title, body: data.body, icon: '/icons/Icon-192.png' },
                fcmOptions: { link: data.link },
              },
            },
          }),
        });
        if (r.ok) sent += 1; else failed.push({ token: t.slice(0, 12) + '…', status: r.status });
      } catch (e) {
        failed.push({ token: t.slice(0, 12) + '…', error: String(e && e.message || e) });
      }
    }));
    res.status(200).json({ ok: true, sent, failed });
  } catch (e) {
    res.status(502).json({ error: String((e && e.message) || e) });
  }
};
