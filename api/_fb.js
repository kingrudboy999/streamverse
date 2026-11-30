// Shared Firebase Admin helpers (server-side only; underscore-prefixed so Vercel
// does not treat it as a route). Uses the service account in FIREBASE_SERVICE_ACCOUNT
// (raw JSON or base64) to mint Google OAuth tokens and call Firestore + FCM HTTP v1.
const { createSign, createVerify } = require('node:crypto');

const PROJECT = 'streamverse-dccdb';
const FS = `https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents`;
const SCOPES = 'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging';

let _sa = null;
let _tok = null; // { access_token, exp }

function serviceAccount() {
  if (_sa) return _sa;
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!raw) return null;
  try { _sa = JSON.parse(raw); }
  catch (_) { try { _sa = JSON.parse(Buffer.from(raw, 'base64').toString('utf8')); } catch (_) { return null; } }
  return _sa;
}

function b64url(input) {
  return Buffer.from(input).toString('base64').replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

async function accessToken() {
  const sa = serviceAccount();
  if (!sa) throw new Error('no-service-account');
  const now = Math.floor(Date.now() / 1000);
  if (_tok && _tok.exp - 60 > now) return _tok.access_token;
  const header = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = b64url(JSON.stringify({
    iss: sa.client_email, scope: SCOPES,
    aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600,
  }));
  const signer = createSign('RSA-SHA256');
  signer.update(`${header}.${claim}`); signer.end();
  const jwt = `${header}.${claim}.${b64url(signer.sign(sa.private_key))}`;
  const r = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `grant_type=${encodeURIComponent('urn:ietf:params:oauth:grant-type:jwt-bearer')}&assertion=${jwt}`,
  });
  const j = await r.json();
  if (!j.access_token) throw new Error('token-exchange-failed');
  _tok = { access_token: j.access_token, exp: now + (j.expires_in || 3600) };
  return _tok.access_token;
}

// ---- Firestore value helpers (REST typed values) ----
function toValue(v) {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(toValue) } };
  if (typeof v === 'object') return { mapValue: { fields: toFields(v) } };
  return { stringValue: String(v) };
}
function toFields(obj) {
  const f = {}; for (const k of Object.keys(obj)) f[k] = toValue(obj[k]); return f;
}
function fromValue(v) {
  if (!v) return null;
  if ('stringValue' in v) return v.stringValue;
  if ('booleanValue' in v) return v.booleanValue;
  if ('integerValue' in v) return Number(v.integerValue);
  if ('doubleValue' in v) return v.doubleValue;
  if ('timestampValue' in v) return v.timestampValue;
  if ('mapValue' in v) return fromFields((v.mapValue && v.mapValue.fields) || {});
  if ('arrayValue' in v) return ((v.arrayValue && v.arrayValue.values) || []).map(fromValue);
  if ('nullValue' in v) return null;
  return null;
}
function fromFields(fields) {
  const o = {}; for (const k of Object.keys(fields || {})) o[k] = fromValue(fields[k]); return o;
}

async function fsSet(at, docPath, obj) {
  const mask = Object.keys(obj).map((k) => `updateMask.fieldPaths=${encodeURIComponent(k)}`).join('&');
  const r = await fetch(`${FS}/${docPath}?${mask}`, {
    method: 'PATCH',
    headers: { Authorization: `Bearer ${at}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields: toFields(obj) }),
  });
  return r.ok;
}
async function fsCreate(at, collection, obj) {
  const r = await fetch(`${FS}/${collection}`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${at}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields: toFields(obj) }),
  });
  return r.ok;
}
async function fsDelete(at, docPath) {
  const r = await fetch(`${FS}/${docPath}`, { method: 'DELETE', headers: { Authorization: `Bearer ${at}` } });
  return r.ok;
}
async function fsGet(at, docPath) {
  const r = await fetch(`${FS}/${docPath}`, { headers: { Authorization: `Bearer ${at}` } });
  if (!r.ok) return null;
  const j = await r.json();
  return j.fields ? fromFields(j.fields) : {};
}
async function fsList(at, collection) {
  const out = [];
  let pageToken = '';
  do {
    const url = `${FS}/${collection}?pageSize=300${pageToken ? `&pageToken=${pageToken}` : ''}`;
    const r = await fetch(url, { headers: { Authorization: `Bearer ${at}` } });
    if (!r.ok) break;
    const j = await r.json();
    for (const d of j.documents || []) {
      out.push({ _name: d.name, id: d.name.split('/').pop(), ...fromFields(d.fields || {}) });
    }
    pageToken = j.nextPageToken || '';
  } while (pageToken && out.length < 5000);
  return out;
}

// ---- FCM HTTP v1 ----
async function fcmSendData(at, token, data) {
  const r = await fetch(`https://fcm.googleapis.com/v1/projects/${PROJECT}/messages:send`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${at}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      message: {
        token,
        data,
        notification: { title: data.title, body: data.body },
        android: { priority: 'high', notification: { sound: 'default' } },
        webpush: {
          notification: { title: data.title, body: data.body, icon: '/icons/Icon-192.png' },
          fcmOptions: { link: data.link || '/' },
        },
      },
    }),
  });
  let body = null; try { body = await r.json(); } catch (_) {}
  return { ok: r.ok, status: r.status, body };
}

// ---- Firebase ID-token verification (RS256 against Google's public certs) ----
let _certs = null; // { map, at }

async function googleSecureTokenCerts() {
  const now = Date.now();
  if (_certs && now - _certs.at < 3600 * 1000) return _certs.map;
  const r = await fetch(
    'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com',
  );
  if (!r.ok) throw new Error('certs-fetch-failed');
  const map = await r.json();
  _certs = { map, at: now };
  return map;
}

function _b64urlToBuf(s) {
  s = String(s).replace(/-/g, '+').replace(/_/g, '/');
  while (s.length % 4) s += '=';
  return Buffer.from(s, 'base64');
}

/// Verify a Firebase ID token and return its decoded claims, or throw.
/// Checks the RS256 signature, kid, aud (== PROJECT), iss, and expiry.
async function verifyIdToken(idToken) {
  if (!idToken || typeof idToken !== 'string' || idToken.split('.').length !== 3) {
    throw new Error('malformed-token');
  }
  const [h, p, sig] = idToken.split('.');
  const header = JSON.parse(_b64urlToBuf(h).toString('utf8'));
  const payload = JSON.parse(_b64urlToBuf(p).toString('utf8'));
  if (header.alg !== 'RS256' || !header.kid) throw new Error('bad-header');
  const certs = await googleSecureTokenCerts();
  const pem = certs[header.kid];
  if (!pem) throw new Error('unknown-kid');
  const v = createVerify('RSA-SHA256');
  v.update(`${h}.${p}`);
  v.end();
  if (!v.verify(pem, _b64urlToBuf(sig))) throw new Error('bad-signature');
  const now = Math.floor(Date.now() / 1000);
  if (!payload.exp || payload.exp <= now) throw new Error('expired');
  if (payload.iat && payload.iat > now + 300) throw new Error('future-iat');
  if (payload.aud !== PROJECT) throw new Error('bad-audience');
  if (payload.iss !== `https://securetoken.google.com/${PROJECT}`) throw new Error('bad-issuer');
  if (!payload.sub) throw new Error('no-subject');
  return payload; // { sub, email, email_verified, name, picture, ... }
}

module.exports = {
  PROJECT, serviceAccount, accessToken,
  fsSet, fsCreate, fsDelete, fsGet, fsList, fcmSendData,
  verifyIdToken,
};
