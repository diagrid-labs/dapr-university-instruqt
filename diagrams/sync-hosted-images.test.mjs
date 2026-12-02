import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { githubUrl, hostedUrl, loadManifest } from './hosted-images.mjs';
import { sync } from './sync-hosted-images.mjs';

const put = (root, rel, data) => {
  mkdirSync(join(root, rel, '..'), { recursive: true });
  writeFileSync(join(root, rel), data);
};
const read = (root, rel) => readFileSync(join(root, rel), 'utf8');

// Two labs: a page image, a badge shown on the start screen and on the last page, and an image
// whose name already ends in -v1.
function fixture() {
  const root = mkdtempSync(join(tmpdir(), 'sync-root-'));
  const website = mkdtempSync(join(tmpdir(), 'sync-site-'));
  mkdirSync(join(website, 'public'));
  put(root, 'lab-a/1-x/images/c.png', 'C1');
  put(root, 'lab-a/1-x/images/badge_x300.png', 'B1');
  put(root, 'lab-b/1-y/images/demo-v1.png', 'D1');
  put(root, 'lab-a/1-x/assignment.md',
    `![c](${githubUrl('lab-a/1-x/images/c.png')})\n<a href="h"><img src="${githubUrl('lab-a/1-x/images/badge_x300.png')}" width="300"></a>\n`);
  put(root, 'lab-a/main.hcl', `    <img src="${githubUrl('lab-a/1-x/images/badge_x300.png')}" alt="b" />\n`);
  put(root, 'lab-b/1-y/assignment.md', `![d](${githubUrl('lab-b/1-y/images/demo-v1.png')})\n`);
  return { root, website, manifestFile: join(root, 'hosted-images.json'), log: () => {} };
}

test('the first run publishes every image once and rewrites every link', () => {
  const o = fixture();
  const result = sync(o);
  assert.deepEqual(result.published.sort(), [
    'lab-a/1-x/badge_x300-v1.png', 'lab-a/1-x/c-v1.png', 'lab-b/1-y/demo-v1.png']);
  assert.equal(read(o.website, 'public/university-images/lab-a/1-x/c-v1.png'), 'C1');
  assert.equal(read(o.website, 'public/university-images/lab-b/1-y/demo-v1.png'), 'D1');
  const badge = hostedUrl('lab-a/1-x/images/badge_x300.png', 1);
  assert.equal(read(o.root, 'lab-a/main.hcl'), `    <img src="${badge}" alt="b" />\n`);
  assert.ok(read(o.root, 'lab-a/1-x/assignment.md').includes(`<img src="${badge}" width="300">`));
  assert.ok(!read(o.root, 'lab-a/1-x/assignment.md').includes('github.com'));
  assert.deepEqual(loadManifest(o.manifestFile).map((e) => [e.repoPath, e.version]), [
    ['lab-a/1-x/images/badge_x300.png', 1], ['lab-a/1-x/images/c.png', 1], ['lab-b/1-y/images/demo-v1.png', 1]]);
});

test('a second run changes nothing', () => {
  const o = fixture();
  sync(o);
  const before = [read(o.root, 'lab-a/1-x/assignment.md'), read(o.root, 'hosted-images.json')];
  const result = sync(o);
  assert.deepEqual(result.published, []);
  assert.deepEqual(result.rewritten, []);
  assert.deepEqual([read(o.root, 'lab-a/1-x/assignment.md'), read(o.root, 'hosted-images.json')], before);
});

test('a changed image gets the next version and the old one stays', () => {
  const o = fixture();
  sync(o);
  put(o.root, 'lab-b/1-y/images/demo-v1.png', 'D2');
  const result = sync(o);
  assert.deepEqual(result.published, ['lab-b/1-y/demo-v2.png']);
  assert.equal(read(o.website, 'public/university-images/lab-b/1-y/demo-v1.png'), 'D1');
  assert.equal(read(o.website, 'public/university-images/lab-b/1-y/demo-v2.png'), 'D2');
  assert.equal(read(o.root, 'lab-b/1-y/assignment.md'), `![d](${hostedUrl('lab-b/1-y/images/demo-v1.png', 2)})\n`);
});

test('a different file already at the target stops the run before any write', () => {
  const o = fixture();
  put(o.website, 'public/university-images/lab-a/1-x/c-v1.png', 'SOMETHING ELSE');
  const before = read(o.root, 'lab-a/1-x/assignment.md');
  assert.throws(() => sync(o), /lab-a\/1-x\/c-v1\.png.*different/);
  assert.equal(read(o.root, 'lab-a/1-x/assignment.md'), before);
  assert.ok(!existsSync(join(o.website, 'public/university-images/lab-b/1-y/demo-v1.png')));
  assert.ok(!existsSync(o.manifestFile));
});

test('a hosted link the manifest does not know stops the run', () => {
  const o = fixture();
  put(o.root, 'lab-b/1-y/assignment.md', `![d](${hostedUrl('lab-b/1-y/images/nope.png', 1)})\n`);
  assert.throws(() => sync(o), /lab-b\/1-y\/assignment\.md.*nope-v1\.png/);
});

test('a link to a missing repo image stops the run', () => {
  const o = fixture();
  put(o.root, 'lab-b/1-y/assignment.md', `![d](${githubUrl('lab-b/1-y/images/gone.png')})\n`);
  assert.throws(() => sync(o), /lab-b\/1-y\/images\/gone\.png/);
});

test('--dry-run reports but writes nothing', () => {
  const o = fixture();
  const before = read(o.root, 'lab-a/1-x/assignment.md');
  const result = sync({ ...o, dryRun: true });
  assert.equal(result.published.length, 3);
  assert.equal(read(o.root, 'lab-a/1-x/assignment.md'), before);
  assert.ok(!existsSync(join(o.website, 'public/university-images')));
  assert.ok(!existsSync(o.manifestFile));
});

test('two repo images that map to the same hosted path stop the run before any write', () => {
  const o = fixture();
  put(o.root, 'lab-b/1-y/c.png', 'OTHER');
  put(o.root, 'lab-b/1-y/images/c.png', 'MINE');
  put(o.root, 'lab-b/1-y/notes.md', `![a](${githubUrl('lab-b/1-y/c.png')})\n![b](${githubUrl('lab-b/1-y/images/c.png')})\n`);
  assert.throws(() => sync(o), /lab-b\/1-y\/c-v1\.png.*lab-b\/1-y\/c\.png.*lab-b\/1-y\/images\/c\.png|lab-b\/1-y\/c-v1\.png.*lab-b\/1-y\/images\/c\.png.*lab-b\/1-y\/c\.png/);
  assert.ok(!existsSync(join(o.website, 'public/university-images')));
});
