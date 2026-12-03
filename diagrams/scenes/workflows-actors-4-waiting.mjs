// dapr-workflows-actors page 4 (waiting), section 1: one repair, two ways. The
// actor is a state machine you wire with reminders; the workflow waits in
// straight-line code.
//
// Elements, with each name and number as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder workflows-actors/, demo 4):
// - the actor way: the HullRepair actor, the old repair system. Its stages
//   CURING, AWAITING_INSPECTION and COMPLETED (with the result RESTORED or
//   ESCALATED), from the page's table. The reminder CureComplete (10 s) moves
//   CURING on; the inspection, or the reminder InspectionTimeout (300 s), moves
//   AWAITING_INSPECTION on. Stages are teal: the actor runs them.
// - the workflow way: HullRepairWorkflow. The durable timer of 10 s, the wait
//   for the external event InspectionPassed with its 300 s timeout (both gold,
//   FLOW.wait), and the restore activity (teal, FLOW.step).
// - Left out of both: the drone and the patch, which run first in both ways
//   (inside the actor's start turn, and as the workflow's first two
//   activities). They are the same on both sides, so they add nothing here.
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label, the lane captions included, is TEXT (13). The lanes are
// stacked, not side by side: AWAITING_INSPECTION and its reminder labels need
// the width. The actor lane turns down at AWAITING_INSPECTION to keep at most
// two shapes in a row with room for the CureComplete label between them.
import { arrow, box, label } from '../_engine/shapes.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';
import { checkAspect, G, LBL_DX, LBL_DY, M, pillW, REACH, TEXT, TOP, W } from '../workflows-actors-parts.mjs';

const LANE_W = W - 2 * M;
const GAP_LANE = 30; // between the two lanes, from the first's border to the second's
const STAGE_H = 46;

// The actor lane: CURING, then AWAITING_INSPECTION to its right, then
// COMPLETED under it. The row is centred in the lane.
const CURING_W = 90;
const AWAIT_W = 172;
const DONE_W = 190; // wider than AWAITING_INSPECTION for its two-line name
const GAP_X = 162; // holds the two-line CureComplete label above the arrow, 20 clear each side
const ROW_W = CURING_W + GAP_X + AWAIT_W;
const CURING_X = M + (LANE_W - ROW_W) / 2 + CURING_W / 2;
const AWAIT_X = CURING_X + CURING_W / 2 + GAP_X + AWAIT_W / 2;
const GAP_Y = 52; // holds the two-line label beside the run down
// The CureComplete label sits above its arrow, under the lane's pill, so the
// row starts one label block lower than FLOW.PAD alone would put it.
const A1 = TOP + FLOW.PAD + 30;
const A2 = A1 + STAGE_H + GAP_Y;
const LANE1_H = A2 + STAGE_H / 2 + FLOW.PAD - TOP;

// The workflow lane: three steps in one row, centred in what the pill leaves.
const WAIT_W = 150;
const STEP_W = 110;
const GAP_W = 40;
const LANE2 = TOP + LANE1_H + GAP_LANE;
const LANE2_H = REACH + STAGE_H + 2 * 16;
const B1 = LANE2 + (REACH + LANE2_H) / 2;
const ROW2_W = STEP_W + WAIT_W + STEP_W + 2 * GAP_W;
const TIMER_X = M + (LANE_W - ROW2_W) / 2 + STEP_W / 2;
const EVENT_X = TIMER_X + STEP_W / 2 + GAP_W + WAIT_W / 2;
const RESTORE_X = EVENT_X + WAIT_W / 2 + GAP_W + STEP_W / 2;
const H = Math.ceil(LANE2 + LANE2_H + M);

const ACTOR_W = pillW(229);
const WORKFLOW_W = pillW(202);

checkAspect('workflows-actors-4-waiting', H);

export default {
  width: W,
  height: H,
  title: 'The actor moves through stages on reminders, the workflow waits in code order',
  desc:
    'Two lanes, one above the other. In the lane named the actor way: stages and reminders, a box CURING has '
    + 'an arrow labelled reminder CureComplete, 10 s, to a box AWAITING_INSPECTION. From there an arrow '
    + 'labelled inspection, or reminder InspectionTimeout, 300 s, runs down to a box COMPLETED, RESTORED or '
    + 'ESCALATED. In the lane named the workflow way: code in order, three steps in a row: a gold timer, '
    + '10 s, a gold wait for InspectionPassed or a 300 s timeout, and the restore activity.',

  build() {
    const stage = (x, y, w, name) => box({ x, y, w, h: STAGE_H, label: name, ...FLOW.step, size: TEXT });
    const curingR = CURING_X + CURING_W / 2;
    const awaitL = AWAIT_X - AWAIT_W / 2;
    const right = (x0, x1, y) => arrow({ from: [x0 + G, y], to: [x1 - G, y] });
    return [
      flowLane({ x: M, y: TOP, w: LANE_W, h: LANE1_H, caption: 'the actor way: stages and reminders', captionW: ACTOR_W }),
      flowLane({ x: M, y: LANE2, w: LANE_W, h: LANE2_H, caption: 'the workflow way: code in order', captionW: WORKFLOW_W }),

      right(curingR, awaitL, A1),
      label({ x: (curingR + awaitL) / 2, y: A1 - LBL_DY - 8, text: 'reminder\nCureComplete, 10 s', size: TEXT }),
      arrow({ from: [AWAIT_X, A1 + STAGE_H / 2 + G], to: [AWAIT_X, A2 - STAGE_H / 2 - G] }),
      label({
        x: AWAIT_X - LBL_DX, y: (A1 + A2) / 2,
        text: 'inspection, or reminder\nInspectionTimeout, 300 s', size: TEXT, anchor: 'end',
      }),
      stage(CURING_X, A1, CURING_W, 'CURING'),
      stage(AWAIT_X, A1, AWAIT_W, 'AWAITING_INSPECTION'),
      stage(AWAIT_X, A2, DONE_W, 'COMPLETED\nRESTORED or ESCALATED'),

      right(TIMER_X + STEP_W / 2, EVENT_X - WAIT_W / 2, B1),
      right(EVENT_X + WAIT_W / 2, RESTORE_X - STEP_W / 2, B1),
      box({ x: TIMER_X, y: B1, w: STEP_W, h: STAGE_H, label: 'timer\n10 s', ...FLOW.wait, size: TEXT }),
      box({ x: EVENT_X, y: B1, w: WAIT_W, h: STAGE_H, label: 'InspectionPassed\nor 300 s timeout', ...FLOW.wait, size: TEXT }),
      box({ x: RESTORE_X, y: B1, w: STEP_W, h: STAGE_H, label: 'restore\nactivity', ...FLOW.step, size: TEXT }),
    ];
  },
};
