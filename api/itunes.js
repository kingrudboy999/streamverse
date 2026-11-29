// Node serverless proxy for Apple's iTunes feeds/lookup/search.
// Same-origin so it keeps working even when a browser extension / ad-blocker
// blocks direct requests to itunes.apple.com. Adds CORS.
// Call as: /api/itunes?path=/us/rss/topmovies/limit=50/json
module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');

  const q = req.query || {};
  let path = q.path;
  if (Array.isArray(path)) path = path[0];
  if (!path || typeof path !== 'string' || !path.startsWith('/')) {
    res.status(400).send('missing or invalid path');
    return;
  }

  const url = `https://itunes.apple.com${path}`;
  try {
    const upstream = await fetch(url, {
      headers: { 'User-Agent': 'Mozilla/5.0 (StreamVerse)', Accept: 'application/json' },
    });
    const body = await upstream.text();
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.setHeader('Cache-Control', 'public, max-age=600');
    res.status(upstream.status).send(body);
  } catch (e) {
    res.status(502).json({ error: String((e && e.message) || e) });
  }
};
