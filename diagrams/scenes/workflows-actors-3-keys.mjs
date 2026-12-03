// dapr-workflows-actors page 3 (the telemetry firehose), sections 3 and 4: the
// keys 100 readings leave in Redis, the actor way and the workflow way.
//
// Elements, with each name and number as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder workflows-actors/, demo 3):
// - 100 readings: POST /sensors/node-a1/burst, mode=actor and mode=workflow.
//   An input the learner sends, so the navy input box.
// - HullSensor node-a1: each reading is a RecordReading call on the actor;
//   "each call overwrote the same two values", so the actor keeps 2 keys,
//   lastReading and readings.
// - 100 workflows: each reading starts a RecordReadingWorkflow; each one keeps
//   8 keys (6 history events, metadata and customStatus), 800 for the burst.
// - 2 keys, 800 keys: the counts the page's redis-cli commands print. Gold, data.
//   The blue line under each says which keys they are.
//
// No durations: the page compares keys, never speed.
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label, the lane captions included, is TEXT (13).
import { C } from '../_engine/engine.mjs';
import { arrow, box, label } from '../_engine/shapes.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';
import { checkAspect, G, goldBox, inputBox, LBL_DX, M, pillW, sideBySide, TEXT, TOP, W } from '../workflows-actors-parts.mjs';

const { laneW, laneX, colX } = sideBySide();
const BOX_H = 36;
const GAP = 36; // between two rows, edge to edge
const RES_W = 130;
const RES_H = 40;
const LINE = 17; // between the two lines of a blue description
const DESC_DY = RES_H / 2 + 14;

const R1 = TOP + FLOW.PAD + BOX_H / 2;
const R2 = R1 + BOX_H + GAP;
const R3 = R2 + BOX_H / 2 + GAP + RES_H / 2;
const LANE_H = R3 + DESC_DY + LINE + 8 + 12 - TOP;
const H = Math.ceil(TOP + LANE_H + M);

const ACTOR_W = pillW(86);
const WORKFLOW_W = pillW(112);

checkAspect('workflows-actors-3-keys', H);

export default {
  width: W,
  height: H,
  title: '100 readings leave 2 keys in the actor and 800 keys as workflows',
  desc:
    'Two lanes side by side. In the lane named the actor way, a box 100 readings has an arrow to a box '
    + 'HullSensor node-a1, and an arrow labelled overwrites runs from it to a gold box 2 keys: lastReading '
    + 'and readings. In the lane named the workflow way, a box 100 readings has an arrow to a box 100 '
    + 'workflows, and an arrow labelled 8 keys each runs from it to a gold box 800 keys: history events, '
    + 'metadata and customStatus.',

  build() {
    const l = colX(0);
    const r = colX(1);
    const down = (x, y0, y1) => arrow({ from: [x, y0 + G], to: [x, y1 - G] });
    const runLabel = (x, text) =>
      label({ x: x + LBL_DX, y: (R2 + BOX_H / 2 + R3 - RES_H / 2) / 2, text, size: TEXT, anchor: 'start' });
    return [
      flowLane({ x: laneX(0), y: TOP, w: laneW, h: LANE_H, caption: 'the actor way', captionW: ACTOR_W }),
      flowLane({ x: laneX(1), y: TOP, w: laneW, h: LANE_H, caption: 'the workflow way', captionW: WORKFLOW_W }),

      down(l, R1 + BOX_H / 2, R2 - BOX_H / 2),
      down(l, R2 + BOX_H / 2, R3 - RES_H / 2),
      runLabel(l, 'overwrites'),
      inputBox({ x: l, y: R1, w: 130, h: BOX_H, label: '100 readings' }),
      box({ x: l, y: R2, w: 170, h: BOX_H, label: 'HullSensor node-a1', ...FLOW.step, size: TEXT }),
      goldBox({ x: l, y: R3, w: RES_W, h: RES_H, label: '2 keys' }),
      label({ x: l, y: R3 + DESC_DY, text: 'lastReading, readings', size: TEXT, color: C.blue }),

      down(r, R1 + BOX_H / 2, R2 - BOX_H / 2),
      down(r, R2 + BOX_H / 2, R3 - RES_H / 2),
      runLabel(r, '8 keys each'),
      inputBox({ x: r, y: R1, w: 130, h: BOX_H, label: '100 readings' }),
      box({ x: r, y: R2, w: 150, h: BOX_H, label: '100 workflows', ...FLOW.step, size: TEXT }),
      goldBox({ x: r, y: R3, w: RES_W, h: RES_H, label: '800 keys' }),
      label({ x: r, y: R3 + DESC_DY + LINE / 2, text: 'history events,\nmetadata, customStatus', size: TEXT, color: C.blue }),
    ];
  },
};
