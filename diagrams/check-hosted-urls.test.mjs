import { test } from 'node:test';
import assert from 'node:assert/strict';
import { checkUrls, hostedUrlsInLabs } from './check-hosted-urls.mjs';

const response = (status, type = 'image/png') => ({ status, headers: { get: (k) => (k === 'content-type' ? type : null) } });

test('a 200 image/png passes, anything else is reported', async () => {
  const answers = {
    'https://www.diagrid.io/university-images/a-v1.png': response(200),
    'https://www.diagrid.io/university-images/b-v1.png': response(404, 'text/html'),
    'https://www.diagrid.io/university-images/c-v1.png': response(200, 'text/html'),
  };
  const failures = await checkUrls(Object.keys(answers), { fetchImpl: async (u) => answers[u], retries: 0 });
  assert.deepEqual(failures, [
    'https://www.diagrid.io/university-images/b-v1.png: 404 text/html',
    'https://www.diagrid.io/university-images/c-v1.png: 200 text/html',
  ]);
});

test('a failed request is retried before it is reported', async () => {
  let calls = 0;
  const fetchImpl = async () => {
    calls += 1;
    if (calls === 1) throw new Error('ECONNRESET');
    return response(200);
  };
  assert.deepEqual(await checkUrls(['https://www.diagrid.io/university-images/a-v1.png'], { fetchImpl, retries: 2, delayMs: 0 }), []);
  assert.equal(calls, 2);
});

test('the labs link to at least one hosted image, each URL once', () => {
  const urls = hostedUrlsInLabs();
  assert.ok(urls.length > 0);
  assert.equal(new Set(urls).size, urls.length);
  assert.ok(urls.every((u) => u.startsWith('https://www.diagrid.io/university-images/')));
});
