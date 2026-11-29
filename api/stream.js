// Edge proxy for Internet Archive video files.
// archive.org redirects downloads to a data node that drops CORS headers,
// so we stream the bytes through our own origin and forward Range requests
// to keep seeking/scrubbing working.
export const config = { runtime: 'edge' };

export default async function handler(request) {
  const { searchParams } = new URL(request.url);
  const id = searchParams.get('id');
  const file = searchParams.get('file');
  if (!id || !file) return new Response('missing id/file', { status: 400 });

  const target =
    `https://archive.org/download/${encodeURIComponent(id)}/${encodeURIComponent(file)}`;

  const range = request.headers.get('range');
  const upstream = await fetch(target, {
    headers: range ? { Range: range } : {},
    redirect: 'follow',
  });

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
}
