// dapr-agents page 2 (a durable agent with an HTTP endpoint), section 7
// "Interrupt the agent": what the restarted agent does with each step of the
// interrupted task.
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at dcb0733, folder agents/python/,
// demo2-durable-agent-http):
// - call_llm, run_tool, call_llm: the activities of section 6, the same three
//   steps as agents-2-loop. tests/challenge.robot asserts the history
//   (record_initial_entry, load_tools, call_llm, run_tool, save_tool_results,
//   call_llm, summarize, finalize_workflow) and, after the restart, two
//   call_llm steps in one run.
// - stopped: section 7 has the learner press Ctrl+C as soon as
//   "Function name: slow_weather_func" appears, while the tool is running.
// - from history (the first call_llm): "the first LLM call was not repeated".
// - runs again (run_tool): "Only the interrupted tool call ran again".
// - first run (the second call_llm and done): the LLM turns the tool result
//   into the answer after the restart, "one call_llm before run_tool, and one
//   after".
// - restart: the start terminal, `dapr run -f .` again in section 7; the agent
//   picks up the interrupted instance without a new request.
//
// Connections: restart -> call_llm -> run_tool -> call_llm -> done.
//
// The three states are told apart by their lane captions, not by colour alone;
// the stored step is also drawn in grey (C.caption on the navy tint), as in
// workflow-101-1-replay, which this scene follows.
//
// Departures from the skill, on purpose:
// - Only the steps the page talks about are drawn; the "done" terminal stands
//   for save_tool_results, summarize and finalize_workflow, which also run for
//   the first time.
// - Every label is TEXT (13); step boxes are 110 x 40 (three fit across).
// - Canvas 458 wide for the 424 px lab column (not 16:9 at 1100+ units).
import { C } from '../_engine/engine.mjs';
import { arrow, box, CAPTION_INSET, captionPad, captionReach, elbowArrow, label, node } from '../_engine/shapes.mjs';
import { icon } from '../_engine/icons.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';

const TEXT = 13;

const M = 12;
const BOX_W = 110;
const BOX_H = 40;
const PAD = FLOW.PAD;
const NODE_R = FLOW.NODE_R;
const GAP_START = 26; // the restart terminal to the first lane
const GAP_LANE = 24; // between the two lanes of the top row
const GAP_ROW = 44; // between the two rows of lanes

const LANE_H = 120; // room for the stop mark between a pill and its box
const REACH = captionReach();
const BOX_DY = (REACH + LANE_H) / 2;
const TOP = M + REACH;

// Measured with measure-labels (weight 600 at 13), plus captionPad at each end.
const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));
const HISTORY_W = pillW(77);
const AGAIN_W = pillW(66);
const FIRST_W = pillW(50);

const ROW1_Y = TOP + BOX_DY;
const START = { x: M + NODE_R, y: ROW1_Y, r: NODE_R };
const L1 = { x: START.x + NODE_R + GAP_START, y: TOP, w: 2 * PAD + BOX_W, h: LANE_H };
const L2 = { x: L1.x + L1.w + GAP_LANE, y: TOP, w: 2 * PAD + BOX_W, h: LANE_H };
const W = L2.x + L2.w + M;
const S1 = { x: L1.x + PAD + BOX_W / 2, y: ROW1_Y, w: BOX_W, h: BOX_H };
const S2 = { x: L2.x + PAD + BOX_W / 2, y: ROW1_Y, w: BOX_W, h: BOX_H };

// Bottom row: one lane under both top lanes, the second call_llm under the
// first and the end terminal under run_tool.
const L3 = { x: L1.x, y: TOP + LANE_H + GAP_ROW, w: L2.x + L2.w - L1.x, h: LANE_H };
const ROW2_Y = L3.y + BOX_DY;
const S3 = { x: S1.x, y: ROW2_Y, w: BOX_W, h: BOX_H };
const END = { x: S2.x, y: ROW2_Y, r: NODE_R };
const H = L3.y + L3.h + M;
const GAP_MID = TOP + LANE_H + GAP_ROW / 2;

// The stop mark: a red flash and the word, centred together over run_tool.
const FLASH = 18;
const STOP_TEXT_W = 51; // "stopped", measured with measure-labels
const STOP_GAP = 5;
const STOP_Y = TOP + (REACH + (BOX_DY - BOX_H / 2)) / 2;
const STOP_X0 = S2.x - (FLASH + STOP_GAP + STOP_TEXT_W) / 2;

const HISTORY = { stroke: C.caption, fill: C.navyFill, size: TEXT };
const RUNS = { ...FLOW.step, size: TEXT };

if (W / H < 1.33) throw new Error(`agents-2-resume: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'What the restarted agent does with each step',
  desc:
    'A green start circle named restart has an arrow to call_llm, drawn grey in a lane named from '
    + 'history. An arrow runs on to run_tool, in a lane named runs again, marked with a red flash and '
    + 'the word stopped. An arrow drops to the second row, to a second call_llm and an orange circle '
    + 'named done, in a lane named first run.',

  build() {
    return [
      flowLane({ ...L1, caption: 'from history', captionW: HISTORY_W }),
      flowLane({ ...L2, caption: 'runs again', captionW: AGAIN_W }),
      // The pill sits on the right: the leg from run_tool comes down over the
      // second call_llm, on the left.
      flowLane({ ...L3, caption: 'first run', captionW: FIRST_W, captionX: L3.x + L3.w - CAPTION_INSET - FIRST_W / 2 }),

      arrow({ from: START, to: S1 }),
      arrow({ from: S1, to: S2 }),
      elbowArrow({
        points: [[S2.x, S2.y + BOX_H / 2 + 2], [S2.x, GAP_MID], [S3.x, GAP_MID], [S3.x, S3.y - BOX_H / 2 - 2]],
      }),
      arrow({ from: S3, to: END }),

      node({ ...START, label: 'restart', ...FLOW.start, size: TEXT }),
      box({ ...S1, label: 'call_llm', ...HISTORY }),
      box({ ...S2, label: 'run_tool', ...RUNS }),
      box({ ...S3, label: 'call_llm', ...RUNS }),
      node({ ...END, label: 'done', ...FLOW.end, size: TEXT }),

      icon({ name: 'fluent-flash', x: STOP_X0 + FLASH / 2, y: STOP_Y, size: FLASH, color: C.red, fit: 'ink' }),
      label({ x: STOP_X0 + FLASH + STOP_GAP, y: STOP_Y, text: 'stopped', size: TEXT, anchor: 'start' }),
    ];
  },
};
