// Usage: node diagrams/sync-hosted-images.mjs --website <v0-website checkout> [--dry-run]
//
// Publishes the lab images to the Diagrid website and points the labs at them. For every image
// a lab file links to (assignment.md, main.hcl, notes.md), it:
//   - gives a new image its first version, and a changed image (sha256 differs from
//     hosted-images.json) the next version;
//   - copies that version to <website>/public/university-images/<hosted path> (a file is never
//     overwritten: a different file at the target stops the run before anything is written);
//   - rewrites the links to https://www.diagrid.io/university-images/<hosted path> and updates
//     hosted-images.json.
// Then open the v0-website PR, merge it, and merge the lab PR once the images are live.
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  MANIFEST, REPO_ROOT, findImageRefs, hostedPath, hostedUrl, initialVersion, loadManifest,
  saveManifest, scanLabFiles, sha256,
} from './hosted-images.mjs';

/**
 * @param {{ root?: string, website: string, manifestFile?: string, dryRun?: boolean, log?: (s: string) => void }} o
 * @returns {{ published: string[], rewritten: string[] }} hosted paths copied, lab files changed
 */
export function sync({ root = REPO_ROOT, website, manifestFile = MANIFEST, dryRun = false, log = console.log }) {
  if (!website) throw new Error('--website <path to a v0-website checkout> is required');
  if (!existsSync(join(website, 'public'))) throw new Error(`${website} has no public/ folder; is it a v0-website checkout?`);
  const manifest = loadManifest(manifestFile);
  const byRepoPath = new Map(manifest.map((e) => [e.repoPath, { ...e }]));

  // Every hosted path the manifest has ever published, back to its repo path.
  const knownHosted = new Map();
  for (const e of manifest) {
    for (let v = initialVersion(e.repoPath); v <= e.version; v++) knownHosted.set(hostedPath(e.repoPath, v), e.repoPath);
  }

  // 1. Resolve every link to a repo image.
  const files = scanLabFiles(root).map((rel) => ({ rel, text: readFileSync(join(root, rel), 'utf8') }));
  const links = [];
  for (const f of files) {
    for (const ref of findImageRefs(f.text)) {
      const repoPath = ref.kind === 'github' ? ref.path : knownHosted.get(ref.path);
      if (!repoPath) throw new Error(`${f.rel}: ${ref.url} is not in ${manifestFile}`);
      if (!existsSync(join(root, repoPath))) throw new Error(`${f.rel}: links to ${repoPath}, which does not exist`);
      links.push({ file: f, url: ref.url, repoPath });
    }
  }

  // 2. Decide the current version of each linked image.
  const copies = [];
  // Every hosted path belongs to one repo image: the versions it published before, and the one
  // this run claims. Two images claiming one path would overwrite each other.
  const owner = new Map(knownHosted);
  for (const repoPath of [...new Set(links.map((l) => l.repoPath))].sort()) {
    const sha = sha256(join(root, repoPath));
    let entry = byRepoPath.get(repoPath);
    if (!entry) entry = { repoPath, version: initialVersion(repoPath), sha256: sha };
    else if (entry.sha256 !== sha) entry = { repoPath, version: entry.version + 1, sha256: sha };
    byRepoPath.set(repoPath, entry);
    const claimed = hostedPath(repoPath, entry.version);
    if (owner.has(claimed) && owner.get(claimed) !== repoPath) {
      throw new Error(`${claimed} would hold both ${owner.get(claimed)} and ${repoPath}; rename one of them`);
    }
    owner.set(claimed, repoPath);
    const target = join(website, 'public', 'university-images', hostedPath(repoPath, entry.version));
    if (existsSync(target)) {
      if (sha256(target) !== sha) {
        throw new Error(`${hostedPath(repoPath, entry.version)} is already on the website with different content; a hosted file is never overwritten`);
      }
    } else {
      copies.push({ from: join(root, repoPath), to: target, hosted: hostedPath(repoPath, entry.version) });
    }
  }

  // 3. New link text per file.
  const rewritten = [];
  for (const f of files) {
    let text = f.text;
    for (const l of links.filter((x) => x.file === f)) {
      text = text.split(l.url).join(hostedUrl(l.repoPath, byRepoPath.get(l.repoPath).version));
    }
    if (text !== f.text) rewritten.push({ rel: f.rel, text });
  }
  const entries = [...byRepoPath.values()];
  const manifestChanged = JSON.stringify(entries.sort((a, b) => a.repoPath.localeCompare(b.repoPath)))
    !== JSON.stringify([...manifest].sort((a, b) => a.repoPath.localeCompare(b.repoPath)));

  for (const c of copies) log(`${dryRun ? 'would publish' : 'publish'} university-images/${c.hosted}`);
  for (const r of rewritten) log(`${dryRun ? 'would rewrite' : 'rewrite'} ${r.rel}`);
  if (!dryRun) {
    for (const c of copies) {
      mkdirSync(dirname(c.to), { recursive: true });
      copyFileSync(c.from, c.to);
    }
    for (const r of rewritten) writeFileSync(join(root, r.rel), r.text);
    if (manifestChanged) saveManifest(entries, manifestFile);
  }
  if (!copies.length && !rewritten.length) log('nothing to publish');
  return { published: copies.map((c) => c.hosted), rewritten: rewritten.map((r) => r.rel) };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  const i = args.indexOf('--website');
  try {
    sync({ website: i >= 0 ? resolve(args[i + 1] ?? '') : undefined, dryRun: args.includes('--dry-run') });
  } catch (e) {
    console.error(`error: ${e.message}`);
    process.exit(1);
  }
}
