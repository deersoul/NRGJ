import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHandler } from '../supabase/functions/nrgj-tour/handler.mjs';
import groups from '../supabase/functions/nrgj-tour/places.json' with {type:'json'};
import { readFileSync } from 'node:fs';

const request = (part, id='123') => new Request(
  'https://example.org/functions/v1/nrgj-tour/api/places/'+id+'/'+part,
  {headers:{'X-NRGJ':'1'}});
const fakeKey = 'not-a-real-credential';
const types = new Map([['123', '39']]);

test('catalog matches all allowed content IDs and TourAPI types', () => {
  const rows = JSON.parse(readFileSync('assets/tour.json','utf8')).places;
  const table = new Map(Object.entries(groups).flatMap(([k,ids]) => ids.map(id => [String(id),Number(k)])));
  assert.equal(table.size,rows.length);
  for(const row of rows) assert.equal(table.get(row[0]),[12,39,39,14,12,38][row[3]]);
});

test('only registered resources reach KTO and duplicate calls share one result',async()=>{
  let calls=0;
  const run = createHandler(types,fakeKey,async url=>{
    calls++;
    const target=new URL(url);
    assert.equal(target.hostname,'apis.data.go.kr');
    assert.equal(target.searchParams.get('contentTypeId'),'39');
    assert.equal(target.searchParams.get('serviceKey'),fakeKey);
    return Response.json({response:{header:{resultCode:'0000'},body:{
      totalCount:1,items:{item:{contentid:'123',parkingfood:'가능',extra:fakeKey}},
    }}});
  });
  assert.equal((await run(request('intro','999'))).status,404);
  assert.equal((await run(request('intro?extra=1'))).status,404);
  assert.equal((await run(request('custom'))).status,404);
  const results = await Promise.all([run(request('intro')), run(request('intro'))]);
  results.push(await run(request('intro')));
  for(const response of results) {
    assert.equal(response.status,200);
    assert.deepEqual((await response.json()).items.item,[{contentid:'123', parkingfood:'가능'}]);
  }
  assert.equal(calls,1);
});

test('upstream errors never expose the URL or credential',async()=>{
  const run=createHandler(types,fakeKey, async url=>{throw Error(url);});
  const failure=await run(request('images'));
  assert.equal(failure.status,503);
  assert.equal(await failure.text(),'');
});
