// Lab images are served from the Diagrid website (diagridio/v0-website, public/university-images/),
// because images loaded from github.com broke for learners. This repo stays the source: the
// images live in the page folders, and sync-hosted-images.mjs publishes them. See AGENTS.md.
//
// Hosted path: the repo path without its `images/` folder, with `-v<N>` before the extension.
// A name that already ends in `-v<N>` keeps it as its first version (no `-v1-v1`). A hosted
// file is never changed or deleted; a changed image gets the next version.
import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const REPO_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
export const MANIFEST = join(REPO_ROOT, 'diagrams', 'hosted-images.json');
export const HOST = 'https://www.diagrid.io/university-images/';
const GITHUB = 'https://github.com/diagrid-labs/dapr-university-instruqt/blob/';

const VERSIONED = /^(.*)-v(\d+)(\.[^./]+)$/;
const SPLIT_EXT = /^(.*)(\.[^./]+)$/;

/** The version a repo image starts at: N when its name ends in `-vN`, else 1. */
export function initialVersion(repoPath) {
  const m = repoPath.match(VERSIONED);
  return m ? Number(m[2]) : 1;
}

/** Path under university-images/ for one version of a repo image. */
export function hostedPath(repoPath, version) {
  const dirs = repoPath.split('/').filter((s) => s !== 'images');
  const name = dirs.pop();
  const v = name.match(VERSIONED);
  const [stem, ext] = v ? [v[1], v[3]] : name.match(SPLIT_EXT).slice(1);
  return [...dirs, `${stem}-v${version}${ext}`].join('/');
}

export const hostedUrl = (repoPath, version) => HOST + hostedPath(repoPath, version);

/** The old form, kept so the sync can find and replace it. */
export const githubUrl = (repoPath, ref = 'main') => `${GITHUB}${ref}/${repoPath}?raw=true`;

const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const RAW = 'https://raw.githubusercontent.com/diagrid-labs/dapr-university-instruqt/';
// github.com/.../blob/<ref>/<path>?raw=true, raw.githubusercontent.com/.../[refs/heads/]<ref>/<path>,
// or the hosted form.
const URL_PATTERN = new RegExp(
  `${escape(GITHUB)}[^/\\s"')]+/([^?\\s"')]+)\\?raw=true`
  + `|${escape(RAW)}(?:refs/heads/)?[^/\\s"')]+/([^?\\s"')]+)`
  + `|${escape(HOST)}([^\\s"')]+)`, 'g');

/**
 * Every lab image URL in a text, in order: `kind` 'github' with the repo path, or 'hosted' with
 * the path under university-images/. Other images (docs.dapr.io) are ignored.
 * @returns {{ url: string, kind: 'github' | 'hosted', path: string }[]}
 */
export function findImageRefs(text) {
  return [...text.matchAll(URL_PATTERN)].map((m) => (m[3] === undefined
    ? { url: m[0], kind: 'github', path: m[1] ?? m[2] }
    : { url: m[0], kind: 'hosted', path: m[3] }));
}

/** @returns {{ repoPath: string, version: number, sha256: string }[]} */
export function loadManifest(file = MANIFEST) {
  return existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : [];
}

export function saveManifest(entries, file = MANIFEST) {
  const sorted = [...entries].sort((a, b) => a.repoPath.localeCompare(b.repoPath));
  writeFileSync(file, `${JSON.stringify(sorted, null, 2)}\n`);
}

export const sha256 = (file) => createHash('sha256').update(readFileSync(file)).digest('hex');

const NOT_LABS = new Set(['diagrams', 'docs', 'modules', 'tools', 'node_modules']);
const LAB_FILES = new Set(['assignment.md', 'main.hcl', 'notes.md']);

/** Lab files that can show images to learners, relative to root, sorted. */
export function scanLabFiles(root = REPO_ROOT) {
  const found = [];
  const walk = (dir, top) => {
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
      if (entry.name.startsWith('.') || entry.name === 'node_modules') continue;
      if (top && NOT_LABS.has(entry.name)) continue;
      const full = join(dir, entry.name);
      if (entry.isDirectory()) walk(full, false);
      else if (!top && LAB_FILES.has(entry.name)) found.push(relative(root, full).split('\\').join('/'));
    }
  };
  walk(root, true);
  return found.sort();
}
