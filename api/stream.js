// Node serverless proxy for Internet Archive video files.
// Forwards Range requests so seeking/scrubbing works, and adds CORS.
const { Readable } = require('node:stream');

module.exports = async (req, res) => {
  const id = req.query && req.query.id;
  const file = req.query && req.query.file;
  if (!id || !file) return res.status(400).send('missing id/file');

  const target =
    `https://archive.org/download/${encodeURIComponent(id)}/${encodeURIComponent(file)}`;

  try {
    const headers = { 'User-Agent': 'Mozilla/5.0 (StreamVerse)' };
    if (req.headers.range) headers.Range = req.headers.range;

    const upstream = await fetch(target, { headers });
    if (upstream.status >= 400 || !upstream.body) {
      return res.status(502).send(`upstream ${upstream.status}`);
    }

    res.statusCode = upstream.status; // 200 or 206
    for (const h of ['content-type', 'content-length', 'content-range', 'accept-ranges', 'last-modified', 'etag']) {
      const v = upstream.headers.get(h);
      if (v) res.setHeader(h, v);
    }
    if (!upstream.headers.get('accept-ranges')) res.setHeader('Accept-Ranges', 'bytes');
    if (!upstream.headers.get('content-type')) res.setHeader('Content-Type', 'video/mp4');
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Cache-Control', 'public, max-age=3600');

    Readable.fromWeb(upstream.body).pipe(res);
  } catch (e) {
    res.status(502).send('fetch error: ' + (e && e.message ? e.message : e));
  }
};
