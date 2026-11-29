// Edge proxy for Internet Archive video files (forwards Range for seeking).
export const config = { runtime: 'edge' };

export default async function handler(request) {
  const { searchParams } = new URL(request.url);
  const id = searchParams.get('id');
  const file = searchParams.get('file');
  if (!id || !file) return new Response('missing id/file', { status: 400 });

  const target =
    `https://archive.org/download/${encodeURIComponent(id)}/${encodeURIComponent(file)}`;

  const range = request.headers.get('range');
  try {
    const reqHeaders = { 'User-Agent': 'Mozilla/5.0 (StreamVerse)' };
    if (range) reqHeaders['Range'] = range;
    const upstream = await fetch(target, { headers: reqHeaders, redirect: 'follow' });

    if (upstream.status >= 400) {
      return new Response(`upstream ${upstream.status} :: ${target}`, { status: 502 });
    }

    const headers = new Headers();
    for (const h of ['Content-Type', 'Content-Length', 'Content-Range', 'Accept-Ranges', 'Last-Modified', 'ETag']) {
      const v = upstream.headers.get(h);
      if (v) headers.set(h, v);
    }
    if (!headers.has('Accept-Ranges')) headers.set('Accept-Ranges', 'bytes');
    if (!headers.has('Content-Type')) headers.set('Content-Type', 'video/mp4');
    headers.set('Access-Control-Allow-Origin', '*');
    headers.set('Cache-Control', 'public, max-age=3600');

    return new Response(upstream.body, { status: upstream.status, headers });
  } catch (e) {
    return new Response(`fetch error: ${e && e.message ? e.message : e}`, { status: 502 });
  }
}
