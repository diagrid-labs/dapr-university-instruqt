// Usage: node diagrams/check-hosted-urls.mjs
// Requests every www.diagrid.io/university-images URL the labs link to and fails unless each one
// answers 200 with an image/png body. Run by .github/workflows/image-links.yml on lab PRs and daily.
import { readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { REPO_ROOT, findImageRefs, scanLabFiles } from './hosted-images.mjs';

/** Unique hosted image URLs in the lab files, sorted. */
export function hostedUrlsInLabs(root = REPO_ROOT) {
  const urls = scanLabFiles(root).flatMap((rel) => findImageRefs(readFileSync(join(root, rel), 'utf8')))
    .filter((r) => r.kind === 'hosted').map((r) => r.url);
  return [...new Set(urls)].sort();
}

/** @returns {Promise<string[]>} one line per URL that failed */
export async function checkUrls(urls, { fetchImpl = fetch, retries = 2, delayMs = 2000 } = {}) {
  const failures = [];
  for (const url of urls) {
    let result;
    for (let attempt = 0; attempt <= retries; attempt++) {
      try {
        const res = await fetchImpl(url, { method: 'HEAD', redirect: 'manual' });
        const type = res.headers.get('content-type') ?? '';
        result = res.status === 200 && type.startsWith('image/png') ? null : `${url}: ${res.status} ${type}`;
        if (result === null || res.status < 500) break;
      } catch (e) {
        result = `${url}: ${e.message}`;
      }
      if (attempt < retries) await new Promise((r) => setTimeout(r, delayMs));
    }
    if (result) failures.push(result);
  }
  return failures;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const urls = hostedUrlsInLabs();
  const failures = await checkUrls(urls);
  console.log(`${urls.length - failures.length} of ${urls.length} hosted images answer 200 image/png`);
  if (failures.length) {
    console.error(failures.join('\n'));
    console.error('A new image is only live after its v0-website PR is merged and deployed.');
    process.exit(1);
  }
}
