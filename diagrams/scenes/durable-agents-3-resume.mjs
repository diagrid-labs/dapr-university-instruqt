// durable-agents page 3 (crash it and watch it resume), section 6 "That is the
// lesson, and it's arithmetic": what each of the officer's three tools did
// across the run that died and the run that finished, and section 7's reading of
// it, "The graph settles the shape. The log settles the counts."
//
// Elements, with each name as it appears in the assignment and the demo
// (diagrid-labs/university-labs at f5af912, folder durable-agents/, the commit
// durable-agents/versions.hcl pins; demo2-crash-recovery, tools.py):
// - TOOL 1 read_sensor_log, TOOL 2 check_power_routing, TOOL 3 order_repair: the
//   three tools, with the log prefix each one prints, from page 2 section 1 and
//   the terminal output quoted in sections 4 and 6.
// - crashed: section 4, the app kills itself four seconds into the ten-second
//   check_power_routing (kill_after_seconds: 4), so the crash lands inside
//   TOOL 2 and nowhere else.
// - from history / runs again / first run, and the counts under each box, are
//   section 6's table: read_sensor_log "once in total ... replayed from the
//   workflow's history, not worked out a second time"; check_power_routing
//   "twice in total ... in flight when the process died, so the activity ran
//   again from the start"; order_repair "once in total ... hadn't started yet".
//
// Connections: TOOL 1 to TOOL 2 to TOOL 3, the order the prompt asks for and the
// order both logs show.
//
// This is the dapr-agents agents-2-resume scene's shape, which solves the same
// problem: three lanes that name what happened to each step, told apart by their
// captions rather than by colour alone, with the replayed step also drawn grey on
// the navy tint as workflow-101-1-replay draws a replayed step.
//
// Departures from the skill, on purpose:
// - The boxes are the three TOOLS, not the framework's step names. The counting
//   lesson is the same in all three frameworks and the page states it in TOOL
//   lines; the step names are per framework and are what page 2's diagram shows.
// - No start or end terminal. The run did not start at TOOL 1 (the model turn
//   before it ran too) and did not end at TOOL 3, so drawing terminals here
//   would claim a whole workflow rather than the three steps being counted.
// - The counts are shortened to "ran once" and "ran twice" so they sit under
//   their boxes; the page's own words are "once in total" and "twice in total".
// - They are section 6's table, which is the clean case. Page 3's LangGraph
//   <details> covers the one exception: a model turn that asks for two tools is
//   a single `tools` step there, so a crash inside it re-runs both and TOOL 1
//   can read twice. That is a per-framework footnote on a drawing the page uses
//   for the arithmetic every framework is meant to show.
// - The leg down to TOOL 3 leaves TOOL 2's bottom edge 50 right of its centre,
//   so it clears the count label centred under that box.
// - Every label is TEXT (13), the column minimum; the step boxes are 168 x 46,
//   which is what "check_power_routing" needs at TEXT with a character each side.
// - Canvas 464 wide for the 424 px lab column (not 16:9 at 1100+ units).
import { C } from '../_engine/engine.mjs';
import { arrow, box, captionPad, captionReach, elbowArrow, label } from '../_engine/shapes.mjs';
import { icon } from '../_engine/icons.mjs';
import { FLOW, flowLane } from '../_engine/flow.mjs';

const TEXT = 13; // every label in the scene

const M = 12; // canvas margin
const BOX_W = 168;
const BOX_H = 46;
const PAD = FLOW.PAD; // a lane's inset at the top, under the pill
const SIDE_PAD = 20; // and sideways
const BOT = 14; // and under its last line (PAD already carries the pill's reach)
const COUNT_GAP = 16; // from a box down to the count under it
const LANE_GAP = 24; // between the two lanes of the top row
const ROW_GAP = 36; // between the two rows of lanes

// The crash mark: a red flash and the word, centred together over TOOL 2.
const FLASH = 18;
const CRASH_TEXT_W = 51; // "crashed", measured with measure-labels
const CRASH_GAP = 5;
const MARK_DROP = 12; // from the mark down to the box under it

// Measured with measure-labels (weight 600 at 13), plus captionPad at each end.
const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));
const HISTORY_W = pillW(77);
const AGAIN_W = pillW(66);
const FIRST_W = pillW(50);

const REACH = captionReach();
const LANE_W = 2 * SIDE_PAD + BOX_W;
const W = 2 * M + 2 * LANE_W + LANE_GAP;

// Row 1: the two lanes that hold TOOL 1 and TOOL 2. Their height leaves the
// crash mark its own line between the caption pill and the boxes.
const TOP = M + REACH;
const ROW1_Y = TOP + PAD + FLASH + MARK_DROP + BOX_H / 2;
const COUNT1_Y = ROW1_Y + BOX_H / 2 + COUNT_GAP + TEXT / 2;
const LANE1_H = COUNT1_Y + TEXT / 2 + BOT - TOP;
const L1 = { x: M, y: TOP, w: LANE_W, h: LANE1_H };
const L2 = { x: L1.x + LANE_W + LANE_GAP, y: TOP, w: LANE_W, h: LANE1_H };

// Row 2: one lane under both, with TOOL 3 centred in it.
const ROW2_TOP = TOP + LANE1_H + ROW_GAP;
const ROW2_Y = ROW2_TOP + PAD + BOX_H / 2;
const COUNT2_Y = ROW2_Y + BOX_H / 2 + COUNT_GAP + TEXT / 2;
const LANE2_H = COUNT2_Y + TEXT / 2 + BOT - ROW2_TOP;
const L3 = { x: L1.x, y: ROW2_TOP, w: L2.x + L2.w - L1.x, h: LANE2_H };
const H = Math.ceil(ROW2_TOP + LANE2_H + M);

const S1 = { x: L1.x + L1.w / 2, y: ROW1_Y, w: BOX_W, h: BOX_H };
const S2 = { x: L2.x + L2.w / 2, y: ROW1_Y, w: BOX_W, h: BOX_H };
const S3 = { x: L3.x + L3.w / 2, y: ROW2_Y, w: BOX_W, h: BOX_H };

const CRASH_Y = TOP + PAD + FLASH / 2;
const CRASH_X0 = S2.x - (FLASH + CRASH_GAP + CRASH_TEXT_W) / 2;
const LEG_DX = 50; // the leg down to TOOL 3 leaves TOOL 2's bottom this far right of centre
const GAP_MID = TOP + LANE1_H + ROW_GAP / 2;

const HISTORY = { stroke: C.caption, fill: C.navyFill, size: TEXT };
const RUNS = { ...FLOW.step, size: TEXT };

if (W / H < 1.33) throw new Error(`durable-agents-3-resume: ${W} x ${H} is narrower than 1.33`);

export default {
  width: W,
  height: H,
  title: 'What replayed and what ran again after the crash',
  desc:
    'Three lanes. In a lane named from history, TOOL 1 read_sensor_log is drawn grey, with ran once '
    + 'under it: it had finished, so its result came back from the workflow history. An arrow runs to '
    + 'TOOL 2 check_power_routing in a lane named runs again, marked with a red flash and the word '
    + 'crashed, with ran twice under it: it was in flight when the process died, so the step ran '
    + 'again from the start. An arrow drops to TOOL 3 order_repair in a lane named first run, with '
    + 'ran once under it: it had not started before the crash. Three steps, executed once, twice and '
    + 'once.',

  build() {
    return [
      flowLane({ ...L1, caption: 'from history', captionW: HISTORY_W }),
      flowLane({ ...L2, caption: 'runs again', captionW: AGAIN_W }),
      // The pill keeps the usual left inset: the leg from TOOL 2 comes down on
      // this lane's centre line, well clear of it.
      flowLane({ ...L3, caption: 'first run', captionW: FIRST_W }),

      arrow({ from: S1, to: S2 }),
      elbowArrow({
        points: [[S2.x + LEG_DX, S2.y + BOX_H / 2 + 2], [S2.x + LEG_DX, GAP_MID], [S3.x, GAP_MID], [S3.x, S3.y - BOX_H / 2 - 2]],
      }),

      box({ ...S1, label: 'TOOL 1\nread_sensor_log', ...HISTORY }),
      box({ ...S2, label: 'TOOL 2\ncheck_power_routing', ...RUNS }),
      box({ ...S3, label: 'TOOL 3\norder_repair', ...RUNS }),

      label({ x: S1.x, y: COUNT1_Y, text: 'ran once', size: TEXT }),
      label({ x: S2.x, y: COUNT1_Y, text: 'ran twice', size: TEXT }),
      label({ x: S3.x, y: COUNT2_Y, text: 'ran once', size: TEXT }),

      icon({ name: 'fluent-flash', x: CRASH_X0 + FLASH / 2, y: CRASH_Y, size: FLASH, color: C.red, fit: 'ink' }),
      label({ x: CRASH_X0 + FLASH + CRASH_GAP, y: CRASH_Y, text: 'crashed', size: TEXT, anchor: 'start' }),
    ];
  },
};
