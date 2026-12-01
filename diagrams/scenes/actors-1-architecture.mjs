// dapr-actors page 1 (actor identity and lifecycle), section 2 "The cargo hold actor":
// how a call reaches a CargoHold actor.
//
// Elements, with each name as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder actors/, demo 1):
// - operations: the app ID in every language's demo1 dapr.yaml.
// - proxy: the actor proxy the HTTP endpoints create, for example
//   proxies.Create<ICargoHold>(ActorId.Create(holdId), "CargoHold") in .NET and
//   ActorProxy.create("CargoHold", ActorId(hold_id), ...) in Python. It names the
//   actor type and the ID only.
// - CargoHold hold-a: the actor, an object of the CargoHold class in the app.
// - The Dapr sidecar of operations.
// - statestore: the Redis state store component (actorStateStore: "true").
//
// Connections: the proxy sends the call to the sidecar; the sidecar delivers it
// to hold-a in the app, activating hold-a first if it is not in memory; the
// sidecar keeps the actor state in statestore.
//
// Departures from the skill, on purpose:
// - The proxy and the actor run in the app's process, so they are drawn INSIDE
//   the operations hexagon (as workflow-101-1-architecture does), and the
//   sidecar is docked on the hexagon's right edge (actorApp() in
//   actors-parts.mjs) so the two calls run straight in and out of it.
// - The boxes are filled with the page ground (C.bg), so their body-ink names
//   read on the solid green in both themes; the two lines inside the green take
//   the app ink (C.appInk), which stands out on the green in both themes.
// - The two arrows carry no words: there is no room between the boxes and the
//   sidecar, and the page says what they do. The desc names them.
// - Canvas 490 wide for the 424 px lab column.
import { C } from '../_engine/engine.mjs';
import { arrow, box, cylinder, elbowArrow, group, hexHalfWidth, label, STORE_RATIO } from '../_engine/shapes.mjs';
import { icon } from '../_engine/icons.mjs';
import { actorApp, TEXT } from '../actors-parts.mjs';

const W = 490;
const M = 12;
const G = 2;
const APP_R = 130;
const H = 2 * APP_R + 2 * M + 6;
const APP_X = M + hexHalfWidth(APP_R) + 2;
const APP_Y = H / 2;

// The two boxes, left of centre so the loop through the sidecar fits between
// them and the sidecar. Their corners sit in the hexagon's straight part
// (|dy| <= APP_R / 2), 22 or more from its left edge.
const BOX_W = 120;
const BOX_H = 40;
const BOX_X = APP_X - 30;
const BOX_DY = 40; // each box's centre above or below the app's centre
const PROXY_Y = APP_Y - BOX_DY;
const ACTOR_Y = APP_Y + BOX_DY;
const NAME_DY = 95; // the app's name, above the proxy box

const app = actorApp({ x: APP_X, y: APP_Y, r: APP_R, nameDy: NAME_DY });
const SIDE_L = app.side.x - hexHalfWidth(app.side.r);
const SIDE_R_EDGE = app.side.x + hexHalfWidth(app.side.r);
const BOX_R = BOX_X + BOX_W / 2;
const LOOP_X = (BOX_R + SIDE_L) / 2; // the loop turns halfway between the boxes and the sidecar
const IN_DY = 10; // where the two lines meet the sidecar's left edge, above and below its centre

const STORE_W = 84;
const STORE_H = STORE_W / STORE_RATIO;
const STORE_X = W - M - 4 - STORE_W / 2;
const STORE = { x: STORE_X, y: APP_Y, w: STORE_W, h: STORE_H };
const MARK = 36;
const STORE_NAME_DY = 16;
const WORD_DY = 14;

if (W / H < 1.33) throw new Error(`actors-1-architecture: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'A call to an actor goes through the Dapr sidecar',
  desc:
    'A green hexagon named operations holds two boxes: proxy at the top and CargoHold hold-a below it. '
    + 'The Dapr sidecar overlaps the right edge of the hexagon. An arrow runs from proxy to the '
    + 'sidecar, and a second arrow runs from the sidecar back into the app to CargoHold hold-a: the '
    + 'sidecar delivers the call to the actor. An arrow labelled actor state runs from the sidecar to '
    + 'a gold data store with the Redis mark, named statestore.',

  build() {
    return [
      arrow({ from: [SIDE_R_EDGE, APP_Y], to: STORE }),
      label({ x: (SIDE_R_EDGE + STORE_X - STORE_W / 2) / 2, y: APP_Y - WORD_DY, text: 'actor state', size: TEXT }),

      app.app,
      box({ x: BOX_X, y: PROXY_Y, w: BOX_W, h: BOX_H, label: 'proxy', size: TEXT, fill: C.bg, solid: true }),
      box({ x: BOX_X, y: ACTOR_Y, w: BOX_W, h: BOX_H, label: 'CargoHold\nhold-a', size: TEXT, fill: C.bg, solid: true }),
      elbowArrow({
        points: [[BOX_R + G, PROXY_Y], [LOOP_X, PROXY_Y], [LOOP_X, APP_Y - IN_DY], [SIDE_L - G, APP_Y - IN_DY]],
        color: C.appInk,
      }),
      elbowArrow({
        points: [[SIDE_L - G, APP_Y + IN_DY], [LOOP_X, APP_Y + IN_DY], [LOOP_X, ACTOR_Y], [BOX_R + G, ACTOR_Y]],
        color: C.appInk,
      }),
      app.sidecar,

      group([
        cylinder({ x: STORE_X, y: APP_Y, w: STORE_W }),
        icon({ name: 'redis', x: STORE_X, y: APP_Y, size: MARK, color: C.appInk, fit: 'ink' }),
        label({ x: STORE_X, y: APP_Y + STORE_H / 2 + STORE_NAME_DY, text: 'statestore', size: TEXT }),
      ]),
    ];
  },
};
