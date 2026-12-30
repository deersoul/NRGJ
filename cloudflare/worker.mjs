const tour = 'https://nuzdsrqrppvwmwdavudu.supabase.co/functions/v1/nrgj-tour';

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    // Keep the share URL distinct in link preview caches. Deliver the same
    // app without a redirect, with matching metadata before Flutter loads.
    if (url.pathname === '/NRGJ/share' && ['GET', 'HEAD'].includes(request.method)) {
      const index = await env.ASSETS.fetch(new URL('/NRGJ/', url).href);
      if (!index.ok) return index;
      const html = (await index.text()).replaceAll(
        '="https://deersoul6662.xyz/NRGJ"',
        '="https://deersoul6662.xyz/NRGJ/share"',
      );
      return new Response(request.method === 'HEAD' ? null : html, {
        headers: {
          'Content-Type': 'text/html; charset=utf-8',
          'Cache-Control': 'public, max-age=0, must-revalidate',
        },
      });
    }
    // Serve the index at both /NRGJ and /NRGJ/ without changing the user-facing URL.
    if (url.pathname === '/NRGJ' && ['GET', 'HEAD'].includes(request.method)) {
      url.pathname = '/NRGJ/';
      return env.ASSETS.fetch(new Request(url, request));
    }
    const route = /^\/NRGJ\/api\/places\/(\d{1,12})\/(images|common|intro)$/.exec(url.pathname);
    if (!route || url.search || request.method !== 'GET') {
      return new Response(null, {status: 404});
    }
    if (request.headers.get('X-NRGJ') !== '1' ||
        (request.headers.get('Origin') && request.headers.get('Origin') !== url.origin)) {
      return new Response(null, {status: 403});
    }

    // Only send the place ID and section to the existing read-only proxy.
    // Never forward cookies, browser credentials or the original request headers.
    const cache = caches.default;
    const hit = await cache.match(url.href);
    if (hit) return hit;
    try {
      const upstream = await fetch(tour + '/api/places/' + route[1] + '/' + route[2], {
        headers: {'X-NRGJ': '1'},
        redirect: 'manual',
        signal: AbortSignal.timeout(11500),
      });
      if (upstream.status >= 400) return new Response(null, {status: upstream.status});
      if (upstream.status !== 200 ||
          !upstream.headers.get('Content-Type')?.startsWith('application/json')) {
        return new Response(null, {status: 502});
      }
      const result = new Response(upstream.body, {
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': 'public, max-age=3600',
          'X-Content-Type-Options': 'nosniff',
        },
      });
      ctx.waitUntil(cache.put(url.href, result.clone()).catch(() => {}));
      return result;
    } catch {
      return new Response(null, {status: 503});
    }
  },
};
