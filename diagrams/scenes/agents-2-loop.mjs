// dapr-agents page 2 (a durable agent with an HTTP endpoint), section 1 "What
// is a durable agent?": a task is a workflow, and the sidecar saves it.
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at dcb0733, folder agents/python/):
// - dapr.agents.WeatherAgent.workflow: the agent's workflow, the lane caption.
//   The name the status call returns in section 5 and the Dev Dashboard shows
//   in section 6 (DurableAgent(name="WeatherAgent") in
//   demo2-durable-agent-http/durable-agent/03_durable_agent_http.py).
// - POST /agent/run: the endpoint AgentRunner.serve exposes, the request that
//   starts the workflow (sections 1 and 4), under the start terminal.
// - call_llm, run_tool, call_llm: the activities of section 6, in that order;
//   tests/challenge.robot asserts the same history.
// - slow_weather_func: the tool (tools=[slow_weather_func], function_tools.py),
//   the second line of the run_tool step.
// - done: the end terminal (summarize and finalize_workflow write the output).
// - The Dapr sidecar of durable-agent.
// - agent-memory and agent-workflow: the two Redis state stores
//   (resources/agent-memory.yaml and agent-workflow.yaml, type state.redis),
//   memory=... store_name="agent-memory" and state=... store_name="agent-workflow".
//
// Connections: start -> call_llm -> run_tool -> call_llm -> done; the workflow
// -> the sidecar ("every step"); the sidecar -> agent-memory ("conversation")
// and -> agent-workflow ("workflow state"), the two kinds of state section 1
// names (memory is the conversation, workflow state the progress).
//
// Departures from the skill, on purpose:
// - The loop shows the four steps the page explains. record_initial_entry,
//   load_tools, save_tool_results, summarize and finalize_workflow are left
//   out: section 6 lists them and the Dev Dashboard shows them.
// - The flow turns down at run_tool and runs back left, so the chain fits in
//   two rows of a 490-wide canvas; the second call_llm sits under run_tool.
// - Every label is TEXT (13), the column minimum; step boxes are 136 x 46 so
//   "slow_weather_func" fits on the run_tool box.
// - Canvas 490 wide for the 424 px lab column (not 16:9 at 1100+ units).
import { C } from '../_engine/engine.mjs';
import { arrow, box, captionPad, captionReach, cylinder, group, hexHalfWidth, label, node, STORE_RATIO } from '../_engine/shapes.mjs';
import { icon, markHex } from '../_engine/icons.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';

const TEXT = 13; // every label in the scene

const W = 490;
const M = 12; // canvas margin
const SIDE_PAD = 20; // the lane's inset round its contents, sideways
const PAD = FLOW.PAD; // and at the top, under the pill
const NODE_R = FLOW.NODE_R;
const BOX_W = 136;
const BOX_H = 46;
const GAP_X = 36; // between call_llm and run_tool
const GAP_Y = 44; // between the two rows

const REACH = captionReach();
const LANE = { x: M, y: M + REACH, w: W - 2 * M };
const COL1 = LANE.x + SIDE_PAD + NODE_R;
const COL3 = LANE.x + LANE.w - SIDE_PAD - BOX_W / 2;
const COL2 = COL3 - BOX_W - GAP_X;
const ROW_A = LANE.y + PAD + NODE_R; // the terminal is taller than a box
const ROW_B = ROW_A + BOX_H + GAP_Y;
LANE.h = ROW_B + NODE_R + SIDE_PAD - LANE.y;
const LANE_BOTTOM = LANE.y + LANE.h;

// Measured with measure-labels (weight 600 at 13), plus captionPad at each end.
const CAPTION_W = Math.ceil(233 + 2 * captionPad(TEXT));

const START = { x: COL1, y: ROW_A, r: NODE_R };
const CALL1 = { x: COL2, y: ROW_A, w: BOX_W, h: BOX_H };
const TOOL = { x: COL3, y: ROW_A, w: BOX_W, h: BOX_H };
const CALL2 = { x: COL3, y: ROW_B, w: BOX_W, h: BOX_H };
const END = { x: COL2, y: ROW_B, r: NODE_R };
const STEP = { ...FLOW.step, size: TEXT };

// The sidecar under the lane, centred, with a store on each side of it.
const SIDE_R = 36; // as in workflow-101-1-architecture
const SIDE_HW = hexHalfWidth(SIDE_R);
const DROP = 30; // lane bottom to the sidecar's top point
const SIDE = { x: W / 2, y: LANE_BOTTOM + DROP + SIDE_R, r: SIDE_R, hex: true };
const STORE_W = 84;
const STORE_H = STORE_W / STORE_RATIO;
const MARK = 36;
const NAME_DY = 16; // a store's name this far below it
const WORD_DY = 14; // a label rides this far above its run
// The stores sit in from the margins by half their (wider) names.
const MEM_X = M + 52;
const WF_X = W - M - 56;
const H = Math.ceil(SIDE.y + STORE_H / 2 + NAME_DY + 5 + M);

if (W / H < 1.33) throw new Error(`agents-2-loop: ${W} x ${H} is narrower than 1.33`);

const store = (x, name) => group([
  cylinder({ x, y: SIDE.y, w: STORE_W }),
  icon({ name: 'redis', x, y: SIDE.y, size: MARK, color: C.appInk, fit: 'ink' }),
  label({ x, y: SIDE.y + STORE_H / 2 + NAME_DY, text: name, size: TEXT }),
]);

export default {
  width: W,
  height: H,
  title: 'A durable agent task is a workflow',
  desc:
    'A lane named dapr.agents.WeatherAgent.workflow. A green start circle, labelled POST /agent/run, '
    + 'has an arrow to call_llm, then to run_tool with slow_weather_func, then down to a second '
    + 'call_llm and back left to an orange circle named done. An arrow labelled every step runs from '
    + 'the lane down to the Dapr sidecar. From the sidecar, an arrow labelled conversation runs left '
    + 'to a Redis store named agent-memory, and an arrow labelled workflow state runs right to a '
    + 'Redis store named agent-workflow.',

  build() {
    const runL = SIDE.x - SIDE_HW - 2;
    const runR = SIDE.x + SIDE_HW + 2;
    const memR = MEM_X + STORE_W / 2 + 2;
    const wfL = WF_X - STORE_W / 2 - 2;
    const dropTop = LANE_BOTTOM + 2;
    const dropBottom = SIDE.y - SIDE_R - 2;
    return [
      flowLane({ ...LANE, caption: 'dapr.agents.WeatherAgent.workflow', captionW: CAPTION_W }),

      arrow({ from: START, to: CALL1 }),
      arrow({ from: CALL1, to: TOOL }),
      arrow({ from: TOOL, to: CALL2 }),
      arrow({ from: CALL2, to: END }),

      node({ ...START, label: 'start', ...FLOW.start, size: TEXT }),
      label({ x: COL1, y: ROW_A + NODE_R + 24, text: 'POST\n/agent/run', size: TEXT, mono: true }),
      box({ ...CALL1, label: 'call_llm', ...STEP }),
      box({ ...TOOL, label: 'run_tool\nslow_weather_func', ...STEP }),
      box({ ...CALL2, label: 'call_llm', ...STEP }),
      node({ ...END, label: 'done', ...FLOW.end, size: TEXT }),

      arrow({ from: [SIDE.x, dropTop], to: [SIDE.x, dropBottom] }),
      label({ x: SIDE.x + 12, y: (dropTop + dropBottom) / 2, text: 'every step', size: TEXT, anchor: 'start' }),

      arrow({ from: [runL, SIDE.y], to: [memR, SIDE.y] }),
      label({ x: (runL + memR) / 2, y: SIDE.y - WORD_DY, text: 'conversation', size: TEXT }),
      arrow({ from: [runR, SIDE.y], to: [wfL, SIDE.y] }),
      label({ x: (runR + wfL) / 2, y: SIDE.y - WORD_DY, text: 'workflow state', size: TEXT }),

      markHex({ x: SIDE.x, y: SIDE.y, r: SIDE_R, mark: 'logo-blue', stroke: C.blue }),
      store(MEM_X, 'agent-memory'),
      store(WF_X, 'agent-workflow'),
    ];
  },
};
