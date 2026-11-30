// Node serverless proxy for the AnimeDoc API (https://api.animedoc.cloud).
//
// Keeps ANIMEDOC_API_KEY server-side (never shipped to the browser / APK) and
// adds CORS. The Flutter app calls /api/animedoc?op=<operation>&... — it never
// sees the key. We also keep a tiny in-memory cache for catalog operations to
// stretch the (very small) free-plan daily quota, and we pass upstream
// rate-limit headers + status straight through so the client can fall back to
// AniList / Jikan / the Internet Archive when the quota is exhausted.
//
// Docs: https://api.animedoc.cloud/openapi.json

const UPSTREAM = 'https://api.animedoc.cloud';

// op -> { method, path, pick:[allowed query params], body:[params->JSON body] }
const OPS = {
  account:         { method: 'GET',  path: '/api/v2/account/' },
  home:            { method: 'GET',  path: '/api/v2/anime/home/' },
  trending:        { method: 'GET',  path: '/api/v2/anime/trending/' },
  sample:          { method: 'GET',  path: '/api/v2/anime/sample/' },
  section:         { method: 'GET',  path: '/api/v2/anime/section/',
                     pick: ['id', 'sort', 'kind', 'genre', 'year', 'country', 'page', 'playable'] },
  browse:          { method: 'GET',  path: '/api/v2/anime/browse/',
                     pick: ['channelId', 'sort', 'genre', 'country', 'page', 'perPage', 'playable'] },
  detail:          { method: 'GET',  path: '/api/v2/anime/detail/',
                     pick: ['detailPath'] },
  'media-sources': { method: 'GET',  path: '/api/v2/anime/media-sources/',
                     pick: ['subjectId', 'detailPath', 'se', 'ep'] },
  search:          { method: 'POST', path: '/api/v2/anime/search/',
                     body: ['keyword', 'page'] },
  suggest:         { method: 'POST', path: '/api/v2/anime/suggest/',
                     body: ['keyword'] },
};

// Tiny per-lambda cache. TTL is short for media-sources (signed URLs expire)
// and longer for catalog pages.
const CACHE = new Map(); // key -> { at, ttl, status, body, type }
function cacheGet(key) {
  const e = CACHE.get(key);
  if (!e) return null;
  if (Date.now() - e.at > e.ttl) { CACHE.delete(key); return null; }
  return e;
}
function cacheSet(key, ttl, status, body, type) {
  CACHE.set(key, { at: Date.now(), ttl, status, body, type });
  if (CACHE.size > 200) CACHE.delete(CACHE.keys().next().value);
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }

  const key = process.env.ANIMEDOC_API_KEY;
  if (!key) { res.status(503).json({ configured: false }); return; }

  const q = req.query || {};
  const op = Array.isArray(q.op) ? q.op[0] : q.op;
  const spec = op && OPS[op];
  if (!spec) { res.status(400).json({ error: 'unknown op' }); return; }

  const val = (k) => (Array.isArray(q[k]) ? q[k][0] : q[k]);

  let url = UPSTREAM + spec.path;
  let fetchOpts = { method: spec.method, headers: { 'X-API-Key': key, Accept: 'application/json' } };

  if (spec.method === 'GET') {
    const params = new URLSearchParams();
    for (const k of spec.pick || []) {
      const v = val(k);
      if (v != null && v !== '') params.set(k, v);
    }
    const qs = params.toString();
    if (qs) url += '?' + qs;
  } else {
    const bodyObj = {};
    for (const k of spec.body || []) {
      const v = val(k);
      if (v != null && v !== '') bodyObj[k] = k === 'page' ? Number(v) : v;
    }
    fetchOpts.headers['Content-Type'] = 'application/json';
    fetchOpts.body = JSON.stringify(bodyObj);
  }

  // Cache lookup (GET only). Signed media URLs expire, so a short TTL there.
  const cacheKey = url + '|' + (fetchOpts.body || '');
  const ttl = op === 'media-sources' ? 45 * 1000
            : op === 'account' || op === 'sample' ? 30 * 1000
            : 10 * 60 * 1000;
  if (spec.method === 'GET') {
    const hit = cacheGet(cacheKey);
    if (hit) {
      res.setHeader('X-Proxy-Cache', 'HIT');
      res.setHeader('Content-Type', hit.type || 'application/json');
      res.status(hit.status).send(hit.body);
      return;
    }
  }

  try {
    const upstream = await fetch(url, fetchOpts);
    const body = await upstream.text();
    const type = upstream.headers.get('content-type') || 'application/json';

    // Surface quota / plan info so the client can degrade gracefully.
    for (const h of ['x-ratelimit-limit', 'x-ratelimit-remaining', 'x-ratelimit-reset', 'x-animedoc-plan', 'retry-after']) {
      const v = upstream.headers.get(h);
      if (v) res.setHeader(h, v);
    }

    if (upstream.ok && spec.method === 'GET') cacheSet(cacheKey, ttl, upstream.status, body, type);

    res.setHeader('Content-Type', type);
    res.setHeader('X-Proxy-Cache', 'MISS');
    res.status(upstream.status).send(body);
  } catch (e) {
    res.status(502).json({ error: String((e && e.message) || e) });
  }
};
