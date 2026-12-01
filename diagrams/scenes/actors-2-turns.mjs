// dapr-actors page 2 (loading frenzy), section 1 "Read, modify, write": why two
// loads at once lose an update without an actor, and not with one.
//
// Elements, with each name as it appears on the page:
// - load 1, load 2: two loads that run at the same time. The demo runs 100;
//   two are enough to show the lost update.
// - without an actor: both loads read the count before either writes, so both
//   read 0 and both write 1 (the page's direct mode, which ends at 1 or 2).
// - with an actor: Dapr runs one call at a time per actor ID (a turn), so the
//   two calls to hold-a wait in line (the page's actor mode, which ends at 100).
// - hold-a: the CargoHold actor the frenzy loads. Teal, like hold-a on page 1.
// - count = 1, count = 2: the count after the two loads. Gold, the data colour.
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label, the lane captions included, is TEXT (13), the column
// minimum. The result marks follow the house rule: the lost update is red with
// fluent-dismiss-circle, the right count navy with fluent-checkmark-circle.
import { C } from '../_engine/engine.mjs';
import { arrow, box, captionPad, captionReach, label } from '../_engine/shapes.mjs';
import { icon } from '../_engine/icons.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';
import { goldBox } from '../actors-parts.mjs';

const TEXT = 13;
const W = 490;
const M = 12;
const G = 2;
const GAP_LANE = 16;
const LANE_W = (W - 2 * M - GAP_LANE) / 2;
const REACH = captionReach();
const TOP = M + REACH;

const LOAD_W = 76;
const LOAD_H = 34;
const LOAD_DX = 56; // each load's centre left or right of the lane's centre
const MID_W = 184;
const MID_H = 46;
const COUNT_W = 130;
const COUNT_H = 34;
const ROW1 = TOP + FLOW.PAD + LOAD_H / 2;
const ROW2 = ROW1 + LOAD_H / 2 + 40 + MID_H / 2;
const ROW3 = ROW2 + MID_H / 2 + 40 + COUNT_H / 2;
const LANE_H = ROW3 + COUNT_H / 2 + FLOW.PAD - TOP;
const H = Math.ceil(TOP + LANE_H + M);

const MARK = 20;
const MARK_GAP = 8; // a result mark sits this far right of its count box

// Measured with measure-labels (weight 600 at 13), plus captionPad at each end.
const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));
const WITHOUT_W = pillW(106);
const WITH_W = pillW(83);

const laneX = (i) => M + i * (LANE_W + GAP_LANE);
const colX = (i) => laneX(i) + LANE_W / 2;

if (W / H < 1.33) throw new Error(`actors-2-turns: ${W} x ${H} is narrower than 1.33`);


export default {
  width: W,
  height: H,
  title: 'Two loads at once, without an actor and with one',
  desc:
    'Two lanes side by side. In the lane named without an actor, load 1 and load 2 each have an '
    + 'arrow straight down to a gold box count = 1; between the arrows it says both read 0, both '
    + 'write 1. A red cross marks the count: one load is lost. In the lane named with an actor, '
    + 'load 1 and load 2 each have an arrow down to a box hold-a, one turn at a time; between '
    + 'the arrows it says wait in line. An arrow runs from hold-a down to a gold box count = 2, '
    + 'marked with a check.',

  build() {
    const l = colX(0);
    const r = colX(1);
    const load = { ...FLOW.step, size: TEXT };
    const loads = (cx) => [
      box({ x: cx - LOAD_DX, y: ROW1, w: LOAD_W, h: LOAD_H, label: 'load 1', ...load }),
      box({ x: cx + LOAD_DX, y: ROW1, w: LOAD_W, h: LOAD_H, label: 'load 2', ...load }),
    ];
    const down = (x, y0, y1) => arrow({ from: [x, y0 + G], to: [x, y1 - G] });
    return [
      flowLane({ x: laneX(0), y: TOP, w: LANE_W, h: LANE_H, caption: 'without an actor', captionW: WITHOUT_W }),
      flowLane({ x: laneX(1), y: TOP, w: LANE_W, h: LANE_H, caption: 'with an actor', captionW: WITH_W }),

      // Without an actor: both loads write straight to the count.
      down(l - LOAD_DX, ROW1 + LOAD_H / 2, ROW3 - COUNT_H / 2),
      down(l + LOAD_DX, ROW1 + LOAD_H / 2, ROW3 - COUNT_H / 2),
      label({ x: l, y: ROW2, text: 'both read 0,\nboth write 1', size: TEXT }),
      loads(l),
      goldBox({ x: l, y: ROW3, w: COUNT_W, h: COUNT_H, label: 'count = 1' }),
      icon({ name: 'fluent-dismiss-circle', x: l + COUNT_W / 2 + MARK_GAP + MARK / 2, y: ROW3, size: MARK, color: C.red, fit: 'ink' }),

      // With an actor: the calls wait in line for hold-a.
      down(r - LOAD_DX, ROW1 + LOAD_H / 2, ROW2 - MID_H / 2),
      down(r + LOAD_DX, ROW1 + LOAD_H / 2, ROW2 - MID_H / 2),
      label({ x: r, y: (ROW1 + LOAD_H / 2 + ROW2 - MID_H / 2) / 2, text: 'wait in line', size: TEXT }),
      loads(r),
      box({ x: r, y: ROW2, w: MID_W, h: MID_H, label: 'hold-a\none turn at a time', ...load }),
      down(r, ROW2 + MID_H / 2, ROW3 - COUNT_H / 2),
      goldBox({ x: r, y: ROW3, w: COUNT_W, h: COUNT_H, label: 'count = 2' }),
      icon({ name: 'fluent-checkmark-circle', x: r + COUNT_W / 2 + MARK_GAP + MARK / 2, y: ROW3, size: MARK, color: C.navy, fit: 'ink' }),
    ];
  },
};
