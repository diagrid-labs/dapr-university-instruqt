// durable-agents page 1 (durable execution for AI agents), section 1's NOTE:
// "Diagrid never runs your agent code. Your app runs where you run it (in this
// sandbox, on your laptop, in your cluster) and talks to Diagrid over its APIs.
// That's what `diagrid dev run` does in the next lab: it starts the app here and
// connects it to your project." The one thing to read off this picture is which
// side the learner's code is on.
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at f5af912, folder durable-agents/, the commit
// durable-agents/versions.hcl pins):
// - damage-control: the agent, `diagrid agent create damage-control` in section 5
//   and AGENT_NAME = "damage-control" in every framework's app.py. It is also the
//   app ID the learner's app connects as, which is why the hexagon carries it.
// - app.py: the file the agent runs from,
//   <framework>/demo1-damage-control/damage-control/app.py (page 2, section 2).
//   It is the hexagon's code line because the code on disk is exactly what page 1
//   says stays on the learner's side.
// - "Where you run it": the NOTE's own words, shortened to a caption. The three
//   places it lists (this sandbox, your laptop, your cluster) are in the desc,
//   not on the drawing: the line is wider than the region that would hold it.
// - "Diagrid": the project of section 4, "the boundary everything in this track
//   lives inside", which "holds the managed workflow store that makes your agent
//   durable". The region is dashed because it is a boundary, not a machine.
// - workflow history: what that store holds. Section 1: "Diagrid records the
//   result of each one as it finishes", and "Every run is kept step by step, with
//   its inputs and outputs". It is the record page 2's step graph is drawn from
//   and the one page 4 purges.
// - diagrid dev run: section 1's NOTE and page 2 section 3, the command that
//   starts the app here and connects it to the project.
//
// Connections: one run between the app and the store, with a head at each end,
// because the app records each finished step and reads the recorded ones back
// when a run carries on "from the last recorded step" (section 1).
//
// Departures from the skill, on purpose:
// - Two shapes and one run. Nothing else on page 1 is a thing with a place: the
//   Console, the agent resource and the free plan are all text. Drawing a Dapr
//   sidecar hexagon for "Diagrid" would be inventing a component the page never
//   names, and logo-blue already means the Dapr sidecar in this repo's scenes.
// - fluent-flowchart in the store is the run's recorded history, which is what
//   the Console draws the step graph from. The store is Diagrid's managed one, so
//   it carries no vendor mark (the other tracks' stores carry Redis).
// - The app's radius is set by its own name: "damage-control" at TEXT needs a
//   hexagon wider than the skill's 42.5 to 60.
// - The app and the store sit on one row so the single run between them is
//   straight. The store's name hangs below the store, so the right region's group
//   sits a little below its middle rather than centred in it; over a run this
//   short, alignment beats centring.
// - Every label is TEXT (13), the column minimum.
// - Canvas 464 wide for the 424 px lab column (not 16:9 at 1100+ units).
import { C, APP } from '../_engine/engine.mjs';
import { captionPad, captionReach, cylinder, elbowArrow, group, hex, hexHalfWidth, label, region, STORE_RATIO } from '../_engine/shapes.mjs';
import { icon } from '../_engine/icons.mjs';

const TEXT = 13; // every label in the scene

const M = 12; // canvas margin
const SIDE = 20; // a region's inset round its contents
const REACH = captionReach(); // how far the caption pill hangs inside the border
const TOP_PAD = 16; // from the pill's lower edge to the contents
const BOT_PAD = 18;

// The app: a solid green hexagon whose radius is what its own name needs.
// "damage-control" is 101 wide at TEXT (measured), so the hexagon's half width
// (0.866 r, here 74.5) has to clear 51 plus a character each side.
const APP_R = 86;
const APP_HW = hexHalfWidth(APP_R);

// The store: Diagrid's managed workflow store, named underneath.
const STORE_W = 130;
const STORE_H = STORE_W / STORE_RATIO;
// The store's mark. 40, not the 48 it was first drawn at. The mark is centred in
// the store, and the top rim's lower arc dips to 24.3 above that centre, so a
// centred mark has 48.6 of height to live in. At 48 the glyph's ink is 48 tall
// and its top node sat on the arc; shapes that merely touch read as an error.
const MARK = 40;
const NAME_DY = 16; // a name sits this far below its shape

const LEFT_W = 2 * APP_HW + 2 * SIDE;
const RIGHT_W = STORE_W + 2 * SIDE;
// The gap is set by the label the run carries, not by the shapes: at 55 wide
// (measured) it needs a character of daylight to each region's border, which a
// shorter gap takes away. The run comes out 117 long, over the skill's 110, and
// that is the trade.
const GAP = 81;
const W = Math.ceil(2 * M + LEFT_W + GAP + RIGHT_W);

const REG_Y = M + REACH;
const REG_H = REACH + TOP_PAD + 2 * APP_R + BOT_PAD;
const ROW_Y = REG_Y + REACH + TOP_PAD + APP_R; // the app's centre, and the store's
const H = Math.ceil(REG_Y + REG_H + M);

const LEFT = { x: M, y: REG_Y, w: LEFT_W, h: REG_H };
const RIGHT = { x: M + LEFT_W + GAP, y: REG_Y, w: RIGHT_W, h: REG_H };
const APP_X = LEFT.x + LEFT.w / 2;
const STORE_X = RIGHT.x + RIGHT.w / 2;

// Measured with measure-labels (weight 600 at 13), plus captionPad at each end.
const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));
const LEFT_CAPTION_W = pillW(104);
const RIGHT_CAPTION_W = pillW(46);

// The run between them: from the app's right node to the store's left edge.
const RUN_X0 = APP_X + APP_HW + 2;
const RUN_X1 = STORE_X - STORE_W / 2 - 2;
const WORD_DY = 30; // a two-line label rides this far above its run

if (W / H < 1.33) throw new Error(`durable-agents-1-architecture: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'Where your agent runs and where its history is kept',
  desc:
    'Two dashed areas side by side. The left one is named Where you run it, which is this sandbox, '
    + 'your laptop or your cluster. It holds a green hexagon named damage-control, with app.py under '
    + 'the name. '
    + 'The right one is named Diagrid and holds a gold data store named workflow history. One line '
    + 'runs between the hexagon and the store with an arrow head at each end, labelled diagrid dev '
    + 'run. Your agent code is on the left, outside Diagrid; the record of its runs is on the right.',

  build() {
    return [
      region({
        ...LEFT, caption: 'Where you run it', captionW: LEFT_CAPTION_W, captionSize: TEXT,
      }),
      region({
        ...RIGHT, caption: 'Diagrid', captionW: RIGHT_CAPTION_W, captionSize: TEXT,
      }),

      // A head at each end: the app records every finished step, and reads the
      // recorded ones back when a run carries on from where it stopped.
      elbowArrow({ points: [[RUN_X0, ROW_Y], [RUN_X1, ROW_Y]], heads: 'both' }),
      label({ x: (RUN_X0 + RUN_X1) / 2, y: ROW_Y - WORD_DY, text: 'diagrid\ndev run', size: TEXT, mono: true }),

      hex({ x: APP_X, y: ROW_Y, r: APP_R, label: 'damage-control', size: TEXT, sub: 'app.py', subSize: TEXT, ...APP[0] }),

      group([
        cylinder({ x: STORE_X, y: ROW_Y, w: STORE_W }),
        icon({ name: 'fluent-flowchart', x: STORE_X, y: ROW_Y, size: MARK, color: C.appInk, fit: 'ink' }),
        label({ x: STORE_X, y: ROW_Y + STORE_H / 2 + NAME_DY, text: 'workflow history', size: TEXT }),
      ]),
    ];
  },
};
