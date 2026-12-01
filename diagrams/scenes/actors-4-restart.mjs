// dapr-actors page 4 (life support), section 5 "Restart the app": what survives a
// restart of operations.
//
// Elements, with each name as it appears on the page:
// - Lanes: before the restart, after the restart.
// - AirCheck timer: before the restart, it fires every 5 s (gold, scheduled work
//   that waits). After it, the page says Timers is empty: "The timer lived in
//   the old process, and nothing brought it back". Drawn dashed, like PURGED in
//   workflow-101-6-lifecycle: it no longer exists.
// - ScrubberCycle reminder: before and after (gold). The page: "Reminders still
//   lists ScrubberCycle. It lived in the Scheduler."
// - Scheduler: the Dapr Scheduler service under the lanes. "stored": the
//   reminder is a job in the Scheduler before the restart; "fires": after the
//   restart the Scheduler fires it, and Dapr activates deck-7 to receive it.
//
// Connections: ScrubberCycle (before) -> Scheduler, labelled stored;
// Scheduler -> ScrubberCycle (after), labelled fires. Mirrors
// workflow-aspire-4-resume (saved / replay through dapr_redis).
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label, the lane captions included, is TEXT (13).
import { C } from '../_engine/engine.mjs';
import { box, captionPad, captionReach, elbowArrow, hexHalfWidth, label, panel } from '../_engine/shapes.mjs';
import { serviceHex } from '../_engine/services.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';
import { goldBox } from '../actors-parts.mjs';

const TEXT = 13;
const W = 490;
const M = 12;
const G = 2;
const GAP_LANE = 40;
const LANE_W = (W - 2 * M - GAP_LANE) / 2;
const REACH = captionReach();
const TOP = M + REACH;
const BOX_W = 156;
const BOX_H = 46;
const ROW1 = TOP + FLOW.PAD + BOX_H / 2;
const ROW2 = ROW1 + BOX_H + 22;
const LANE_H = ROW2 + BOX_H / 2 + FLOW.PAD - TOP;
const SCHED_R = 34;
const SCHED_Y = TOP + LANE_H + 26 + SCHED_R;
const SCHED_NAME = SCHED_R * 1.4; // serviceHex() sets the name this far under the centre
const H = Math.ceil(SCHED_Y + SCHED_NAME + 8 + M);
const WORD_DY = 14;

// Measured with measure-labels (weight 600 at 13), plus captionPad at each end.
const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));
const BEFORE_W = pillW(118);
const AFTER_W = pillW(108);

const laneX = (i) => M + i * (LANE_W + GAP_LANE);
const colX = (i) => laneX(i) + LANE_W / 2;

if (W / H < 1.33) throw new Error(`actors-4-restart: ${W} x ${H} is narrower than 1.33`);


export default {
  width: W,
  height: H,
  title: 'After a restart the reminder fires again and the timer is gone',
  desc:
    'Two lanes side by side. In the lane named before the restart, two gold boxes: AirCheck timer '
    + 'and ScrubberCycle reminder. In the lane named after the restart, AirCheck timer is drawn '
    + 'dashed with the word gone, and ScrubberCycle reminder is a gold box again. Below the lanes '
    + 'is the Dapr Scheduler. An arrow labelled stored runs from the first ScrubberCycle reminder '
    + 'down to the Scheduler, and an arrow labelled fires runs from the Scheduler up to the second.',

  build() {
    const l = colX(0);
    const r = colX(1);
    const hw = hexHalfWidth(SCHED_R);
    const cx = W / 2;
    return [
      flowLane({ x: laneX(0), y: TOP, w: LANE_W, h: LANE_H, caption: 'before the restart', captionW: BEFORE_W }),
      flowLane({ x: laneX(1), y: TOP, w: LANE_W, h: LANE_H, caption: 'after the restart', captionW: AFTER_W }),

      elbowArrow({ points: [[l, ROW2 + BOX_H / 2 + G], [l, SCHED_Y], [cx - hw - G, SCHED_Y]] }),
      label({ x: (l + cx - hw) / 2, y: SCHED_Y - WORD_DY, text: 'stored', size: TEXT }),
      elbowArrow({ points: [[cx + hw + G, SCHED_Y], [r, SCHED_Y], [r, ROW2 + BOX_H / 2 + G]] }),
      label({ x: (cx + hw + r) / 2, y: SCHED_Y - WORD_DY, text: 'fires', size: TEXT }),

      goldBox({ x: l, y: ROW1, w: BOX_W, h: BOX_H, label: 'AirCheck timer' }),
      goldBox({ x: l, y: ROW2, w: BOX_W, h: BOX_H, label: 'ScrubberCycle\nreminder' }),
      // Dashed: after the restart the timer does not exist.
      panel({ x: r - BOX_W / 2, y: ROW1 - BOX_H / 2, w: BOX_W, h: BOX_H, stroke: C.caption, r: 6 }),
      label({ x: r, y: ROW1, text: 'AirCheck timer\ngone', size: TEXT }),
      goldBox({ x: r, y: ROW2, w: BOX_W, h: BOX_H, label: 'ScrubberCycle\nreminder' }),

      serviceHex({ key: 'scheduler', x: cx, y: SCHED_Y, r: SCHED_R, size: TEXT }),
    ];
  },
};
