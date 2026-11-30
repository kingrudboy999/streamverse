// CORS + byte-range video/subtitle proxy for the AnimeDoc CDN, so signed media
// URLs (handed to us by the media-sources endpoint) play inside the browser,
// which otherwise blocks them on CORS. Host-allowlisted to avoid an open proxy.
//
//   /api/vid?u=<url-encoded media url>
const { Readable } = require('node:stream');

const ALLOW = [/(^|\.)hakunaymatata\.com$/i, /(^|\.)aoneroom\.com$/i];

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Range');
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }

  const u = req.query && req.query.u;
  if (!u) { res.status(400).send('missing u'); return; }
  let target;
  try { target = Array.isArray(u) ? u[0] : u; new URL(target); } catch (_) { res.status(400).send('bad url'); return; }
  let host;
  try { host = new URL(target).hostname; } catch (_) { res.status(400).send('bad url'); return; }
  if (!ALLOW.some((re) => re.test(host))) { res.status(403).send('host not allowed'); return; }

  try {
    const headers = { 'User-Agent': 'Mozilla/5.0 (StreamVerse)' };
    if (req.headers.range) headers.Range = req.headers.range;
    const upstream = await fetch(target, { headers });
    if (upstream.status >= 400 || !upstream.body) {
      res.status(502).send('upstream ' + upstream.status);
      return;
    }
    res.statusCode = upstream.status; // 200 or 206
    for (const h of ['content-type', 'content-length', 'content-range', 'accept-ranges', 'last-modified', 'etag']) {
      const v = upstream.headers.get(h);
      if (v) res.setHeader(h, v);
    }
    if (!upstream.headers.get('accept-ranges')) res.setHeader('Accept-Ranges', 'bytes');
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Cache-Control', 'public, max-age=600');
    Readable.fromWeb(upstream.body).pipe(res);
  } catch (e) {
    res.status(502).send('fetch error: ' + (e && e.message ? e.message : e));
  }
};
