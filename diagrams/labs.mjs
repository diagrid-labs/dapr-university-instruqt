// Scene name -> the lab page it illustrates and the image file name there.
// Tasks that add a scene add its entry here and register the scene in scenes/index.mjs.
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { hostedUrl, initialVersion, loadManifest } from './hosted-images.mjs';

export const REPO_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');

/** @type {Record<string, { page: string, file: string }>} */
export const PAGES = {
  'agents-1-conversation': { page: 'dapr-agents/1-llm-client', file: 'conversation.png' },
  'agents-2-loop': { page: 'dapr-agents/2-durable-agent-http', file: 'loop.png' },
  'agents-2-resume': { page: 'dapr-agents/2-durable-agent-http', file: 'resume.png' },
  'agents-5-children': { page: 'dapr-agents/5-workflow-agents', file: 'children.png' },
  'actors-1-lifecycle': { page: 'dapr-actors/1-cargo-holds', file: 'lifecycle.png' },
  'actors-1-architecture': { page: 'dapr-actors/1-cargo-holds', file: 'architecture.png' },
  'actors-2-turns': { page: 'dapr-actors/2-loading-frenzy', file: 'turns.png' },
  'actors-3-transfer': { page: 'dapr-actors/3-quartermaster', file: 'transfer.png' },
  'actors-4-timer-reminder': { page: 'dapr-actors/4-life-support', file: 'timer-reminder.png' },
  'actors-4-restart': { page: 'dapr-actors/4-life-support', file: 'restart.png' },
  '101-2-dapr-init': { page: 'dapr-101/2-dapr-cli', file: 'dapr-init.png' },
  '101-3-state': { page: 'dapr-101/3-state-management-api', file: 'state.png' },
  '101-4-invocation': { page: 'dapr-101/4-service-invocation-api', file: 'invocation.png' },
  '101-5-pubsub': { page: 'dapr-101/5-pubsub-api', file: 'pubsub.png' },
  'bindings-1-cron': { page: 'dapr-bindings/1-cron-input-binding', file: 'cron.png' },
  'bindings-1-directions': { page: 'dapr-bindings/1-cron-input-binding', file: 'directions.png' },
  'bindings-2-output': { page: 'dapr-bindings/2-postgres-output-binding', file: 'output.png' },
  'bindings-3-two-components': { page: 'dapr-bindings/3-state-vs-binding', file: 'two-components.png' },
  'bindings-4-subspace-beacon': { page: 'dapr-bindings/4-subspace-beacon', file: 'subspace-beacon.png' },
  'durable-agents-1-architecture': { page: 'durable-agents/1-durable-agents', file: 'architecture.png' },
  'durable-agents-2-step-graphs': { page: 'durable-agents/2-run-the-agent', file: 'step-graphs.png' },
  'durable-agents-3-resume': { page: 'durable-agents/3-crash-and-resume', file: 'resume.png' },
  'durable-agents-4-lifecycle': { page: 'durable-agents/4-operate-the-run', file: 'lifecycle.png' },
  'pubsub-1-components': { page: 'dapr-pubsub/1-subscription-types', file: 'pubsub-components.png' },
  'pubsub-1-demo': { page: 'dapr-pubsub/1-subscription-types', file: 'demo.png' },
  'pubsub-1-pattern': { page: 'dapr-pubsub/1-subscription-types', file: 'pubsub-pattern.png' },
  'pubsub-2-streaming': { page: 'dapr-pubsub/2-streaming-subscriptions', file: 'streaming.png' },
  'pubsub-3-envelope': { page: 'dapr-pubsub/3-cloudevents', file: 'envelope.png' },
  'pubsub-4-bulk': { page: 'dapr-pubsub/4-bulk-messages', file: 'bulk.png' },
  'pubsub-5-routing': { page: 'dapr-pubsub/5-routing-and-dead-letters', file: 'routing.png' },
  'secrets-1-cloud-stores': { page: 'dapr-secrets/1-what-is-the-secrets-api', file: 'secrets-cloud-stores.png' },
  'secrets-2-secret-ref': { page: 'dapr-secrets/2-component-and-parameters', file: 'secret-ref.png' },
  'secrets-3-scoping': { page: 'dapr-secrets/3-secret-scoping', file: 'scoping.png' },
  'workflow-101-1-architecture': { page: 'dapr-workflow-101/1-durable-execution', file: 'architecture.png' },
  'workflow-101-1-replay': { page: 'dapr-workflow-101/1-durable-execution', file: 'replay.png' },
  'workflow-101-2-chain': { page: 'dapr-workflow-101/2-task-chaining', file: 'chain.png' },
  'workflow-101-3-fan-out': { page: 'dapr-workflow-101/3-fan-out-fan-in', file: 'fan-out.png' },
  'workflow-101-4-monitor': { page: 'dapr-workflow-101/4-monitor', file: 'monitor.png' },
  'workflow-101-5-approval': { page: 'dapr-workflow-101/5-human-in-the-loop', file: 'approval.png' },
  'workflow-101-6-lifecycle': { page: 'dapr-workflow-101/6-management', file: 'lifecycle.png' },
  'workflow-aspire-1-architecture': { page: 'dapr-workflow-aspire/1-create-the-solution', file: 'architecture.png' },
  'workflow-aspire-2-workflow': { page: 'dapr-workflow-aspire/2-write-the-workflow', file: 'workflow.png' },
  'workflow-aspire-3-apphost': { page: 'dapr-workflow-aspire/3-orchestrate-with-aspire', file: 'apphost.png' },
  'workflow-aspire-4-resume': { page: 'dapr-workflow-aspire/4-run-and-inspect', file: 'resume.png' },
  'workflows-actors-1-thing-process': { page: 'dapr-workflows-actors/1-thing-and-process', file: 'thing-and-process.png' },
  'workflows-actors-2-crash': { page: 'dapr-workflows-actors/2-crash-halfway', file: 'crash.png' },
  'workflows-actors-3-keys': { page: 'dapr-workflows-actors/3-telemetry-firehose', file: 'keys.png' },
  'workflows-actors-4-waiting': { page: 'dapr-workflows-actors/4-waiting', file: 'waiting.png' },
  'workflows-actors-5-loop': { page: 'dapr-workflows-actors/5-better-together', file: 'loop.png' },
};

// Scenes that are drawn but not yet ON their page. A lab may only link an image
// once that image is live on www.diagrid.io: the `image-links` CI job fetches
// every hosted URL a lab links to and fails unless it answers 200, so a link
// added before the v0-website PR is deployed turns that job red (see
// AGENTS.md#lab-images for the two-PR order). Until then the scene is exported
// and registered here, the page says nothing about it, and labs.test.mjs holds
// it to exactly that: no link, and no copy in the page's images folder yet.
// Take a name out of this set in the PR that places the image on the page.
export const PENDING = new Set([
  'durable-agents-1-architecture',
  'durable-agents-2-step-graphs',
  'durable-agents-3-resume',
  'durable-agents-4-lifecycle',
]);

// The URL a page uses for its image: the current hosted version on www.diagrid.io
// (see hosted-images.mjs; sync-hosted-images.mjs publishes new versions).
export function imageUrl(page, file, manifest = loadManifest()) {
  const repoPath = `${page}/images/${file}`;
  const entry = manifest.find((e) => e.repoPath === repoPath);
  return hostedUrl(repoPath, entry ? entry.version : initialVersion(repoPath));
}
