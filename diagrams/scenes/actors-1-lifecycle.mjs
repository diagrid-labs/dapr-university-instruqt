// dapr-actors page 1 (actor identity and lifecycle), section 1 "What is an actor?":
// the life of one virtual actor, hold-a, as the page and the Dev Dashboard show it.
//
// Elements, with each name as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder actors/, demo 1):
// - hold-a, not in memory: no object for hold-a in the operations app. Drawn
//   dashed, like PURGED in workflow-101-6-lifecycle: it is not a real thing.
// - hold-a, in memory: Dapr activated it, and it is in the app's memory.
//   Teal, the house colour for something that runs.
// - activate on a call: a call to an actor that is not in memory activates it
//   (sections 4 and 6 of the page).
// - deactivate after 15 s: the demo's idle timeout (ActorIdleTimeout = 15 s in
//   .NET, actor_idle_timeout in Python, setActorIdleTimeout in Java,
//   actorIdleTimeout in TypeScript).
// - statestore: the Redis state store component (actorStateStore: "true"),
//   which keeps `crates` whether hold-a is in memory or not. "crates: 8" is the
//   value the page reaches in section 4.
//
// Connections: the two states with activate and deactivate between them, and
// hold-a in memory reading and saving crates in statestore.
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label is TEXT (13), the column minimum. The lower left quarter
// stays empty: statestore sits under the middle, where it belongs to both states.
import { C } from '../_engine/engine.mjs';
import { arrow, box, cylinder, elbowArrow, group, label, panel, STORE_RATIO } from '../_engine/shapes.mjs';
import { icon } from '../_engine/icons.mjs';
import { FLOW } from '../_engine/flow.mjs';

const TEXT = 13;
const W = 490;
const M = 12;
const G = 2; // arrows stop this far from a shape's edge
const BW = 124;
const BH = 52;
const COL_L = M + BW / 2; // 74
const COL_R = W - M - BW / 2; // 416
const MID_X = (COL_L + COL_R) / 2; // 245
const PAIR_DY = 8; // the two arrows sit 8 above and below the box centre line
const LBL_DY = 14; // a label's centre sits 14 from its arrow
const ROW1 = M + PAIR_DY + LBL_DY + 10 + BH / 2; // room above for the top label

const STORE_W = 84;
const STORE_H = STORE_W / STORE_RATIO;
const STORE_X = MID_X;
const STORE_Y = ROW1 + BH / 2 + 56 + STORE_H / 2;
const MARK = 30;
const NAME_DY = 14;
const LINE = 17; // name to the line under it
const H = Math.ceil(STORE_Y + STORE_H / 2 + NAME_DY + LINE + 8 + M);

if (W / H < 1.33) throw new Error(`actors-1-lifecycle: ${W} x ${H} is narrower than 1.33`);

const OUT = { x: COL_L, y: ROW1, w: BW, h: BH };
const IN = { x: COL_R, y: ROW1, w: BW, h: BH };

export default {
  width: W,
  height: H,
  title: 'A virtual actor is activated on a call and deactivated when idle',
  desc:
    'Two boxes. On the left, drawn dashed, hold-a not in memory. On the right, hold-a in memory. '
    + 'An arrow labelled activate on a call runs from left to right, and an arrow labelled '
    + 'deactivate after 15 s runs back. Under the middle is a gold data store with the Redis mark, '
    + 'named statestore, holding crates: 8. An arrow labelled reads and saves crates runs from '
    + 'hold-a in memory to statestore. The state stays in statestore in both states.',

  build() {
    const inL = IN.x - BW / 2;
    const outR = OUT.x + BW / 2;
    const storeR = STORE_X + STORE_W / 2;
    return [
      arrow({ from: [outR + G, ROW1 - PAIR_DY], to: [inL - G, ROW1 - PAIR_DY] }),
      label({ x: MID_X, y: ROW1 - PAIR_DY - LBL_DY, text: 'activate on a call', size: TEXT }),
      arrow({ from: [inL - G, ROW1 + PAIR_DY], to: [outR + G, ROW1 + PAIR_DY] }),
      label({ x: MID_X, y: ROW1 + PAIR_DY + LBL_DY, text: 'deactivate after 15 s', size: TEXT }),

      elbowArrow({ points: [[COL_R, ROW1 + BH / 2 + G], [COL_R, STORE_Y], [storeR + G, STORE_Y]] }),
      label({ x: (COL_R + storeR) / 2, y: STORE_Y - LBL_DY - 8, text: 'reads and\nsaves crates', size: TEXT }),

      // Dashed: hold-a is not an object anywhere while it is not in memory.
      panel({ x: OUT.x - BW / 2, y: OUT.y - BH / 2, w: BW, h: BH, stroke: C.caption, r: 6 }),
      label({ x: OUT.x, y: OUT.y, text: 'hold-a\nnot in memory', size: TEXT }),
      box({ ...IN, label: 'hold-a\nin memory', ...FLOW.step }),

      group([
        cylinder({ x: STORE_X, y: STORE_Y, w: STORE_W }),
        icon({ name: 'redis', x: STORE_X, y: STORE_Y, size: MARK, color: C.appInk, fit: 'ink' }),
        label({ x: STORE_X, y: STORE_Y + STORE_H / 2 + NAME_DY, text: 'statestore', size: TEXT }),
        label({ x: STORE_X, y: STORE_Y + STORE_H / 2 + NAME_DY + LINE, text: 'crates: 8', size: TEXT, color: C.blue }),
      ]),
    ];
  },
};
