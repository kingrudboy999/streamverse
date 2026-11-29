// Edge proxy for Internet Archive poster/thumbnail images.
export const config = { runtime: 'edge' };

export default async function handler(request) {
  const { searchParams } = new URL(request.url);
  const id = searchParams.get('id');
  if (!id) return new Response('missing id', { status: 400 });

  const target = `https://archive.org/services/img/${encodeURIComponent(id)}`;
  try {
    const upstream = await fetch(target, {
      redirect: 'follow',
      headers: { 'User-Agent': 'Mozilla/5.0 (StreamVerse)' },
    });
    if (!upstream.ok) {
      return new Response(`upstream ${upstream.status} :: ${target}`, { status: 502 });
    }
    const headers = new Headers();
    headers.set('Content-Type', upstream.headers.get('Content-Type') || 'image/jpeg');
    headers.set('Cache-Control', 'public, max-age=86400, s-maxage=604800, immutable');
    headers.set('Access-Control-Allow-Origin', '*');
    return new Response(upstream.body, { status: 200, headers });
  } catch (e) {
    return new Response(`fetch error: ${e && e.message ? e.message : e}`, { status: 502 });
  }
}
