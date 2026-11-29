// Node serverless proxy for Internet Archive poster/thumbnail images.
// archive.org omits CORS headers (and rejects the Edge runtime's fetch),
// so we fetch here and serve the bytes from our own origin.
const { Readable } = require('node:stream');

module.exports = async (req, res) => {
  const id = req.query && req.query.id;
  if (!id) return res.status(400).send('missing id');

  const target = `https://archive.org/services/img/${encodeURIComponent(id)}`;
  try {
    const upstream = await fetch(target, {
      headers: { 'User-Agent': 'Mozilla/5.0 (StreamVerse)' },
    });
    if (!upstream.ok || !upstream.body) {
      return res.status(502).send(`upstream ${upstream.status}`);
    }
    res.statusCode = 200;
    res.setHeader('Content-Type', upstream.headers.get('content-type') || 'image/jpeg');
    res.setHeader('Cache-Control', 'public, max-age=86400, s-maxage=604800, immutable');
    res.setHeader('Access-Control-Allow-Origin', '*');
    Readable.fromWeb(upstream.body).pipe(res);
  } catch (e) {
    res.status(502).send('fetch error: ' + (e && e.message ? e.message : e));
  }
};
