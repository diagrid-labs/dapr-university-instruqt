// dapr-workflows-actors page 5 (better together), section 1: the sensor calls
// for help, the workflow runs the repair, and the workflow hands the sensor
// back.
//
// Elements, with each name as it appears on the page and in the demo
// (diagrid-labs/university-labs, folder workflows-actors/, demo 5):
// - sensor-grid, engineering: the two app IDs, as dashed regions with the name
//   on the border.
// - HullSensor node-a2: the actor that takes every reading. A hot reading (over
//   80.0, while active) makes it call engineering's POST /repairs.
// - service invocation: how the actor starts the repair, through its sidecar.
//   Drawn as one line between the apps; the sidecars are left out.
// - HullRepairWorkflow: the repair workflow from page 4.
// - RestoreSensorActivity: its last activity, which calls CompleteRepair on the
//   HullSensor actor and sets mode back to active. The call comes from the
//   activity, never from the workflow code, so the line leaves the activity.
//
// Connections: HullSensor node-a2 -> HullRepairWorkflow (service invocation);
// HullRepairWorkflow -> RestoreSensorActivity; RestoreSensorActivity ->
// HullSensor node-a2 (CompleteRepair), on an elbow under the sensor-grid region.
//
// Departures from the skill, on purpose: canvas 490 wide for the 424 px lab
// column; every label, the region captions included, is TEXT (13). The apps are
// regions rather than app hexagons with sidecars: the loop between the actor
// and the activity is the point, and hexagons would leave no room for it in
// the column. The lower left quarter holds only the return line and its label.
import { arrow, box, elbowArrow, label, region } from '../_engine/shapes.mjs';
import { FLOW } from '../_engine/flow.mjs';
import { checkAspect, G, LBL_DY, M, pillW, TEXT, TOP, W } from '../workflows-actors-parts.mjs';

const PAD_X = 16; // a region's inset round its boxes, sideways
const SENSOR = { w: 120, h: 46 };
const WF = { w: 172, h: 40 };
const ACT = { w: 172, h: 40 };
const SR = { x: M, y: TOP, w: SENSOR.w + 2 * PAD_X };
const ER = { w: ACT.w + 2 * PAD_X };
ER.x = W - M - ER.w;
ER.y = TOP;

const R1 = TOP + FLOW.PAD + SENSOR.h / 2;
const R2 = R1 + SENSOR.h / 2 + 44 + ACT.h / 2;
SR.h = R1 + SENSOR.h / 2 + 16 - TOP;
ER.h = R2 + ACT.h / 2 + 16 - TOP;
const SENSOR_X = SR.x + SR.w / 2;
const ENG_X = ER.x + ER.w / 2;
const RETURN_DY = LBL_DY + 10; // the two-line label's centre under the return line
const H = Math.ceil(Math.max(TOP + ER.h, R2 + RETURN_DY + 18) + M);

const SENSOR_GRID_W = pillW(74);
const ENGINEERING_W = pillW(76);

checkAspect('workflows-actors-5-loop', H);

export default {
  width: W,
  height: H,
  title: 'The sensor starts the repair workflow, and the workflow hands the sensor back',
  desc:
    'Two dashed regions. In sensor-grid, a box HullSensor node-a2. In engineering, a box '
    + 'HullRepairWorkflow above a box RestoreSensorActivity, with an arrow from the workflow down to the '
    + 'activity. An arrow labelled service invocation runs from HullSensor node-a2 across to '
    + 'HullRepairWorkflow. From RestoreSensorActivity, an arrow labelled activity calls CompleteRepair runs '
    + 'back left and up into HullSensor node-a2, closing the loop.',

  build() {
    const sensorR = SENSOR_X + SENSOR.w / 2;
    const wfL = ENG_X - WF.w / 2;
    const actL = ENG_X - ACT.w / 2;
    return [
      region({ ...SR, caption: 'sensor-grid', captionW: SENSOR_GRID_W, captionSize: TEXT }),
      region({ ...ER, caption: 'engineering', captionW: ENGINEERING_W, captionSize: TEXT }),

      arrow({ from: [sensorR + G, R1], to: [wfL - G, R1] }),
      label({ x: (SR.x + SR.w + ER.x) / 2, y: R1 - LBL_DY - 8, text: 'service\ninvocation', size: TEXT }),
      arrow({ from: [ENG_X, R1 + WF.h / 2 + G], to: [ENG_X, R2 - ACT.h / 2 - G] }),
      elbowArrow({ points: [[actL - G, R2], [SENSOR_X, R2], [SENSOR_X, R1 + SENSOR.h / 2 + G]] }),
      label({ x: (SENSOR_X + actL) / 2, y: R2 + RETURN_DY, text: 'activity calls\nCompleteRepair', size: TEXT }),

      box({ x: SENSOR_X, y: R1, ...SENSOR, label: 'HullSensor\nnode-a2', ...FLOW.step, size: TEXT }),
      box({ x: ENG_X, y: R1, ...WF, label: 'HullRepairWorkflow', ...FLOW.step, size: TEXT }),
      box({ x: ENG_X, y: R2, ...ACT, label: 'RestoreSensorActivity', ...FLOW.step, size: TEXT }),
    ];
  },
};
