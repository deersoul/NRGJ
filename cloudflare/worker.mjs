const tour = 'https://nuzdsrqrppvwmwdavudu.supabase.co/functions/v1/nrgj-tour';

// Only bounded numbers and fixed labels go into the preview. Never insert
// user-supplied place names or unvalidated path text into HTML.
function preview(token) {
  if (!/^[A-Za-z0-9_-]{1,4096}$/.test(token)) return null;
  try {
    const data = JSON.parse(atob(token.replaceAll('-', '+').replaceAll('_', '/')));
    if (!Array.isArray(data) || data.length !== 8 || data[0] !== 1) return null;
    const [, , vehicle, people, start, back, , stops] = data;
    if (!Array.isArray(stops) || !stops.length || stops.length > 40 ||
        !stops.every(s => Array.isArray(s) && s.length === 6)) return null;
    const last = stops[stops.length - 1];
    const finish = last[1] + last[5] + back;
    if (![vehicle, people, start, back, last[1], last[5], finish].every(Number.isSafeInteger) ||
        vehicle < 0 || vehicle > 2 || people < 1 || people > 12 ||
        start < 0 || start >= 1440 || finish < start || finish > 5760) return null;
    const time = m => String(Math.floor(m / 60)).padStart(2, '0') + ':' + String(m % 60).padStart(2, '0');
    return {
      title: '놀러가자 · 함께 갈 여행 코스 ' + stops.length + '곳',
      description: time(start) + ' 출발 · ' + time(finish) + ' 귀가 · ' +
          ['자차', '대중교통', '도보'][vehicle] + ' · ' + people + '명 | 장소 사진과 일정, 예상 비용을 확인해 보세요.',
    };
  } catch {
    return null;
  }
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const course = url.pathname === '/NRGJ/course' || url.pathname.startsWith('/NRGJ/course/');
    if ((course || url.pathname === '/NRGJ/share') && ['GET', 'HEAD'].includes(request.method)) {
      const index = await env.ASSETS.fetch(new URL('/NRGJ/', url).href);
      if (!index.ok) return index;
      let html = await index.text();
      const card = course ? preview(url.pathname.slice('/NRGJ/course/'.length)) : null;
      if (!course || card) {
        const link = 'https://deersoul6662.xyz' + url.pathname;
        html = html.replaceAll('="https://deersoul6662.xyz/NRGJ"', '="' + link + '"');
      }
      if (card) {
        html = html
          .replace(/(<meta (?:property="og:title"|name="twitter:title") content=")[^"]*/g, '$1' + card.title)
          .replace(/(<meta (?:property="og:description"|name="(?:twitter:)?description") content=")[^"]*/g, '$1' + card.description)
          .replace(/<title>[^<]*<\/title>/, '<title>' + card.title + '</title>')
          .replaceAll('trip-card-v2.png', 'course-card-v1.png')
          .replace(/(<meta property="og:image:alt" content=")[^"]*/, '$1함께 떠날 여행 코스');
      }
      return new Response(request.method === 'HEAD' ? null : html, {
        headers: {
          'Content-Type': 'text/html; charset=utf-8',
          'Cache-Control': 'public, max-age=0, must-revalidate',
          ...(course ? {'Referrer-Policy': 'no-referrer', 'X-Robots-Tag': 'noindex, nofollow'} : {}),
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
