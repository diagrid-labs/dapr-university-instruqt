// dapr-agents page 5 (a workflow of agents), section 2 "The code": the parent
// workflow calls each agent as a child workflow in the agent's own app.
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at dcb0733, folder
// agents/python/demo5-workflow-agents):
// - workflow, triage-agent, expert-agent: the three app IDs in dapr.yaml, the
//   lane captions (a flowLane is the band for an application).
// - support_workflow: @wfr.workflow(name="support_workflow") in
//   workflow/06_workflow_agents.py.
// - triage_agent, expert_agent: the agent names, DurableAgent(name=...) in
//   06_triage_agent.py and 06_expert_agent.py and the second argument of each
//   call_agent(...). Each runs as the child workflow
//   dapr.agents.<name>.workflow (section 5; tests/challenge.robot).
// - get_customer_info: the triage agent's one tool (tools=[get_customer_info]);
//   the expert agent has no tools.
//
// Connections: support_workflow -> triage_agent (step 1, call_agent with
// app_id="triage-agent"), then -> expert_agent (step 2, app_id="expert-agent"),
// each labelled child workflow. The order is the yield order in
// support_workflow; the triage answer is the expert's task (the page says so).
//
// Departures from the skill, on purpose:
// - The apps are lanes rather than hexagons: the workflow and the two agents
//   have to be named inside their apps, and three hexagons wide enough for
//   those names do not fit the column. The Dapr sidecars are left out: section
//   2 explains the call in terms of apps, not sidecars.
// - The triage lane's pill is on the left and the expert lane's on the right,
//   so each child-workflow leg comes down clear of its lane's pill.
// - Every label is TEXT (13). Canvas 490 wide for the 424 px lab column.
import { C } from '../_engine/engine.mjs';
import { box, CAPTION_INSET, captionPad, captionReach, elbowArrow, label, stepMark } from '../_engine/shapes.mjs';
import { icon } from '../_engine/icons.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';

const TEXT = 13;

const W = 490;
const M = 12;
const PAD = FLOW.PAD;
const REACH = captionReach();
const BOX_H = 46;
const PARENT_W = 160;
const CHILD_W = 140;
const GAP_LANE = 24; // between the two agent lanes
const GAP_ROW = 74; // between the workflow lane and the agent lanes

// Measured with measure-labels (weight 600 at 13), plus captionPad at each end.
const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));
const WORKFLOW_W = pillW(59);
const TRIAGE_W = pillW(79);
const EXPERT_W = pillW(83);

// The workflow lane, full width, with support_workflow in the middle.
const LA = { x: M, y: M + REACH, w: W - 2 * M, h: FLOW.LANE_ACTIVITY_H };
const PARENT = { x: W / 2, y: LA.y + (REACH + LA.h) / 2, w: PARENT_W, h: BOX_H };

// The two agent lanes, side by side.
const TOOL = 22; // the wrench mark
const TOOL_GAP = 16; // box bottom to the wrench's centre line, less half the mark
const LANE_W = (LA.w - GAP_LANE) / 2;
const LB_Y = LA.y + LA.h + GAP_ROW;
const CHILD_Y = LB_Y + PAD + BOX_H / 2 + 6;
const TOOL_Y = CHILD_Y + BOX_H / 2 + TOOL_GAP + TOOL / 2;
const LANE_H = TOOL_Y + TOOL / 2 + 18 - LB_Y;
const LB = { x: M, y: LB_Y, w: LANE_W, h: LANE_H };
const LC = { x: M + LANE_W + GAP_LANE, y: LB_Y, w: LANE_W, h: LANE_H };
const TRIAGE = { x: LB.x + LB.w / 2, y: CHILD_Y, w: CHILD_W, h: BOX_H };
const EXPERT = { x: LC.x + LC.w / 2, y: CHILD_Y, w: CHILD_W, h: BOX_H };
const H = LB_Y + LANE_H + M;

// The two legs: out of the bottom of support_workflow, along the gap between
// the rows, and down into each agent box on the side away from its lane's pill.
const OUT_DX = 40; // where each leg leaves support_workflow, off its centre
const IN_DX = 48; // where each leg enters its agent box, off the box's centre
const MID_Y = LA.y + LA.h + GAP_ROW / 2 - 10;
const LEG_L = TRIAGE.x + IN_DX;
const LEG_R = EXPERT.x - IN_DX;
const STEP_DX = 12 + 15; // a step disc's centre this far beside its leg
const WORD_GAP = 12; // a label one character clear of its leg

// The tool, wrench and name centred together under the triage box.
const TOOL_NAME_W = 117; // "get_customer_info", measured with measure-labels
const TOOL_X0 = TRIAGE.x - (TOOL + 6 + TOOL_NAME_W) / 2;

if (W / H < 1.33) throw new Error(`agents-5-children: ${W} x ${H} is narrower than 1.33`);

const STEP = { ...FLOW.step, size: TEXT };

export default {
  width: W,
  height: H,
  title: 'A workflow that calls two agents as child workflows',
  desc:
    'A lane named workflow holds a box support_workflow. Two arrows leave it, each labelled child '
    + 'workflow: step 1 goes down to a box triage_agent in a lane named triage-agent, with a wrench '
    + 'and the tool name get_customer_info under it, and step 2 goes down to a box expert_agent in a '
    + 'lane named expert-agent.',

  build() {
    const top = PARENT.y + BOX_H / 2 + 2;
    const childTop = CHILD_Y - BOX_H / 2 - 2;
    const wordY = (LB_Y + MID_Y) / 2 - 2;
    return [
      flowLane({ ...LA, caption: 'workflow', captionW: WORKFLOW_W }),
      flowLane({ ...LB, caption: 'triage-agent', captionW: TRIAGE_W }),
      flowLane({ ...LC, caption: 'expert-agent', captionW: EXPERT_W, captionX: LC.x + LC.w - CAPTION_INSET - EXPERT_W / 2 }),

      elbowArrow({ points: [[PARENT.x - OUT_DX, top], [PARENT.x - OUT_DX, MID_Y], [LEG_L, MID_Y], [LEG_L, childTop]] }),
      elbowArrow({ points: [[PARENT.x + OUT_DX, top], [PARENT.x + OUT_DX, MID_Y], [LEG_R, MID_Y], [LEG_R, childTop]] }),
      label({ x: LEG_L - WORD_GAP, y: wordY, text: 'child workflow', size: TEXT, anchor: 'end' }),
      label({ x: LEG_R + WORD_GAP, y: wordY, text: 'child workflow', size: TEXT, anchor: 'start' }),
      stepMark({ x: LEG_L + STEP_DX, y: wordY, step: 1 }),
      stepMark({ x: LEG_R - STEP_DX, y: wordY, step: 2 }),

      box({ ...PARENT, label: 'support_workflow', ...STEP }),
      box({ ...TRIAGE, label: 'triage_agent', ...STEP }),
      box({ ...EXPERT, label: 'expert_agent', ...STEP }),

      icon({ name: 'fluent-wrench', x: TOOL_X0 + TOOL / 2, y: TOOL_Y, size: TOOL, color: C.navy, fit: 'ink' }),
      label({ x: TOOL_X0 + TOOL + 6, y: TOOL_Y, text: 'get_customer_info', size: TEXT, anchor: 'start' }),
    ];
  },
};
