// durable-agents page 2 (run the agent on Diagrid), sections 2 and 5: the same
// officer, the same three tools, and a different step graph in each framework.
// Section 2: "what counts as one durable step" differs; section 5: "The three
// frameworks do not draw the same graph, and that's the point of having run your
// own."
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at f5af912, folder durable-agents/, the commit
// durable-agents/versions.hcl pins). The step names and the three totals are the
// ones section 5 lists, measured live from the Console in Part A
// (docs/research/2026-12-07-durable-agents-part-a-findings.md, section 2):
// - CrewAI, 9 steps: call_llm_activity and execute_tool_activity. "One
//   call_llm_activity per model turn and one execute_tool_activity per tool
//   call, always", and the names "come from the framework's runner and are
//   fixed" (section 5), so they are the same for any CrewAI agent on Diagrid.
// - LangGraph, 13 steps: officer, evaluate_condition_activity, tools. officer
//   and tools are builder.add_node(...) in
//   langgraph/demo1-damage-control/damage-control/app.py, so the note under that
//   row is on the drawing rather than left to the page: section 5's own
//   IMPORTANT says they "are this demo's own graph node names, not LangGraph's
//   and not Diagrid's".
// - Strands, 11 steps: strands_call_model and strands_execute_tool, names that
//   come from the framework's runner and are fixed in the same way.
//
// Each lane holds the steps of ONE tool call, which is the grain the page is
// about, and its caption carries both that count and the total for a whole run.
// The rest of each total is start, end, the last model turn that writes the
// assessment instead of calling a tool, and on Strands the two history steps.
//
// Not drawn, on purpose:
// - start and end, and the repeat. Drawing all three tool calls is 21 boxes and
//   six terminals across the three rows, on a 424 px column. The captions carry
//   that arithmetic instead.
// - strands_load_history and strands_save_history. Section 5's IMPORTANT is that
//   they are the conversation history ACROSS runs and not the run's own
//   progress, which is a claim about what they are not; a diagram that drew them
//   in the row of durable steps would make exactly the reading that block warns
//   against. The caption's "11 in the run" counts them, and the desc says so.
// - The CrewAI and LangGraph marks are in _engine/icons, but there is no Strands
//   mark, and a row of marks is plated or named, never half and half. All three
//   frameworks are named in text.
//
// Departures from the skill, on purpose:
// - Every box is FLOW.step: the point is that all of these, whatever they are
//   called, are durable steps. Telling model calls from tool calls by colour
//   would need a key the column has no room for, and the names already say it.
// - Each box is sized to its own name, so a row is spaced by one gap rather than
//   by slots(), which spaces centres and is for items of one size.
// - The note under the LangGraph row is a label() at TEXT in caption ink, not
//   note(): the column's floor is 13, so a remark cannot be set smaller than a
//   name and is set lighter instead.
// - Every label is TEXT (13), the column minimum.
// - Canvas sized to the widest row, for the 424 px lab column (not 16:9 at
//   1100+ units).
import { C } from '../_engine/engine.mjs';
import { arrow, box, captionPad, captionReach, label } from '../_engine/shapes.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';

const TEXT = 13; // every label in the scene

const M = 12; // canvas margin
const SIDE = 18; // the lane's inset round its contents, sideways
const PAD = FLOW.PAD; // and at the top, under the pill
const BOT = 14; // and under its last line (PAD already carries the pill's reach)
const BOX_H = 40;
const BOX_PAD = 16; // each side of a step's name inside its box
const GAP = 30; // between two boxes of a row
const LANE_GAP = 16; // between lanes
const NOTE_GAP = 16; // from the boxes down to the note under them

// Measured with measure-labels (weight 600 at 13 for the names, which is what
// box() sets them in; the captions and the note are the same weight and size).
const NAME_W = {
  call_llm_activity: 101,
  execute_tool_activity: 133,
  officer: 42,
  evaluate_condition_activity: 172,
  tools: 32,
  strands_call_model: 121,
  strands_execute_tool: 134,
};
const NOTE = "officer and tools are this demo's own node names";
const NOTE_W = 310;

const boxW = (name) => Math.ceil(NAME_W[name] + 2 * BOX_PAD);
const rowW = (steps) => steps.reduce((a, s) => a + boxW(s), 0) + (steps.length - 1) * GAP;

// Measured with measure-labels, plus captionPad at each end.
const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));

const LANES = [
  { caption: 'CrewAI: 2 steps per tool call, 9 in the run', captionW: pillW(253), steps: ['call_llm_activity', 'execute_tool_activity'] },
  { caption: 'LangGraph: 3 steps per tool call, 13 in the run', captionW: pillW(283), steps: ['officer', 'evaluate_condition_activity', 'tools'], note: NOTE },
  { caption: 'Strands: 2 steps per tool call, 11 in the run', captionW: pillW(260), steps: ['strands_call_model', 'strands_execute_tool'] },
];

const CONTENT_W = Math.max(...LANES.map((l) => rowW(l.steps)), ...LANES.map((l) => (l.note ? NOTE_W : 0)));
const W = Math.ceil(2 * M + 2 * SIDE + CONTENT_W);
const LANE_W = W - 2 * M;

// Each lane is as deep as what it holds: a row of boxes, and under the LangGraph
// row the note about where its two node names come from.
const laneH = (lane) => PAD + BOX_H + (lane.note ? NOTE_GAP + TEXT : 0) + BOT;
// The first lane's border starts a caption's reach below the margin, so the
// pill on it has the margin above it rather than hanging off the canvas.
let y = M + captionReach();
const PLACED = LANES.map((lane) => {
  const h = laneH(lane);
  const placed = { ...lane, y, h, rowY: y + PAD + BOX_H / 2 };
  y += h + LANE_GAP;
  return placed;
});
const H = Math.ceil(y - LANE_GAP + M);

if (W < 440 || W > 500) throw new Error(`durable-agents-2-step-graphs: ${W} is outside the column's 440 to 500`);
if (W / H < 1.33) throw new Error(`durable-agents-2-step-graphs: ${W} x ${H} is narrower than 1.33`);

// A row's boxes, centred in the lane, left to right with one gap between them.
function row(lane) {
  const total = rowW(lane.steps);
  let x = M + (LANE_W - total) / 2;
  return lane.steps.map((name) => {
    const w = boxW(name);
    const shape = { x: x + w / 2, y: lane.rowY, w, h: BOX_H };
    x += w + GAP;
    return shape;
  });
}

export default {
  width: W,
  height: H,
  title: 'The same three tools, three different step graphs',
  desc:
    'Three lanes, one per framework, each holding the durable steps of one tool call. CrewAI: '
    + 'call_llm_activity then execute_tool_activity, 2 steps per tool call and 9 in the run. '
    + 'LangGraph: officer, then evaluate_condition_activity, then tools, 3 steps per tool call and 13 '
    + 'in the run, with a note that officer and tools are this demo\'s own node names. Strands: '
    + 'strands_call_model then strands_execute_tool, 2 steps per tool call and 11 in the run, the '
    + 'other two being strands_load_history and strands_save_history, which hold the conversation '
    + 'across runs rather than this run\'s progress.',

  build() {
    return PLACED.map((lane) => {
      const boxes = row(lane);
      return [
        flowLane({ x: M, y: lane.y, w: LANE_W, h: lane.h, caption: lane.caption, captionW: lane.captionW }),
        boxes.slice(0, -1).map((b, i) => arrow({ from: b, to: boxes[i + 1] })),
        boxes.map((b, i) => box({ ...b, label: lane.steps[i], ...FLOW.step, size: TEXT })),
        lane.note
          ? label({
            x: W / 2,
            y: lane.rowY + BOX_H / 2 + NOTE_GAP + TEXT / 2,
            text: lane.note,
            size: TEXT,
            weight: 500,
            color: C.caption,
          })
          : null,
      ];
    });
  },
};
