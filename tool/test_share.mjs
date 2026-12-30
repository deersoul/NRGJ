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
