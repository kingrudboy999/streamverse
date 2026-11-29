// Node serverless proxy for The Movie Database (TMDB).
// Keeps TMDB_API_KEY server-side (never shipped to the browser) and adds CORS.
// Call as: /api/tmdb?path=/movie/upcoming&page=1
module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');

  const key = process.env.TMDB_API_KEY;
  if (!key) {
    // Signals the Flutter client to show its "add a TMDB key" state.
    res.status(503).json({ configured: false });
    return;
  }

  const q = req.query || {};
  const path = q.path;
  if (!path || typeof path !== 'string' || !path.startsWith('/')) {
    res.status(400).send('missing or invalid path');
    return;
  }

  const params = new URLSearchParams();
  for (const [k, v] of Object.entries(q)) {
    if (k !== 'path' && v != null) params.set(k, Array.isArray(v) ? v[0] : v);
  }
  params.set('api_key', key);

  const url = `https://api.themoviedb.org/3${path}?${params.toString()}`;
  try {
    const upstream = await fetch(url, {
      headers: { Accept: 'application/json' },
    });
    const body = await upstream.text();
    res.setHeader('Content-Type', 'application/json');
    res.setHeader('Cache-Control', 'public, max-age=300');
    res.status(upstream.status).send(body);
  } catch (e) {
    res.status(502).json({ error: String((e && e.message) || e) });
  }
};
