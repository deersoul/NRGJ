// A public read-only API. Do not accept arbitrary URLs, parameters, types or IDs.
const endpoints = {images: 'detailImage2', common: 'detailCommon2', intro: 'detailIntro2'};
const fields = {
  images: ['originimgurl', 'smallimageurl', 'cpyrhtDivCd'],
  common: ['overview'],
  intro: ['usetime', 'usetimeculture', 'opentime', 'opentimefood', 'parkingfee',
    ...['parking', 'restdate', 'infocenter'].flatMap(
      key => ['', 'food', 'shopping', 'culture'].map(s => key + s))],
};

export function createHandler(types, key, send = fetch) {
  const cache = new Map();
  const pending = new Map();
  const counters = new Map();
  let minute = 0;
  let requests = 0;

  async function fetchData(id, part) {
    const params = new URLSearchParams({
      MobileOS: 'ETC', MobileApp: 'NRGJ', _type: 'json',
      pageNo: '1', numOfRows: '500', contentId: id, serviceKey: key,
    });
    if (part === 'images') params.set('imageYN', 'Y');
    if (part === 'intro') params.set('contentTypeId', String(types.get(id)));
    const url = 'https://apis.data.go.kr/B551011/KorService2/' + endpoints[part];
    const response = await send(url + '?' + params, {
      redirect: 'error', signal: AbortSignal.timeout(9000),
    });
    if (!response.ok) throw Error();
    const {header, body} = (await response.json()).response;
    if (!/^0+$/.test(String(header.resultCode)) || body.totalCount == null) throw Error();
    const input = body.items?.item;
    const rows = (Array.isArray(input) ? input : input ? [input] : [])
      .filter(row => String(row.contentid) === id)
      .map(row => {
        const item = {contentid: id};
        for (const field of fields[part]) {
          if (typeof row[field] === 'string') item[field] = row[field];
        }
        return item;
      });
    if (!rows.length && Number(body.totalCount) !== 0) throw Error();
    const result = JSON.stringify({totalCount: rows.length, items: {item: rows}});
    if (result.includes(key) || result.includes(encodeURIComponent(key))) throw Error();
    return result;
  }

  return async function handle(request) {
    const url = new URL(request.url);
    const match = /^\/(?:functions\/v1\/)?(?:nrgj-tour\/)?api\/places\/(\d{1,12})\/(images|intro|common)$/.exec(url.pathname);
    if (request.method !== 'GET' || !match || url.search || !types.has(match[1])) {
      return new Response(null, {status: 404});
    }
    if (request.headers.get('X-NRGJ') !== '1') return new Response(null, {status: 403});
    if (!key) return new Response(null, {status: 503});
    const [, id, part] = match;
    const name = id + '/' + part;
    const hit = cache.get(name);
    const ok = data => new Response(data, {headers: {
      'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'public, max-age=3600',
    }});
    if (hit && hit.until > Date.now()) return ok(hit.data);
    if (!pending.has(name)) {
      // Per-worker burst guard. Shared upstream quota is enforced by TourAPI.
      const now = Math.floor(Date.now()/60000);
      if (minute !== now) {
        minute = now;
        counters.clear();
        requests = 0;
      }
      const ip = request.headers.get('x-forwarded-for')?.split(',').pop().trim() || 'local';
      const count = counters.get(ip) || 0;
      if (count >= 40 || requests >= 100 || pending.size >= 16) {
        return new Response(null, {status: 429, headers: {'Retry-After':'60'}});
      }
      counters.set(ip, count+1);
      requests++;
      pending.set(name, fetchData(id, part).then(data => {
        if (cache.size >= 500) cache.delete(cache.keys().next().value);
        cache.set(name, {data, until: Date.now()+86400000});
        return data;
      }).finally(() => pending.delete(name)));
    }
    try {
      return ok(await pending.get(name));
    } catch {
      // Never forward an upstream error (it may contain the request URL).
      return new Response(null, {status: 503});
    }
  };
}
