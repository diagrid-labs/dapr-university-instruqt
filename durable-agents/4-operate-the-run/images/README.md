# Screenshots this page still needs

The page is written to be followable without them: every command is in the text, with what it does
and what the Console shows described around it, because page 1 promises a learner who could not
create an account that they can follow the track by reading it. **The CLI half of this page was
captured on 2026-12-10**, against CLI 1.149.0 and a real `damage-control` project, so `workflow
get`, the rerun, the terminate and the listings are now quoted from runs rather than described.
What is still missing is the Console half. The images below are an improvement on that.

**The page links its drawn diagram and nothing else; none of the screenshots below should be
linked until they are live.** The
`image-links` CI job fetches every `www.diagrid.io/university-images` URL a lab links to and fails
unless it answers 200 `image/png`, so a link added before the file is published turns that job red.
See [Lab images](../../../AGENTS.md#lab-images) for the two-PR order: the `diagridio/v0-website` PR
with the files merges first, the lab PR links them afterwards.

Capturing them needs a live Diagrid Console, a real project with real runs in it and an OpenAI key,
so it is an owner task rather than something CI or a drift test can produce.

## Capture these three

| File | What it shows | Where it goes on the page |
| --- | --- | --- |
| `execution-terminated.png` | The Agent workflows list for `damage-control` with `fault-3188` **terminated**, next to the completed `fault-4471`. | Section 3, after the `--status terminated` listing. |
| `execution-rerun.png` | `fault-3188-rerun` as its own execution with its own step graph, **beside** the terminated `fault-3188` it was started from. | Section 4, under "Four runs now". |
| `executions-after-purge.png` | The same Agent workflows list after the purge, with `fault-4471` gone from it. | Section 5, under "That is what purging costs". |

**`execution-rerun.png` is the shot that matters most.** Section 4's claim is that a rerun is a new
execution and leaves the original alone, and the two of them side by side is the whole of it in one
frame. Words have to say it twice; the picture says it once.

**`executions-after-purge.png` is the one that needs a before.** It is only legible next to page 3's
`step-graph-resumed-*.png`, which is the same execution before it was deleted. Take the two from the
same project in the same session, or the "what purging costs" paragraph is a claim with no picture
behind it.

## The Console half of this page, which nobody has measured

This page's suite asserts the CLI half and says so in its own documentation. **The Console half is
manual, and it is more than looking.** The spec has now been found wrong about Console specifics
five times (`execute_node_activity`, withheld inputs and outputs, the agent detail's "goal and
system instructions", where the Type column's value comes from, and how the crash is triggered), so
the page claims only what the evidence carries and the rest is listed here.

Specifically, **the page does not say the Console has Terminate, Rerun or Purge controls**, although
Diagrid's own product docs describe an action menu on each execution offering exactly those. Two
reasons it is not on the page:

- Nobody has opened that menu on a `damage-control` execution. The docs' own two versions disagree
  on what the rerun action is called (`Rerun from event` in one, `Run new from` in the other), which
  is the kind of detail a learner follows literally and gets stuck on.
- The docs also say that a **durable agent** workflow does not support the workflow management APIs
  and has every action disabled. Whether that means a Diagrid-managed `DurableAgent` resource, or
  also an agent like this one — registered through `diagrid agent create` and run by the learner's
  own app — is not settled here. The evidence the page is written on is that the demo apps
  themselves terminate and purge a workflow instance under this app ID on every single start (the
  readiness probe in `app.py` does exactly that, and it was measured), so the **API** accepts these
  calls for `damage-control`. Whether the **Console UI** offers them for the same run is a separate
  question.

Settle these while the capture is being taken, and amend the page with what they say:

1. **Does an execution of `damage-control` offer Terminate, a rerun action and Purge in the
   Console**, and what is each one called? If it does, section 2's NOTE ("the operations themselves
   are done here with the CLI") can become a sentence that points at the equivalent in the Console,
   which is what the spec originally asked for.
2. **What does the Agent workflows list show for a terminated run** — a status word, a colour, a marker?
   The page quotes the CLI's `terminated` and says nothing about the Console's rendering of it.
3. **Does the rerun appear as an execution in its own right in the agent's Agent workflows list**, and is
   it linked in any way to the run it was started from? The CLI half is settled: the rerun is its
   own execution, the original keeps its terminal state and its history, and the original gains a
   `rerunWorkflowIds` list naming the rerun. All three are on the page and in the suite now.
   **Whether the Console draws that relationship is still unmeasured**, and so is one oddity worth
   a look while you are there: the rerun is listed with the *original's* `START AT`, not the time
   it was started.
4. **Is a purged run gone from the Agent workflows list immediately**, or does it linger until a refresh?
   Section 5 tells the learner to look and find it gone, which is the moment the page's "what
   purging costs" paragraph rests on. A list that needs a reload first would strand them there.
5. **What does `diagrid workflow get` actually print?** See below — this is the one that most
   improves the page.

## Three CLI questions, two of them now answered

These are not Console questions, but they are the same kind of thing: claims the page needs that
nothing has measured.

1. **What does `diagrid workflow terminate` print when the instance has already completed?** STILL
   OPEN. The 2026-12-10 capture terminated a run that was genuinely in flight, which is the case
   section 3 now quotes (`Operation: terminate` ... `Status: success`), and never sent one to a run
   that had already finished.
   Section 3's run is unarmed and finishes on its own in 15 to 20 seconds, so a learner who reads
   between the commands will send a terminate to a run that is already done. The page's recovery
   path is to post another one under a new ID, and it is written to work whatever the terminate
   said — but if that command answers with something clear, section 3's `[!NOTE]` should quote it,
   because the message is what the learner will actually be looking at.
2. **Which operations really need a connected workflow worker?** STILL OPEN. Section 1 claims it
   only for the two the page is certain of: starting a run (section 3) and a rerun (section 4),
   both of which are work that something has to execute. Diagrid's docs make the broader claim that *every*
   management action is carried out by the worker and that the CLI answers `409 Conflict` with
   `App ID <app-id> has no connected workflow worker. Start the app and retry.` without one. That
   is plausible for terminate and doubtful for **purge**, which deletes recorded state in the
   managed store. Settle it by stopping the app and trying each of terminate, rerun and purge:
   whatever comes back, section 1's opening paragraph can then say exactly which operations the
   check protects.
3. **Does `diagrid workflow purge` prompt for a single instance?** ANSWERED on 2026-12-10: **no.**
   Run without `--yes` and with stdin closed, `diagrid workflow purge --id damage-control
   --instance-id fault-4471` reported `Status: success` and deleted the run. The page keeps the
   flag — it costs nothing and makes the command safe to paste anywhere — but no longer says it
   skips a prompt.

## Two of the three CLI captures are done

**`diagrid workflow get`: DONE (2026-12-10, CLI 1.149.0, LangGraph).** Section 2 quotes its shape
now instead of describing it. What the capture changed on the page:

- The answer is three blocks — `execution`, `history`, `verification` — and then a Console link.
  That trailing link is not JSON, so `-o json | jq` fails on the output; the page's
  `grep -A3 eventId` is the way round it, and is what the suite parses too.
- **The history is newest first.** "The lowest one in the history" did not say that, and a learner
  reading from the top meets the highest `eventId` first.
- **Only `TaskScheduled` events carry an `eventId`.** The page used to say every event had one.
  `TaskCompleted`, `ExecutionStarted`, `ExecutionTerminated` and `ExecutionCompleted` have none.
- A run stopped a couple of seconds in had four of them, `1` to `4`, and `eventId: "1"` is the
  run's first step — so starting there does the whole job again, which is what the page claims.
- A terminated run has no `output` line in its `execution` block at all, which is the same fact
  section 3's `null` reports.

**The rerun: DONE by hand, and it opened a new question.** All three of the page's claims held on
a developer machine: `fault-3188-rerun` appeared as an execution of its own, `fault-3188` stayed
`terminated` with its history, and the app worked through the whole deck 3 fault again, filing
`RO-0984`. Two things the page did not say and now does: the original gains a
**`rerunWorkflowIds`** list naming the rerun, and the rerun is listed with the **original's
`START AT`**.

**But CI refuses the rerun on LangGraph, every time**, with "the workflow is stalled ... If the
payload is over the size limit, run `diagrid agent update damage-control --max-body-size <size>`".
CrewAI and Strands are accepted. LangGraph's history is the biggest of the three — 66 KB for a
crashed-and-resumed run against a few KB for the others — and CI reruns a *full* run's history
where a developer machine reruns a handful of events from a run stopped two seconds in. **Section
4 tells every learner to rerun their run, so this is a page question, not only a CI one:** a
LangGraph learner whose run got far enough may meet the same refusal. Raising the agent's
`--max-body-size` would probably clear it, but that changes what the lab provisions and what page
1 teaches, so nothing has been changed for it yet.

This page's suite therefore asserts the *choices* — `The Rerun's Choices Are Readable` — and does
not send the rerun. The reasoning, and the two causes that were ruled out first, are in that
suite's documentation.

**The terminate and the purge, with their own output.** Neither is quoted on the page: section 3
checks the terminate landed with `diagrid workflow list --status terminated` rather than by reading
what `terminate` printed, and section 5 does the same with a list after the purge. That is on
purpose — a list is the state, and the state is what matters — but if either command says something
worth quoting, section 3 and section 5 are the places for it.

## Two things to get right

**Export everything while the project is alive.** A Diagrid project takes its workflow runs with it
when it is deleted, and so does `diagrid agent delete damage-control`. Part A lost a task's Console
evidence exactly this way and could not re-verify it afterwards. Capture in the same session as the
runs, before tearing anything down.

**Capture before you purge.** This page's last section deletes the runs the first four sections are
about. `executions-after-purge.png` is the only shot here that has to be taken afterwards; every
other capture on this list, and page 3's, has to be taken before.

## Capturing them

1. Run pages 3 and 4 end to end on one framework, up to the end of section 4: the deck 7 run
   crashed and resumed, the deck 3 run started, terminated and rerun.
2. Screenshot the Agent workflows list with `fault-3188` terminated, and the rerun beside it. Note the
   answers to questions 1 to 3 above.
3. Run both `diagrid workflow get` commands and keep their output.
4. Purge `fault-4471` (section 5) and screenshot the Agent workflows list without it. Note the answer to
   question 4.
5. `diagrid agent delete damage-control --wait --yes` and `diagrid agent create damage-control
   --wait`, then repeat if another framework is needed. Nothing on this page is framework-specific,
   so one pass covers it — unlike page 3, whose step graphs differ.
6. Save the files here with the names in the table above, then sync them:
   `node diagrams/sync-hosted-images.mjs --website <v0-website worktree>` (`--dry-run` first).
   The sync adds the `-v<N>` suffix and records the hash in `diagrams/hosted-images.json`.
