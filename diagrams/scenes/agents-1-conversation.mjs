// dapr-agents page 1 (call an LLM through Dapr), section 2 "The components":
// the path of a prompt from the app to OpenAI, and where the key comes from.
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at dcb0733, folder agents/python/):
// - llm-client: the app ID (demo1-llm-client/dapr.yaml), the green hexagon.
// - DaprChatClient: the client in llm-client/01_llm_client.py
//   (DaprChatClient(component_name="llm-provider")), code under the app.
// - The Dapr sidecar of llm-client, captioned Conversation API (section 1: "The
//   agent calls the Dapr sidecar, and a Dapr component connects the sidecar to
//   the LLM provider").
// - llm-provider, conversation.openai: the Conversation component
//   (resources/llm-provider.yaml, metadata.name and spec.type), on the run from
//   the sidecar to OpenAI: the component is that connection.
// - OpenAI: the provider, an external system, its mark in blue.
// - local-secret-store: the secret store component
//   (resources/local-secret-store.yaml, type secretstores.local.file), the
//   skill's secret store shape (lockBox).
// - openai-api-key: the secret the component's secretKeyRef names, with
//   auth.secretStore: local-secret-store.
// - secrets.json: the file the secret store reads (secretsFile ../../secrets.json).
//
// Connections: llm-client -> sidecar ("prompt"); sidecar -> OpenAI through
// llm-provider; sidecar -> local-secret-store ("openai-api-key"); secrets.json
// joined to local-secret-store by a plain line (the store reads the file).
//
// Layout and departures from the skill, on purpose:
// - Two rows, so no row has more than three shapes: the call path on top, the
//   secret lookup under the sidecar.
// - The sidecar stands apart from the app (the pubsub-1-demo convention), so
//   the run between them can carry its word.
// - Canvas 490 wide for the 424 px lab column (not 16:9 at 1100+ units).
import { APP, C } from '../_engine/engine.mjs';
import { arrow, group, hex, hexHalfWidth, label, lockBox } from '../_engine/shapes.mjs';
import { icon, markHex } from '../_engine/icons.mjs';

const TEXT = 13;

const W = 490;
const M = 12;
const CLEAR = 2;
const WORD_DY = 14; // a label rides this far above (or below) its run

const APP_R = 56;
const APP_HW = hexHalfWidth(APP_R);
const SIDE_R = 0.75 * APP_R;
const SIDE_HW = hexHalfWidth(SIDE_R);
const MARK = 36; // the OpenAI mark, fitted by its ink
const LOCK = 44;
const DOC = 22;

const ROW1 = 74;
const ROW2 = ROW1 + 124;
const APP_X = 72; // so "DaprChatClient" under the app keeps the margin
const SIDE_X = 228;
const AI_X = W - M - 26;
const DOC_X = 380;
const H = Math.ceil(ROW2 + LOCK / 2 + 14 + 7 + M);

if (W / H < 1.33) throw new Error(`agents-1-conversation: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'A prompt goes through the Dapr sidecar to OpenAI',
  desc:
    'A green hexagon named llm-client, with DaprChatClient under it, has an arrow labelled prompt '
    + 'to a Dapr sidecar captioned Conversation API. From the sidecar an arrow labelled llm-provider '
    + 'and conversation.openai runs to the OpenAI mark. A second arrow, labelled openai-api-key, runs '
    + 'down from the sidecar to a secret store named local-secret-store, which is joined to a document '
    + 'named secrets.json.',

  build() {
    const appR = APP_X + APP_HW + CLEAR;
    const sideL = SIDE_X - SIDE_HW - CLEAR;
    const sideR = SIDE_X + SIDE_HW + CLEAR;
    const aiL = AI_X - MARK / 2 - CLEAR;
    const down0 = ROW1 + SIDE_R + CLEAR;
    const down1 = ROW2 - LOCK / 2 - CLEAR;
    return [group([
      arrow({ from: [appR, ROW1], to: [sideL, ROW1] }),
      label({ x: (appR + sideL) / 2, y: ROW1 - WORD_DY, text: 'prompt', size: TEXT }),
      arrow({ from: [sideR, ROW1], to: [aiL, ROW1] }),
      label({ x: (sideR + aiL) / 2, y: ROW1 - WORD_DY - 17, text: 'llm-provider', size: TEXT }),
      label({ x: (sideR + aiL) / 2, y: ROW1 - WORD_DY, text: 'conversation.openai', size: TEXT, mono: true }),

      arrow({ from: [SIDE_X, down0], to: [SIDE_X, down1] }),
      label({ x: SIDE_X + 12, y: (down0 + down1) / 2, text: 'openai-api-key', size: TEXT, anchor: 'start' }),
      arrow({ from: [DOC_X - DOC / 2 - CLEAR, ROW2], to: [SIDE_X + LOCK / 2 + CLEAR, ROW2], head: false }),

      hex({ x: APP_X, y: ROW1, r: APP_R, label: 'llm-client', size: TEXT, ...APP[0] }),
      label({ x: APP_X, y: ROW1 + APP_R + 16, text: 'DaprChatClient', size: TEXT, mono: true }),

      label({ x: SIDE_X, y: ROW1 - SIDE_R - 16, text: 'Conversation API', size: TEXT }),
      markHex({ x: SIDE_X, y: ROW1, r: SIDE_R, mark: 'logo-blue', stroke: C.blue }),

      icon({ name: 'openai', x: AI_X, y: ROW1, size: MARK, color: C.blue, fit: 'ink' }),
      label({ x: AI_X, y: ROW1 + MARK / 2 + 14, text: 'OpenAI', size: TEXT }),

      lockBox({ x: SIDE_X, y: ROW2, size: LOCK }),
      label({ x: SIDE_X, y: ROW2 + LOCK / 2 + 14, text: 'local-secret-store', size: TEXT }),
      icon({ name: 'fluent-document', x: DOC_X, y: ROW2, size: DOC, color: C.navy, fit: 'ink' }),
      label({ x: DOC_X, y: ROW2 + DOC / 2 + 14, text: 'secrets.json', size: TEXT }),
    ])];
  },
};
