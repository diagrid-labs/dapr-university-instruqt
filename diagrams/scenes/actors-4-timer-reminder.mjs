// dapr-actors page 4 (life support), section 1 "Timers and reminders": where each
// schedule lives and how it reaches the LifeSupport actor.
//
// Elements, with each name as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder actors/, demo 4):
// - operations: the app ID; LifeSupport deck-7: the actor the page starts.
// - The Dapr sidecar of operations. It calls the actor on the timer's
//   schedule (the page: "The sidecar calls the actor on the timer's schedule"),
//   and the sidecar's own timer list is what section 5 reads with
//   /v1.0/actors/LifeSupport/deck-7/timers.
// - AirCheck timer, every 5 s: the timer. Gold: scheduled work that waits.
//   It is held while the app runs, so it is drawn on the app's side.
// - Scheduler: the Dapr Scheduler service, where the ScrubberCycle reminder is
//   stored as a job; every 10 s it fires the reminder to the sidecar.
//
// Connections: AirCheck timer -> sidecar (every 5 s); Scheduler -> sidecar
// (ScrubberCycle, every 10 s); sidecar -> LifeSupport deck-7 (both calls).
//
// Departures from the skill, on purpose: the actor is drawn inside the app with
// the sidecar on the app's right edge (actorApp() in actors-parts.mjs); the box
// is filled with the page ground (C.bg) so its body-ink name reads on the green;
// the line inside the green takes the app ink (C.appInk). Canvas 490 wide for
// the 424 px lab column; every label is TEXT (13).
import { C } from '../_engine/engine.mjs';
import { arrow, box, elbowArrow, hexHalfWidth, label } from '../_engine/shapes.mjs';
import { serviceHex } from '../_engine/services.mjs';
import { actorApp, goldBox, TEXT } from '../actors-parts.mjs';

const W = 490;
const M = 12;
const G = 2;
const APP_R = 110;
const H = 264;
const APP_X = M + hexHalfWidth(APP_R) + 2;
const APP_Y = H / 2;

const BOX_W = 110;
const BOX_H = 46;
const BOX_X = APP_X - 25; // left of centre, so the call from the sidecar has room
const NAME_DY = 70;

const app = actorApp({ x: APP_X, y: APP_Y, r: APP_R, nameDy: NAME_DY });
const SIDE = app.side;
const SIDE_L = SIDE.x - hexHalfWidth(SIDE.r);

// The two sources, in a column on the right: the timer above the sidecar's
// line, the Scheduler below it. Each line turns into the sidecar's top or
// bottom node.
const RIGHT_X = W - M - 65;
const TIMER_W = 130;
const TIMER_H = 34;
const TIMER_Y = APP_Y - 77;
const SCHED_R = 34;
const SCHED_Y = APP_Y + 70;
const WORD_DY = 14;

if (W / H < 1.33) throw new Error(`actors-4-timer-reminder: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'A timer and a reminder both reach the actor through the sidecar',
  desc:
    'A green hexagon named operations holds a box LifeSupport deck-7. The Dapr sidecar overlaps the '
    + 'right edge of the hexagon, with an arrow from the sidecar to LifeSupport deck-7. On the right, a '
    + 'gold box AirCheck timer has an arrow labelled every 5 s into the top of the sidecar. Below it, '
    + 'the Dapr Scheduler has an arrow labelled ScrubberCycle every 10 s into the bottom of the sidecar: '
    + 'the reminder is stored in the Scheduler, outside the app.',

  build() {
    const timerL = RIGHT_X - TIMER_W / 2;
    const schedL = RIGHT_X - hexHalfWidth(SCHED_R);
    return [
      elbowArrow({ points: [[timerL - G, TIMER_Y], [SIDE.x, TIMER_Y], [SIDE.x, SIDE.y - SIDE.r - G]] }),
      label({ x: (SIDE.x + timerL) / 2, y: TIMER_Y - WORD_DY, text: 'every 5 s', size: TEXT }),
      elbowArrow({ points: [[schedL - G, SCHED_Y], [SIDE.x, SCHED_Y], [SIDE.x, SIDE.y + SIDE.r + G]] }),
      label({ x: (SIDE.x + schedL) / 2 + 8, y: SCHED_Y - WORD_DY - 8, text: 'ScrubberCycle\nevery 10 s', size: TEXT }),

      app.app,
      box({ x: BOX_X, y: APP_Y, w: BOX_W, h: BOX_H, label: 'LifeSupport\ndeck-7', size: TEXT, fill: C.bg, solid: true }),
      arrow({ from: [SIDE_L, APP_Y], to: { x: BOX_X, y: APP_Y, w: BOX_W, h: BOX_H }, color: C.appInk }),
      app.sidecar,

      goldBox({ x: RIGHT_X, y: TIMER_Y, w: TIMER_W, h: TIMER_H, label: 'AirCheck timer' }),
      serviceHex({ key: 'scheduler', x: RIGHT_X, y: SCHED_Y, r: SCHED_R, size: TEXT }),
    ];
  },
};
