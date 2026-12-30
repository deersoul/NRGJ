import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import worker from '../cloudflare/worker.mjs';

const base = 'https://deersoul6662.xyz/NRGJ';
const index = readFileSync('web/index.html', 'utf8').replace('$FLUTTER_BASE_HREF', '/NRGJ/');
const env = {
  ASSETS: {
    async fetch(input) {
      const request = new Request(input);
      assert.equal(request.url, base + '/');
      return new Response(request.method === 'HEAD' ? null : index, {
        headers: {'Content-Type': 'text/html; charset=utf-8'},
      });
    },
  },
};

for (const url of [base, base + '/share']) {
  test('link preview is available without a redirect or JavaScript at ' + url, async () => {
    const response = await worker.fetch(new Request(url), env);
    assert.equal(response.status, 200);
    assert.match(response.headers.get('Content-Type'), /^text\/html/);
    const head = (await response.text()).split('</head>')[0];
    assert.ok(head.includes('<base href="/NRGJ/">'));
    assert.ok(head.includes('rel="canonical" href="' + url + '"'));
    const tags = Object.fromEntries(
      Array.from(head.matchAll(/<meta property="(og:[^"]+)" content="([^"]+)"/g),
        ([, name, value]) => [name, value]),
    );
    assert.equal(tags['og:url'], url);
    assert.ok(tags['og:title'].includes('놀러가자'));
    assert.ok(tags['og:description'].length > 0);
    assert.equal(tags['og:image'], base + '/trip-card-v2.png');
    assert.equal(tags['og:image:secure_url'], tags['og:image']);
    const image = readFileSync('web/trip-card-v2.png');
    assert.equal(image.readUInt32BE(16), Number(tags['og:image:width']));
    assert.equal(image.readUInt32BE(20), Number(tags['og:image:height']));
    const probe = await worker.fetch(new Request(url, {method: 'HEAD'}), env);
    assert.equal(probe.status, 200);
    assert.equal(await probe.text(), '');
  });
}

test('course link has its own preview, canonical URL and image', async () => {
  const stops = [['123', 630, 30, 1400, 0, 60], ['456', 710, 20, 0, 8000, 40]];
  const data = [1, '서울', 1, 3, 600, 35, 3200, stops];
  const url = base + '/course/' + Buffer.from(JSON.stringify(data)).toString('base64url');
  const response = await worker.fetch(new Request(url), env);
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('referrer-policy'), 'no-referrer');
  assert.match(response.headers.get('x-robots-tag'), /noindex/);
  const head = (await response.text()).split('</head>')[0];
  assert.ok(head.includes('rel="canonical" href="' + url + '"'));
  assert.ok(head.includes('property="og:url" content="' + url + '"'));
  assert.ok(head.includes('property="og:title" content="놀러가자 · 함께 갈 여행 코스 2곳"'));
  assert.ok(head.includes('property="og:description" content="10:00 출발 · 13:05 귀가 · 대중교통 · 3명'));
  assert.ok(head.includes('property="og:image" content="' + base + '/course-card-v1.png"'));
  const image = readFileSync('web/course-card-v1.png');
  assert.equal(image.readUInt32BE(16), 800);
  assert.equal(image.readUInt32BE(20), 400);
  assert.equal(await (await worker.fetch(new Request(url, {method:'HEAD'}), env)).text(), '');
});

test('broken course URLs open the app error screen without reflecting path text', async () => {
  for (const path of ['bad', 'a'.repeat(4100), 'x%22%3E', 'a/b']) {
    const response = await worker.fetch(new Request(base + '/course/' + path), env);
    assert.equal(await response.text(), index);
  }
});
