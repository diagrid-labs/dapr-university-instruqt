import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, mkdtempSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import {
  HOST, hostedPath, hostedUrl, initialVersion, findImageRefs, githubUrl,
  loadManifest, saveManifest, scanLabFiles, sha256, REPO_ROOT,
} from './hosted-images.mjs';

test('hostedPath drops the images folder and adds the version', () => {
  assert.equal(hostedPath('dapr-actors/1-cargo-holds/images/lifecycle.png', 1),
    'dapr-actors/1-cargo-holds/lifecycle-v1.png');
  assert.equal(hostedPath('dapr-actors/1-cargo-holds/images/lifecycle.png', 3),
    'dapr-actors/1-cargo-holds/lifecycle-v3.png');
});

test('hostedPath maps a badge outside images/ the same way', () => {
  assert.equal(hostedPath('catalyst-101/Diagrid-Dapr-Uni-Catalyst-101_x500.png', 1),
    'catalyst-101/Diagrid-Dapr-Uni-Catalyst-101_x500-v1.png');
});

test('a name that already ends in -vN is not versioned twice', () => {
  const p = 'dapr-workflow/3-task-chaining/images/dapr-uni-wf-task-chaining-demo-v1.png';
  assert.equal(initialVersion(p), 1);
  assert.equal(hostedPath(p, 1), 'dapr-workflow/3-task-chaining/dapr-uni-wf-task-chaining-demo-v1.png');
  assert.equal(hostedPath(p, 2), 'dapr-workflow/3-task-chaining/dapr-uni-wf-task-chaining-demo-v2.png');
  assert.equal(initialVersion('a/images/x-v3.png'), 3);
  assert.equal(initialVersion('a/images/x.png'), 1);
  assert.equal(initialVersion('a/images/xv1.png'), 1);
});

test('hostedUrl is on www.diagrid.io/university-images', () => {
  assert.equal(HOST, 'https://www.diagrid.io/university-images/');
  assert.equal(hostedUrl('dapr-actors/2-loading-frenzy/images/turns.png', 1),
    'https://www.diagrid.io/university-images/dapr-actors/2-loading-frenzy/turns-v1.png');
});

test('findImageRefs finds both forms in Markdown, HTML and HCL', () => {
  const gh = githubUrl('dapr-pubsub/6-swap-the-broker/images/badge_x300.png');
  const hosted = hostedUrl('dapr-actors/1-cargo-holds/images/lifecycle.png', 1);
  const text = [
    `![Alt text, with (parens)](${gh})`,
    `<a href="https://holopin.io/collect/x"><img src="${gh}" alt="badge" width="300"></a>`,
    `    <img src="${hosted}" alt="x" width="300" />`,
    '![other](https://docs.dapr.io/images/overview.png)',
  ].join('\n');
  assert.deepEqual(findImageRefs(text), [
    { url: gh, kind: 'github', path: 'dapr-pubsub/6-swap-the-broker/images/badge_x300.png' },
    { url: gh, kind: 'github', path: 'dapr-pubsub/6-swap-the-broker/images/badge_x300.png' },
    { url: hosted, kind: 'hosted', path: 'dapr-actors/1-cargo-holds/lifecycle-v1.png' },
  ]);
});

test('findImageRefs also finds raw.githubusercontent.com links', () => {
  const a = 'https://raw.githubusercontent.com/diagrid-labs/dapr-university-instruqt/refs/heads/main/dapr-101/5-pubsub-api/Diagrid-Dapr-Uni-101_x500.png';
  const b = 'https://raw.githubusercontent.com/diagrid-labs/dapr-university-instruqt/main/lab-a/images/c.png';
  assert.deepEqual(findImageRefs(`<img src="${a}" width="300">\n![x](${b})`), [
    { url: a, kind: 'github', path: 'dapr-101/5-pubsub-api/Diagrid-Dapr-Uni-101_x500.png' },
    { url: b, kind: 'github', path: 'lab-a/images/c.png' },
  ]);
});

test('the manifest round-trips sorted by repo path', () => {
  const dir = mkdtempSync(join(tmpdir(), 'manifest-'));
  const file = join(dir, 'hosted-images.json');
  saveManifest([
    { repoPath: 'b/images/y.png', version: 2, sha256: 'bb' },
    { repoPath: 'a/images/x.png', version: 1, sha256: 'aa' },
  ], file);
  assert.deepEqual(loadManifest(file).map((e) => e.repoPath), ['a/images/x.png', 'b/images/y.png']);
  assert.ok(readFileSync(file, 'utf8').endsWith('\n'));
  assert.deepEqual(loadManifest(join(dir, 'missing.json')), []);
});

test('scanLabFiles lists assignment.md, main.hcl and notes.md in labs only', () => {
  const root = mkdtempSync(join(tmpdir(), 'labs-'));
  for (const f of ['lab-a/main.hcl', 'lab-a/1-x/assignment.md', 'lab-a/1-x/notes.md', 'lab-a/1-x/tabs.md',
    'diagrams/node_modules/p/assignment.md', 'docs/notes.md']) {
    mkdirSync(join(root, f, '..'), { recursive: true });
    writeFileSync(join(root, f), '');
  }
  assert.deepEqual(scanLabFiles(root), ['lab-a/1-x/assignment.md', 'lab-a/1-x/notes.md', 'lab-a/main.hcl']);
});

// Repo checks: the labs, the manifest and the image files stay in step.
const labRefs = () => scanLabFiles().flatMap((rel) =>
  findImageRefs(readFileSync(join(REPO_ROOT, rel), 'utf8')).map((ref) => ({ rel, ...ref })));

test('no image loads from github.com', () => {
  const github = labRefs().filter((r) => r.kind === 'github').map((r) => `${r.rel}: ${r.url}`);
  assert.deepEqual(github, [], 'run node diagrams/sync-hosted-images.mjs --website <v0-website checkout>');
});

test('no image tag in a lab points at any GitHub host', () => {
  const tag = /!\[[^\]]*\]\(\s*([^)\s]+)|<img[^>]*\ssrc="([^"]+)"/g;
  const found = scanLabFiles().flatMap((rel) => [...readFileSync(join(REPO_ROOT, rel), 'utf8').matchAll(tag)]
    .map((m) => m[1] ?? m[2]).filter((u) => /(^|\.|\/\/)(github\.com|githubusercontent\.com)\//.test(u))
    .map((u) => `${rel}: ${u}`));
  assert.deepEqual(found, [], 'run node diagrams/sync-hosted-images.mjs --website <v0-website checkout>');
});

test('every hosted link is the current version of a manifest entry', () => {
  const current = new Set(loadManifest().map((e) => hostedPath(e.repoPath, e.version)));
  const stale = labRefs().filter((r) => r.kind === 'hosted' && !current.has(r.path)).map((r) => `${r.rel}: ${r.url}`);
  assert.deepEqual(stale, [], 'run node diagrams/sync-hosted-images.mjs --website <v0-website checkout>');
});

test('manifest matches the image files', () => {
  for (const e of loadManifest()) {
    const file = join(REPO_ROOT, e.repoPath);
    assert.ok(existsSync(file), `${e.repoPath} is in hosted-images.json but missing from the repo`);
    assert.equal(sha256(file), e.sha256,
      `${e.repoPath} changed since it was published; run node diagrams/sync-hosted-images.mjs --website <v0-website checkout>`);
  }
});
