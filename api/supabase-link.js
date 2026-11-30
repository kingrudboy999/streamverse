// Firebase -> Supabase account bridge.
//
// A Google/Firebase-authenticated user has a Firebase identity but no Supabase
// session, so the Supabase-backed features (watchlist, ratings, reviews, push
// prefs) stay disabled for them. This endpoint verifies the caller's Firebase
// ID token server-side, then provisions a deterministic Supabase "shadow"
// account for that identity using the service_role key and returns the
// credentials so the client can establish a *real* Supabase session via
// signInWithPassword (which supabase_flutter fully supports, incl. refresh).
//
// Security:
//  - The Firebase ID token is cryptographically verified (RS256 + aud/iss/exp)
//    before anything happens, so a caller can only link the identity they own.
//  - The password is an HMAC of the Firebase uid with a server-only secret;
//    it never leaves this server except back to the verified owner over HTTPS.
//  - Existing accounts are never overwritten (create-if-absent only), so a real
//    email/password user is never clobbered.
//
// Required env (server-side only):
//   SUPABASE_URL           e.g. https://hwspyvydtcwxuxebfxpk.supabase.co
//   SUPABASE_SERVICE_ROLE  the project's service_role key
//   SUPABASE_LINK_SECRET   a random secret used to derive shadow passwords
//   FIREBASE_SERVICE_ACCOUNT (already set; used by _fb for the project id)

const crypto = require('node:crypto');
const { verifyIdToken } = require('./_fb');

const SUPABASE_URL = process.env.SUPABASE_URL;
const SERVICE_ROLE = process.env.SUPABASE_SERVICE_ROLE;
const LINK_SECRET = process.env.SUPABASE_LINK_SECRET;

function derivePassword(uid) {
  const mac = crypto.createHmac('sha256', LINK_SECRET).update(`sv:${uid}`).digest('base64');
  // Ensure it satisfies typical complexity rules (upper+lower+digit+symbol).
  return `Sv1!${mac.replace(/[^A-Za-z0-9]/g, '').slice(0, 32)}`;
}

function readJson(req) {
  return new Promise((resolve) => {
    let d = '';
    req.on('data', (c) => (d += c));
    req.on('end', () => {
      try { resolve(JSON.parse(d || '{}')); } catch (_) { resolve({}); }
    });
    req.on('error', () => resolve({}));
  });
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  if (req.method === 'OPTIONS') return res.status(204).end();
  if (req.method !== 'POST') return res.status(405).json({ error: 'method-not-allowed' });
  if (!SUPABASE_URL || !SERVICE_ROLE || !LINK_SECRET) {
    return res.status(500).json({ error: 'server-misconfigured' });
  }

  let body = req.body;
  if (typeof body === 'string') {
    try { body = JSON.parse(body); } catch (_) { body = null; }
  }
  if (!body || typeof body !== 'object') body = await readJson(req);
  const idToken = body && body.idToken;
  if (!idToken) return res.status(400).json({ error: 'missing-id-token' });

  let claims;
  try {
    claims = await verifyIdToken(idToken);
  } catch (e) {
    return res.status(401).json({ error: 'invalid-id-token', detail: String((e && e.message) || e) });
  }

  const uid = claims.sub;
  const email = String(claims.email || '').toLowerCase();
  if (!email) return res.status(200).json({ linked: false, reason: 'no-email' });

  const password = derivePassword(uid);

  // Create the shadow user if it doesn't exist yet (idempotent). Admin create
  // bypasses signup/confirmation settings. We never update an existing user, so
  // a real account with the same email is left untouched.
  let r;
  try {
    r = await fetch(`${SUPABASE_URL}/auth/v1/admin/users`, {
      method: 'POST',
      headers: {
        apikey: SERVICE_ROLE,
        Authorization: `Bearer ${SERVICE_ROLE}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        email,
        password,
        email_confirm: true,
        user_metadata: {
          firebase_uid: uid,
          firebase_linked: true,
          name: claims.name || '',
          avatar_url: claims.picture || '',
        },
        app_metadata: { provider: 'firebase', providers: ['firebase'] },
      }),
    });
  } catch (e) {
    return res.status(502).json({ error: 'provision-request-failed', detail: String((e && e.message) || e) });
  }

  if (r.ok) return res.status(200).json({ linked: true, email, password });
  // 422/409 => user already exists. Our deterministic password still matches the
  // one set when we first created it, so the client sign-in will succeed.
  if (r.status === 422 || r.status === 409) {
    return res.status(200).json({ linked: true, email, password });
  }
  let detail = null;
  try { detail = await r.json(); } catch (_) {}
  return res.status(502).json({ error: 'provision-failed', status: r.status, detail });
};
