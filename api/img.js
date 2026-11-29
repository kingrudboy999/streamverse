// Edge proxy for Internet Archive poster/thumbnail images.
// archive.org's image service does not send CORS headers, which breaks
// Flutter web (CanvasKit). Serving the bytes from our own origin fixes it.
export const config = { runtime: 'edge' };

export default async function handler(request) {
  const { searchParams } = new URL(request.url);
  const id = searchParams.get('id');
  if (!id) return new Response('missing id', { status: 400 });

  const target = `https://archive.org/services/img/${encodeURIComponent(id)}`;
  const upstream = await fetch(target, { redirect: 'follow' });
  if (!upstream.ok) {
    return new Response('image unavailable', { status: upstream.status });
  }

  const headers = new Headers();
  headers.set('Content-Type', upstream.headers.get('Content-Type') || 'image/jpeg');
  headers.set('Cache-Control', 'public, max-age=86400, s-maxage=604800, immutable');
  headers.set('Access-Control-Allow-Origin', '*');
  return new Response(upstream.body, { status: 200, headers });
}
