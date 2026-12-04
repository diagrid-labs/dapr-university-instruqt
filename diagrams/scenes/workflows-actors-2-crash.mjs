// dapr-workflows-actors page 2 (crash halfway), sections 3 and 4: the same
// firmware rollout, crashed while node-a2 installs, ends two ways.
//
// Elements, with each name and value as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder workflows-actors/, demo 2):
// - the actor way: SensorHub hub-a, the old rollout tool. After the crash and
//   the restart, GET /hubs/hub-a reads node-a1 2.4, node-a2 2.3, node-a3 2.3:
//   "nothing remembers that a rollout was running, and nothing will finish it".
// - the workflow way: rollout-001, FirmwareRolloutWorkflow. After the restart it
//   carries on with node-a2 and node-a3 and ends COMPLETED: all three read 2.4.
// - node-a1 to node-a3: the three HullSensor actors, in rollout order. A node
//   on the new firmware is gold; a node still on 2.3 takes the input box's navy
//   tint, so the version is told apart by the number and the colour.
// - Arrows: the rollout order. In the actor lane the step to node-a3 never
//   happens, so it is red and dashed with fluent-dismiss-circle beside it.
// - The line under each row says what happened after the restart. Only the
//   blocked step carries a mark; a second cross on the line would say it twice.
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label, the lane captions included, is TEXT (13). The lanes are
// stacked, not side by side, so each keeps its three nodes in one row.
import { C } from '../_engine/engine.mjs';
import { arrow, label } from '../_engine/shapes.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';
import { icon } from '../_engine/icons.mjs';
import {
  checkAspect, G, goldBox, inputBox, M, pillW, TEXT, TOP, W,
} from '../workflows-actors-parts.mjs';

const LANE_W = W - 2 * M;
const GAP_LANE = 30; // between the two lanes, from the first's border to the second's
const BOX_W = 96;
const BOX_H = 46;
const GAP_X = 64; // between two nodes, edge to edge
const ROW_W = 3 * BOX_W + 2 * GAP_X;
const X0 = M + (LANE_W - ROW_W) / 2 + BOX_W / 2;
const colX = (i) => X0 + i * (BOX_W + GAP_X);
const STATUS_DY = BOX_H / 2 + 24; // the result line under the row
const LANE_H = FLOW.PAD + BOX_H + 24 + 10 + 14; // the result line, its half height and the pad
const rowY = (top) => top + FLOW.PAD + BOX_H / 2;
const LANE2 = TOP + LANE_H + GAP_LANE;
const H = Math.ceil(LANE2 + LANE_H + M);

const ACTOR_W = pillW(204);
const WORKFLOW_W = pillW(187);

checkAspect('workflows-actors-2-crash', H);

function node(i, y, version) {
  const name = `node-a${i + 1}\n${version}`;
  return version === '2.4'
    ? goldBox({ x: colX(i), y, w: BOX_W, h: BOX_H, label: name })
    : inputBox({ x: colX(i), y, w: BOX_W, h: BOX_H, label: name });
}

const result = (y, text) => label({ x: W / 2, y, text, size: TEXT });

export default {
  width: W,
  height: H,
  title: 'A crash halfway leaves the actor rollout mixed, the workflow rollout resumes and finishes',
  desc:
    'Two lanes, one above the other. In the lane named the actor way: SensorHub hub-a, three nodes in a '
    + 'row: node-a1 on 2.4, node-a2 on 2.3 and node-a3 on 2.3. An arrow runs from node-a1 to node-a2; the '
    + 'arrow from node-a2 to node-a3 is red and dashed with a cross: after the crash, nothing resumes. In the '
    + 'lane named the workflow way: rollout-001, the same three nodes all read 2.4, with arrows from each '
    + 'to the next: after the restart, it resumes and ends COMPLETED.',

  build() {
    const y1 = rowY(TOP);
    const y2 = rowY(LANE2);
    const link = (i, y, extra = {}) =>
      arrow({ from: [colX(i) + BOX_W / 2 + G, y], to: [colX(i + 1) - BOX_W / 2 - G, y], ...extra });
    const gapMid = (colX(1) + colX(2)) / 2;
    return [
      flowLane({ x: M, y: TOP, w: LANE_W, h: LANE_H, caption: 'the actor way: SensorHub hub-a', captionW: ACTOR_W }),
      flowLane({ x: M, y: LANE2, w: LANE_W, h: LANE_H, caption: 'the workflow way: rollout-001', captionW: WORKFLOW_W }),

      link(0, y1),
      link(1, y1, { color: C.red, dash: true }),
      // Beside the blocked step, not on it.
      icon({ name: 'fluent-dismiss-circle', x: gapMid, y: y1 - 18, size: 16, color: C.red, fit: 'ink' }),
      node(0, y1, '2.4'),
      node(1, y1, '2.3'),
      node(2, y1, '2.3'),
      result(y1 + STATUS_DY, 'after the restart, nothing resumes'),

      link(0, y2),
      link(1, y2),
      node(0, y2, '2.4'),
      node(1, y2, '2.4'),
      node(2, y2, '2.4'),
      result(y2 + STATUS_DY, 'after the restart, it resumes: COMPLETED'),
    ];
  },
};
