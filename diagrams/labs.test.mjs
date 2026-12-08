import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { scenes } from './scenes/index.mjs';
import { REPO_ROOT, PAGES, PENDING, imageUrl } from './labs.mjs';
import { findImageRefs } from './hosted-images.mjs';

test('imageUrl gives the current hosted version from the manifest', () => {
  const manifest = [{ repoPath: 'dapr-pubsub/1-subscription-types/images/pubsub-pattern.png', version: 2, sha256: 'x' }];
  assert.equal(imageUrl('dapr-pubsub/1-subscription-types', 'pubsub-pattern.png', manifest),
    'https://www.diagrid.io/university-images/dapr-pubsub/1-subscription-types/pubsub-pattern-v2.png');
  assert.equal(imageUrl('a/b', 'c.png', []), 'https://www.diagrid.io/university-images/a/b/c-v1.png');
});

// Repo checks, over every PAGES entry and every registered scene.
const entries = Object.entries(PAGES);
const assignment = (page) => readFileSync(join(REPO_ROOT, page, 'assignment.md'), 'utf8');

test('scenes and PAGES match', () => {
  assert.deepEqual(Object.keys(scenes).sort(), Object.keys(PAGES).sort());
});

test('scenes fit the column', () => {
  for (const [name, scene] of Object.entries(scenes)) {
    assert.ok(scene.width >= 440 && scene.width <= 500, `${name}: width ${scene.width} outside 440-500`);
    assert.ok(scene.width / scene.height >= 1.33, `${name}: aspect ${(scene.width / scene.height).toFixed(2)} below 1.33`);
  }
});

test('page images match out', () => {
  for (const [name, { page, file }] of entries) {
    const img = join(REPO_ROOT, page, 'images', file);
    const out = join(REPO_ROOT, 'diagrams', 'out', `${name}-dark.png`);
    assert.ok(existsSync(out), `${name}: missing ${out}`);
    // A pending scene has no copy on its page yet, and may have one the moment
    // someone runs copy-to-labs.mjs; either way the page does not show it.
    if (PENDING.has(name) && !existsSync(img)) continue;
    assert.ok(existsSync(img), `${name}: missing ${img}`);
    assert.ok(readFileSync(img).equals(readFileSync(out)), `${name}: ${page}/images/${file} differs from out/${name}-dark.png (run copy-to-labs.mjs)`);
  }
});

test('each image is placed once, and a pending one not at all', () => {
  for (const [name, { page, file }] of entries) {
    const url = imageUrl(page, file);
    const count = findImageRefs(assignment(page)).filter((r) => r.url === url).length;
    const expected = PENDING.has(name) ? 0 : 1;
    assert.equal(count, expected, expected === 0
      ? `${name}: ${page}/assignment.md links ${url}, which is not hosted yet. Publish it (AGENTS.md#lab-images) and take the scene out of PENDING in labs.mjs`
      : `${name}: expected one link to ${url} in ${page}/assignment.md`);
  }
});
