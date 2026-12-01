// dapr-actors page 3 (quartermaster), section 1 "The quartermaster": one transfer,
// an actor calling two other actors.
//
// Elements, with each name as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder actors/, demo 3):
// - POST /transfers: the endpoint that calls Transfer on the quartermaster.
// - Quartermaster meridian: the actor type Quartermaster with the ID meridian.
// - transfers: 1: the quartermaster's own state, the count of transfers that
//   succeeded, which GET /quartermaster reads. Gold, the data colour.
// - CargoHold hold-a, CargoHold hold-b: the two holds.
// - 1: RemoveCrates, 2: AddCrates: the quartermaster's two calls, in order,
//   each through a proxy, each a turn on the hold it calls.
//
// Connections: POST /transfers -> Quartermaster; Quartermaster -> transfers;
// Quartermaster -> hold-a (1: RemoveCrates) and -> hold-b (2: AddCrates), on one
// trunk that forks.
//
// Not drawn: the refusal (RemoveCrates returns ok: false with
// INSUFFICIENT_CRATES and the endpoint answers 409); the page explains it.
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label is TEXT (13), the column minimum. The actors are teal
// boxes, as on the other actor pages; the endpoint is a navy-tinted box with its
// path in the code font.
import { C } from '../_engine/engine.mjs';
import { arrow, box, elbowArrow, label } from '../_engine/shapes.mjs';
import { FLOW } from '../_engine/flow.mjs';
import { goldBox } from '../actors-parts.mjs';

const TEXT = 13;
const W = 490;
const M = 12;
const G = 2;
const MID_X = W / 2;

const ACTOR_H = 46;
const QM_W = 128;
const EP_W = 136;
const EP_H = 34;
const EP_X = M + EP_W / 2;
const STATE_W = 104;
const STATE_H = 34;
const STATE_X = W - M - STATE_W / 2;
const HOLD_W = 120;
const HOLD_DX = 150; // each hold's centre left or right of the quartermaster's
const WORD_DY = 14;

const ROW1 = M + ACTOR_H / 2 + 4;
const FORK_Y = ROW1 + ACTOR_H / 2 + 52;
const ROW2 = FORK_Y + 40 + ACTOR_H / 2;
const H = Math.ceil(ROW2 + ACTOR_H / 2 + 4 + M);

if (W / H < 1.33) throw new Error(`actors-3-transfer: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'The quartermaster moves crates by calling two holds',
  desc:
    'A box POST /transfers has an arrow to the actor Quartermaster meridian, which has an arrow '
    + 'labelled counts to a gold box transfers: 1. From the quartermaster one line runs down and forks: '
    + 'the left branch, labelled 1: RemoveCrates, ends at the actor CargoHold hold-a, and the right '
    + 'branch, labelled 2: AddCrates, ends at the actor CargoHold hold-b.',

  build() {
    const actor = { ...FLOW.step, size: TEXT };
    const left = MID_X - HOLD_DX;
    const right = MID_X + HOLD_DX;
    const holdTop = ROW2 - ACTOR_H / 2 - G;
    const qmL = MID_X - QM_W / 2;
    const qmR = MID_X + QM_W / 2;
    const stateL = STATE_X - STATE_W / 2;
    return [
      arrow({ from: [EP_X + EP_W / 2 + G, ROW1], to: [qmL - G, ROW1] }),
      arrow({ from: [qmR + G, ROW1], to: [stateL - G, ROW1] }),
      label({ x: (qmR + stateL) / 2, y: ROW1 - WORD_DY, text: 'counts', size: TEXT }),

      // One trunk down from the quartermaster, forking to the two holds.
      elbowArrow({ points: [[MID_X, ROW1 + ACTOR_H / 2 + G], [MID_X, FORK_Y], [left, FORK_Y], [left, holdTop]] }),
      elbowArrow({ points: [[MID_X, FORK_Y], [right, FORK_Y], [right, holdTop]] }),
      label({ x: (left + MID_X) / 2, y: FORK_Y - WORD_DY, text: '1: RemoveCrates', size: TEXT }),
      label({ x: (right + MID_X) / 2, y: FORK_Y - WORD_DY, text: '2: AddCrates', size: TEXT }),

      box({ x: EP_X, y: ROW1, w: EP_W, h: EP_H, stroke: C.navy, fill: C.navyFill }),
      label({ x: EP_X, y: ROW1, text: 'POST /transfers', size: TEXT, mono: true }),
      box({ x: MID_X, y: ROW1, w: QM_W, h: ACTOR_H, label: 'Quartermaster\nmeridian', ...actor }),
      goldBox({ x: STATE_X, y: ROW1, w: STATE_W, h: STATE_H, label: 'transfers: 1' }),
      box({ x: left, y: ROW2, w: HOLD_W, h: ACTOR_H, label: 'CargoHold\nhold-a', ...actor }),
      box({ x: right, y: ROW2, w: HOLD_W, h: ACTOR_H, label: 'CargoHold\nhold-b', ...actor }),
    ];
  },
};
