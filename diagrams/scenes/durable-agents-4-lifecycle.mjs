// durable-agents page 4 (operate an agent run): the states a run of the
// damage-control agent passes through and the operations that move it between
// them. A state picture, not a flow of steps, as dapr-workflow-101's management
// page draws it (workflow-101-6-lifecycle), which page 4 deliberately echoes.
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at f5af912, folder durable-agents/, the commit
// durable-agents/versions.hcl pins):
// - RUNNING, COMPLETED, TERMINATED: three of the eight statuses section 2 lists
//   (canceled, completed, failed, pending, running, stalled, suspended,
//   terminated) and the three this page actually produces: fault-3188 is
//   running when section 3 stops it, fault-4471 and the rerun are completed.
// - completes: the unarmed run of section 3 going all the way on its own, "15
//   to 20 seconds", which is also what lab 3's fault-4471 did.
// - terminate: `diagrid workflow terminate --id damage-control --instance-id
//   fault-3188` (section 3). "A terminated run has finished for good. It can't
//   be resumed ... What it keeps is its history."
// - RUNNING, a new execution: the rerun of section 4, `diagrid workflow rerun
//   ... --event-id <event-id> --new-workflow-id fault-3188-rerun`. "It takes a
//   new workflow ID, and you pick it: a rerun is a new execution, not a second
//   attempt at the old one. And it leaves fault-3188 exactly as it was."
// - purge: `diagrid workflow purge` (section 5), drawn only from the two
//   finished states. "A purge is refused on a run that hasn't finished. There is
//   no 'stop it and delete it' in one step: terminate first, then purge."
// - PURGED: not a status. After a purge the run is gone from the project, so it
//   is named after the operation and drawn DASHED, as workflow-101-6-lifecycle
//   draws its own PURGED. The line under it is section 5's cost: "The step graph
//   is not a view onto a running thing - it is drawn from the run's recorded
//   history, and that history is what you just deleted."
//
// Not drawn: canceled, failed, pending, stalled and suspended. The page names
// all eight in section 2's filter list, and nothing it asks the learner to do
// puts a run of the officer into one of those five. The one thing on the page
// that is ever pending is a readiness probe an app left behind, which is not a
// run of the agent at all. The refusal of a purge on an unfinished run is left
// to the text, as it is in workflow-101-6-lifecycle: there is no purge arrow out
// of either RUNNING box.
//
// Departures from the skill, on purpose:
// - Two boxes read RUNNING, which is what a rerun is: a second execution of the
//   same work in the same state. The second one carries "a new execution" on its
//   own line so the pair cannot be read as one run drawn twice.
// - Every label is TEXT (13), the column minimum; label() instead of note().
// - Canvas 476 wide for the 424 px lab column (not 16:9 at 1100+ units).
// Colours as in the flow scenes, and as in workflow-101-6-lifecycle: teal = the
// run is being carried by a worker, grey = finished. No red (it means a crash),
// and no gold, because nothing on this page is deliberately idle.
import { C } from '../_engine/engine.mjs';
import { arrow, box, elbowArrow, label, panel } from '../_engine/shapes.mjs';
import { FLOW } from '../_engine/flow.mjs';

const TEXT = 13;
const W = 476;
const M = 12;
const G = 2; // arrows stop this far from a shape's edge
const BW = 150;
const BH = 50; // two lines at TEXT in the rerun box, and one in the rest
const COL_L = M + BW / 2 + 12; // 99
const COL_R = W - M - BW / 2 - 12; // 377
const ROW1 = M + BH / 2 + 4; // 41
const ROW2 = ROW1 + 112; // 153: a 62 gap between box edges, room for the terminate elbow's run and its label
const ROW3 = ROW2 + 98; // 251: a 48 gap between box edges, room for the purge elbows to turn and carry their labels
const MID_X = (COL_L + COL_R) / 2;
const PURGED = { x: MID_X, y: ROW3, w: 120, h: BH };
const MID1 = ROW1 + 55; // the run from RUNNING to TERMINATED, just below the midpoint of the row gap
const TERM_OFF_L = 46; // the terminate elbow leaves 46 right of RUNNING's centre, clear of the completes arrow at its centre
const RERUN_OFF = 40; // the rerun arrow stands 40 right of TERMINATED's centre, clear of the terminate elbow's entry
const LBL_DY = 14; // a 13-unit label's centre sits 14 from its arrow: text clears the line
const SIDE_GAP = 8; // a label standing beside a vertical arrow sits 8 off it
const COST_DY = 20; // from PURGED's lower edge to the line that says what a purge costs

const RUN = { x: COL_L, y: ROW1, w: BW, h: BH };
const AGAIN = { x: COL_R, y: ROW1, w: BW, h: BH };
const DONE = { x: COL_L, y: ROW2, w: BW, h: BH };
const TERM = { x: COL_R, y: ROW2, w: BW, h: BH };

const H = Math.ceil(ROW3 + BH / 2 + COST_DY + 2 * TEXT * 1.2 + M);

const FINISHED = { stroke: C.caption, fill: C.navyFill, size: TEXT };

if (W / H < 1.33) throw new Error(`durable-agents-4-lifecycle: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'The states of an agent run and the operations between them',
  desc:
    'Five boxes. RUNNING sits at the top left. An arrow named completes runs down to COMPLETED, and '
    + 'an arrow named terminate runs down to TERMINATED. From TERMINATED an arrow named rerun runs up '
    + 'to a second box at the top right, RUNNING, a new execution: a rerun is a new run under a new '
    + 'ID and leaves the terminated one as it was. PURGED sits at the bottom, with an arrow named '
    + 'purge from COMPLETED and one from TERMINATED, and nothing from either RUNNING box: a run has '
    + 'to finish before it can be purged. PURGED is drawn with a dashed outline because the run no '
    + 'longer exists, and the line under it says that its history goes with it, and the step graph '
    + 'drawn from that history.',

  build() {
    const tx = COL_R - TERM_OFF_L; // where the terminate elbow enters TERMINATED
    const rx = COL_R + RERUN_OFF; // and where the rerun arrow leaves it, going up
    return [
      // completes
      arrow({ from: [COL_L, ROW1 + BH / 2 + G], to: [COL_L, ROW2 - BH / 2 - G] }),
      label({ x: COL_L - SIDE_GAP, y: (ROW1 + ROW2) / 2, text: 'completes', size: TEXT, anchor: 'end' }),

      // terminate, from RUNNING only: section 3 stops a run that is in flight
      elbowArrow({
        points: [[COL_L + TERM_OFF_L, ROW1 + BH / 2 + G], [COL_L + TERM_OFF_L, MID1], [tx, MID1], [tx, ROW2 - BH / 2 - G]],
      }),
      // just under the run, 16 from it
      label({ x: (COL_L + TERM_OFF_L + tx) / 2, y: MID1 + LBL_DY + 2, text: 'terminate', size: TEXT }),

      // rerun: up out of TERMINATED into a new execution of its own
      arrow({ from: [rx, ROW2 - BH / 2 - G], to: [rx, ROW1 + BH / 2 + G] }),
      // 10 down so it clears the terminate elbow's run at MID1
      label({ x: rx + SIDE_GAP, y: (ROW1 + ROW2) / 2 + 10, text: 'rerun', size: TEXT, anchor: 'start' }),

      // purge, only from the two finished states
      elbowArrow({ points: [[COL_L, ROW2 + BH / 2 + G], [COL_L, ROW3], [PURGED.x - PURGED.w / 2 - G, ROW3]] }),
      label({ x: (COL_L + PURGED.x - PURGED.w / 2) / 2 + 4, y: ROW3 - LBL_DY, text: 'purge', size: TEXT }),
      elbowArrow({ points: [[COL_R, ROW2 + BH / 2 + G], [COL_R, ROW3], [PURGED.x + PURGED.w / 2 + G, ROW3]] }),
      label({ x: (COL_R + PURGED.x + PURGED.w / 2) / 2 - 4, y: ROW3 - LBL_DY, text: 'purge', size: TEXT }),

      box({ ...RUN, label: 'RUNNING', ...FLOW.step, size: TEXT }),
      box({ ...AGAIN, label: 'RUNNING\na new execution', ...FLOW.step, size: TEXT }),
      box({ ...DONE, label: 'COMPLETED', ...FINISHED }),
      box({ ...TERM, label: 'TERMINATED', ...FINISHED }),
      // Dashed: after a purge the run is gone, so PURGED is not a status the
      // page can list or the Console can show.
      panel({ x: PURGED.x - PURGED.w / 2, y: PURGED.y - PURGED.h / 2, w: PURGED.w, h: PURGED.h, stroke: C.caption, r: 6 }),
      label({ x: PURGED.x, y: PURGED.y, text: 'PURGED', size: TEXT }),
      label({
        x: PURGED.x,
        y: PURGED.y + PURGED.h / 2 + COST_DY + TEXT * 0.6,
        text: 'its history goes with it,\nand the step graph drawn from it',
        size: TEXT,
        weight: 500,
        color: C.caption,
      }),
    ];
  },
};
