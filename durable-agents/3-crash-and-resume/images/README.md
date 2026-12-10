# Screenshots this page still needs

The page is written to work without them: every command, its output and what the Console shows are
in the text, because page 1 promises a learner who could not create an account that they can follow
the track by reading it. The images below are an improvement on that, not a repair of it.

**The page links its drawn diagram and nothing else; none of the screenshots below should be
linked until they are live.** The
`image-links` CI job fetches every `www.diagrid.io/university-images` URL a lab links to and fails
unless it answers 200 `image/png`, so a link added before the file is published turns that job red.
See [Lab images](../../../AGENTS.md#lab-images) for the two-PR order: the `diagridio/v0-website` PR
with the files merges first, the lab PR links them afterwards.

Capturing them needs a live Diagrid Console, a real crashed run and an OpenAI key, so it is an
owner task rather than something CI or a drift test can produce.

## Capture these four

| File | What it shows | Where it goes on the page |
| --- | --- | --- |
| `execution-unfinished.png` | The execution `fault-4471` **while the app is dead**: in the Agent workflows list, not completed, and its step graph drawn as far as the run got. | Section 5, under "This is the part a local state store alone can't show you". |
| `step-graph-resumed-crewai.png` | The same execution **after** the restart, completed, CrewAI. | Section 7, inside the CrewAI `<details>`. |
| `step-graph-resumed-langgraph.png` | The same, LangGraph. | Section 7, inside the LangGraph `<details>`. |
| `step-graph-resumed-strands.png` | The same, Strands. | Section 7, inside the Strands `<details>`. |

**`execution-unfinished.png` is the shot that matters most**, and it is the only image in this
track that cannot be replaced by words at all. It is the whole argument for a managed workflow
backend over a local store: a run you can look at, by the name you chose, with nothing running.
Take it while the app is down — between the crash in section 4 and the restart in section 6 — and
do not hurry. There is no clock on it: the run stays unfinished until a worker connects.

**Three resumed step graphs, not one.** The three frameworks draw different graphs, which page 2
makes a point of, so one screenshot reused in all three blocks would contradict the text beside it.

## Five things this page asserts about the Console that nobody has measured

Part A read the three step graphs off **clean demo 1 runs** and recorded them in §2 of its
findings (`docs/research/2026-12-07-durable-agents-part-a-findings.md`, in the `daily-work` repo).
**No crashed run's graph has ever been looked at.** The page is written to stay inside what that
evidence supports — it claims the shape, the
names and the step count are the clean run's, which follows from the graph being drawn from the
workflow's own history — and it deliberately claims nothing else. The spec has now been found
wrong about Console specifics four times (`execute_node_activity`, withheld inputs and outputs,
the agent detail's "goal and system instructions", and where the Type column's value comes from),
so the rest is listed here rather than written into the page.

Settle these while the capture is being taken, and amend the page with what they say:

1. **Does the resumed run's graph have the same node count as a clean run of the same framework**
   — 9 for CrewAI, 13 for LangGraph, 11 for Strands? Section 7 says the steps are the previous
   lab's, in the same order, with the same names, which follows from their coming from the same
   history — and a `NOTE:` under it tells the learner outright that a trace of the second delivery
   (an extra node, a retry marker, a longer duration) has not been measured either way. Settle it
   and the note can go, or become a sentence that points at what the Console does show.
2. **What does the Agent workflows list show for an unfinished run whose worker is gone?** The page
   says `fault-4471` is "in that list" and that it has not completed, and quotes no status word
   and no sort order, because neither was ever recorded from the Console. The CLI's own word is
   `running`, which the page quotes from `diagrid workflow list --id damage-control` and which
   *was* measured. If the list does sort newest first, section 5 can say so.
3. **Is the partial step graph drawn at all before the restart**, and does it stop at the slow
   tool? Section 5 deliberately doesn't say — it tells the learner to look and leans on the CLI
   listing for the fact that must hold either way, because a learner who opens a blank panel at
   "the part a local state store alone can't show you" is stranded at the page's best moment. This is the
   question whose answer most improves the page.
4. **Does the slow step's duration span the downtime** — the crash, the time the app was down and
   the ten seconds of the second attempt — or does it show only the second attempt? The page says
   nothing about this on purpose. Whichever it is, it is worth a sentence in section 7, because it
   is the one place the Console could show the crash itself.
5. **Is there any marker on the step that ran twice** — an attempt count, a retry badge, a second
   entry in the events — or does the graph look exactly like a run that was never interrupted? If
   there is one, section 7 should point at it: it would turn "one step, executed twice" from a
   reading into something visible.

## Capture two pieces of evidence as well

A JSON capture outlives a screenshot and makes a cheap suite assertion possible later, which an
image never can. While the app is **down and the run unfinished**, run:

```bash
diagrid workflow list --id damage-control
```

and keep the output beside `execution-unfinished.png`. That is the command the page quotes, and
the quoted output in section 5 is Part A's LangGraph one — confirm it still looks like that, and
replace it if the columns have moved.

Then, **after** the restart and while the project is still alive, export the finished run's
history. It answers questions 1, 4 and 5 above far better than a screenshot does, because it
carries the scheduled and completed timestamps of every step and the event list behind them.

## Two things to get right

**Export everything while the project is alive.** A Diagrid project takes its workflow runs with
it when it is deleted, and so does `diagrid agent delete damage-control`. Part A lost a task's
Console evidence exactly this way and could not re-verify it afterwards. Capture in the same
session as the run, before tearing anything down.

**One run, two screenshots.** `execution-unfinished.png` and the matching
`step-graph-resumed-*.png` should be the *same execution* at two moments, not two different runs.
The page's whole claim is that the unfinished thing and the finished thing are one run.

## Capturing them

1. Run page 3 end to end on one framework: sections 3 and 4, through to the crash.
2. With the app still down, screenshot the execution `fault-4471` — the Agent workflows list and the
   partial step graph — and run `diagrid workflow list --id damage-control`. Note the answers to
   questions 2 and 3 above.
3. Restart the app (section 6), wait for the run to finish, and screenshot the step graph. Note
   the answers to questions 1, 4 and 5, and export the run's history.
4. `diagrid agent delete damage-control --wait --yes` and `diagrid agent create damage-control
   --wait`, then repeat from step 1 with the next framework. Only the step graph differs between
   frameworks, so step 2 needs doing once.
5. Save the files here with the names in the table above, then sync them:
   `node diagrams/sync-hosted-images.mjs --website <v0-website worktree>` (`--dry-run` first).
   The sync adds the `-v<N>` suffix and records the hash in `diagrams/hosted-images.json`.
