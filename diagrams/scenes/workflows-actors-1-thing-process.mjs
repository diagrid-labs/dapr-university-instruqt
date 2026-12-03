// dapr-workflows-actors page 1 (a thing and a process), section 1: an actor is
// a thing that keeps its current value, a workflow is a process that runs its
// steps to an end and keeps the history.
//
// Elements, with each name and value as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder workflows-actors/, demo 1):
// - a thing: actor / a process: workflow: the page's own words, "an actor is a
//   thing, a workflow is a process".
// - 3 readings: the three POST /sensors/node-a1/readings calls of section 3
//   (41.5, 41.0 and 42.0). An input the learner sends, so the navy input box.
// - HullSensor node-a1: the actor. "overwrites": "Each call overwrote the last
//   reading. The actor keeps only its current value."
// - lastReading: 42, readings: 3: the actor's state after section 3. Gold, data.
// - CheckPowerActivity, CheckSignalActivity, CheckCalibrationActivity: the
//   three steps of DiagnoseSensorWorkflow, one after the other.
// - COMPLETED, 12 history events: diag-001 after section 4, whose Event history
//   lists 12 events. Gold, data.
// - current value / history: the one-word summary under each result, in blue
//   (a second reading of the box above it).
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label, the lane captions included, is TEXT (13). The left lane
// leaves its third row empty so the two results sit on one line.
import { C } from '../_engine/engine.mjs';
import { arrow, box, label } from '../_engine/shapes.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';
import { checkAspect, G, goldBox, inputBox, LBL_DX, M, pillW, sideBySide, TEXT, TOP, W } from '../workflows-actors-parts.mjs';

const { laneW, laneX, colX } = sideBySide();
const STEP_W = 196;
const STEP_H = 36;
const GAP = 30; // between two rows, edge to edge
const RES_W = 170;
const RES_H = 46;
const LINE = 17; // between the two lines of a blue description
const DESC_DY = RES_H / 2 + 14; // the blue word under a result

const R1 = TOP + FLOW.PAD + STEP_H / 2;
const R2 = R1 + STEP_H + GAP;
const R3 = R2 + STEP_H + GAP;
const R4 = R3 + STEP_H / 2 + GAP + RES_H / 2;
const LANE_H = R4 + DESC_DY + LINE + 8 + 12 - TOP;
const H = Math.ceil(TOP + LANE_H + M);

const THING_W = pillW(83);
const PROCESS_W = pillW(128);

checkAspect('workflows-actors-1-thing-process', H);

export default {
  width: W,
  height: H,
  title: 'An actor keeps its current value, a workflow runs to an end and keeps its history',
  desc:
    'Two lanes side by side. In the lane named a thing: actor, a box 3 readings has an arrow to a box '
    + 'HullSensor node-a1, and an arrow labelled overwrites runs from it to a gold box lastReading: 42, '
    + 'readings: 3, with the words current value under it. In the lane named a process: workflow, '
    + 'CheckPowerActivity, CheckSignalActivity and CheckCalibrationActivity follow each other, and the '
    + 'last one leads to a gold box COMPLETED, 12 history events, with the word history under it.',

  build() {
    const l = colX(0);
    const r = colX(1);
    const down = (x, y0, y1) => arrow({ from: [x, y0 + G], to: [x, y1 - G] });
    const step = (y, name) => box({ x: r, y, w: STEP_W, h: STEP_H, label: name, ...FLOW.step, size: TEXT });
    return [
      flowLane({ x: laneX(0), y: TOP, w: laneW, h: LANE_H, caption: 'a thing: actor', captionW: THING_W }),
      flowLane({ x: laneX(1), y: TOP, w: laneW, h: LANE_H, caption: 'a process: workflow', captionW: PROCESS_W }),

      // The thing: every reading lands on the same two values.
      down(l, R1 + STEP_H / 2, R2 - STEP_H / 2),
      down(l, R2 + STEP_H / 2, R4 - RES_H / 2),
      label({ x: l + LBL_DX, y: (R2 + STEP_H / 2 + R4 - RES_H / 2) / 2, text: 'overwrites', size: TEXT, anchor: 'start' }),
      inputBox({ x: l, y: R1, w: 120, h: STEP_H, label: '3 readings' }),
      box({ x: l, y: R2, w: 170, h: STEP_H, label: 'HullSensor node-a1', ...FLOW.step, size: TEXT }),
      goldBox({ x: l, y: R4, w: RES_W, h: RES_H, label: 'lastReading: 42\nreadings: 3' }),
      label({ x: l, y: R4 + DESC_DY, text: 'current value', size: TEXT, color: C.blue }),

      // The process: three steps in order, then it ends.
      down(r, R1 + STEP_H / 2, R2 - STEP_H / 2),
      down(r, R2 + STEP_H / 2, R3 - STEP_H / 2),
      down(r, R3 + STEP_H / 2, R4 - RES_H / 2),
      step(R1, 'CheckPowerActivity'),
      step(R2, 'CheckSignalActivity'),
      step(R3, 'CheckCalibrationActivity'),
      goldBox({ x: r, y: R4, w: RES_W, h: RES_H, label: 'COMPLETED\n12 history events' }),
      label({ x: r, y: R4 + DESC_DY + LINE / 2, text: 'DiagnoseSensorWorkflow\nhistory', size: TEXT, color: C.blue }),
    ];
  },
};
