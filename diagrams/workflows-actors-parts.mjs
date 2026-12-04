// Parts shared by the dapr-workflows-actors scenes.
//
// Four of the five scenes compare the actor way with the workflow way in two
// lanes, side by side or one above the other, so the canvas, the type size,
// the lane geometry and the pill sizing live here once.
import { C } from './_engine/engine.mjs';
import { box, captionPad, captionReach } from './_engine/shapes.mjs';

export { goldBox } from './actors-parts.mjs';

export const TEXT = 13; // every label in these scenes, the column minimum
export const W = 490; // for the 424 px lab column
export const M = 12; // canvas margin
export const G = 2; // arrows stop this far from a shape's edge
export const REACH = captionReach();
export const TOP = M + REACH; // a lane's top border, so its pill keeps the margin
export const LBL_DY = 14; // a one-line label's centre sits this far from its line
export const LBL_DX = 12; // a label beside a vertical run starts this far from it

// A pill is its measured text (measure-labels, weight 600 at 13) plus
// captionPad at each end.
export const pillW = (textW) => Math.ceil(textW + 2 * captionPad(TEXT));

// Two lanes side by side across the canvas.
export function sideBySide(gap = 16) {
  const laneW = (W - 2 * M - gap) / 2;
  const laneX = (i) => M + i * (laneW + gap);
  return { laneW, laneX, colX: (i) => laneX(i) + laneW / 2 };
}

// An input to the flow that the learner sends (curl), like the captain box in
// workflow-101-5-approval: a navy tint with the caption outline.
export function inputBox({ x, y, w, h, label }) {
  return box({ x, y, w, h, label, stroke: C.caption, fill: C.navyFill, size: TEXT });
}

export function checkAspect(name, h) {
  if (W / h < 1.33) throw new Error(`${name}: ${W} x ${h} is narrower than 1.33`);
}
