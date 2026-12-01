// Parts shared by the dapr-actors scenes.
//
// actorApp(): the operations app as a large solid green hexagon that holds its
// actors as boxes, with its Dapr sidecar docked on the hexagon's right edge at
// mid height. The actor scenes draw calls from the sidecar INTO the app (the
// sidecar delivers every actor call), so the sidecar sits on the right edge
// rather than at the lower right, where appSidecar() puts it: from there a
// horizontal line reaches the boxes inside. SIDE_IN is how far the sidecar's
// centre sits outside the app's edge: the two overlap by
// hexHalfWidth(SIDE_R) - SIDE_IN, and a line leaving the sidecar's top or bottom
// node runs SIDE_IN clear of the app's edge.
//
// The app's name sits inside the hexagon near the top, in the app ink, like
// workflow-101-1-architecture.
import { APP, C } from './_engine/engine.mjs';
import { box, group, hex, hexHalfWidth, label } from './_engine/shapes.mjs';
import { markHex } from './_engine/icons.mjs';

export const TEXT = 13;
export const SIDE_R = 36; // as in workflow-101-1-architecture: 0.75 of a 48 app
export const SIDE_IN = 12;

export function actorApp({ x, y, r, name = 'operations', nameDy }) {
  const side = { x: x + hexHalfWidth(r) + SIDE_IN, y, r: SIDE_R, hex: true };
  return {
    side,
    // Draw `app` first, then the boxes and lines inside it, then `sidecar`, so
    // the sidecar overlaps the app.
    app: [
      hex({ x, y, r, label: '', ...APP[0] }),
      label({ x, y: y - nameDy, text: name, size: TEXT, color: APP[0].ink }),
    ],
    sidecar: markHex({ x: side.x, y: side.y, r: SIDE_R, mark: 'logo-blue', stroke: C.blue }),
  };
}

// goldBox(): a solid gold box (data, or scheduled work that waits) with its
// name in the app ink. box() always sets its name in body ink, which is
// near-white in the dark theme and unreadable on the gold, so the name is a
// label of its own here, like the names on the solid gold stores.
export function goldBox({ x, y, w, h, label: name }) {
  return group([
    box({ x, y, w, h, stroke: C.appInk, fill: C.appGold, solid: true }),
    label({ x, y, text: name, size: TEXT, color: C.appInk }),
  ]);
}
