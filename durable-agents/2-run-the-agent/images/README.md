# Screenshots this page still needs

The page is written to work without them: every command, its output and what the Console shows are
in the text, because page 1 promises a learner who could not create an account that they can follow
the track by reading it. The four images below are an improvement on that, not a repair of it.

**The page links its drawn diagram and nothing else; none of the screenshots below should be
linked until they are live.** The
`image-links` CI job fetches every `www.diagrid.io/university-images` URL a lab links to and fails
unless it answers 200 `image/png`, so a link added before the file is published turns that job red.
See [Lab images](../../../AGENTS.md#lab-images) for the two-PR order: the `diagridio/v0-website` PR
with the files merges first, the lab PR links them afterwards.

Capturing them needs a live Diagrid Console, a real run and an OpenAI key, so it is an owner task
rather than something CI or a drift test can produce.

## Capture these five

| File | What it shows | Where it goes on the page |
| --- | --- | --- |
| `agents-list-type.png` | The Console's **Agents** list with the `damage-control` row and the framework beside it, with whatever heading the Console gives that column. | Section 5, under the paragraph about where the framework comes from. |
| `agent-detail.png` | The `damage-control` detail page: the three tools, the model and the instructions, as the Console lays them out. | Section 5, under the paragraph about the detail page. |
| `step-graph-crewai.png` | One completed execution's step graph, CrewAI: 9 steps, `call_llm_activity` and `execute_tool_activity`. | Section 5, inside the CrewAI `<details>`. |
| `step-graph-langgraph.png` | One completed execution's step graph, LangGraph: 13 steps, `officer`, `evaluate_condition_activity`, `tools`. | Section 5, inside the LangGraph `<details>`. |
| `step-graph-strands.png` | One completed execution's step graph, Strands: 11 steps, `strands_load_history`, `strands_call_model`, `strands_execute_tool`, `strands_save_history`. | Section 5, inside the Strands `<details>`. |

**Three step graphs, not one.** The three frameworks genuinely draw different graphs, which is the
point the page makes with them, so a single screenshot reused in all three blocks would contradict
the text it sits next to.

**The detail page has never been seen either.** The page says what the registration holds — the
three tools, `gpt-4.1-mini`, the instructions — because that is what the app registers, and it stops
short of saying how the Console lays it out, or even which of those it shows. `agent-detail.png`
and the `diagrid agent get` capture below settle that together: the one shows the screen, the other
shows what was available to put on it.

## Capture two pieces of evidence as well

The page says the framework is on the `damage-control` row, which is the claim the whole track's
"any agent framework" line rests on — but **neither the column's heading nor the exact strings it
shows were ever recorded.**
Part A measured the step graphs from the Console and not this list, and it found the spec wrong
about Console specifics twice. So the page deliberately does not quote "CrewAI", "LangGraph" or
"Strands" as literal values. Settle them here. A JSON capture also makes a cheap suite assertion
later, which a screenshot never can.

While each framework's app is **still running and connected**, run both of these and keep the
output beside the screenshot:

```bash
diagrid agent list
```

```bash
diagrid agent get damage-control -o json
```

**The two show different things, and that is the point.** `diagrid agent create` makes an *agent
resource*, and a resource carries no framework at all — its only type-ish field classifies the
identity (`app`, `agent`, `mcpserver`), not the framework. The framework lives on the *runtime
registration* the app makes when it connects, which is what the list surfaces and what the Console
column is drawn from. So the `get` is the capture that shows the type is absent from the resource,
and the list is the capture that shows the value the page is describing.

Capture while the app is still connected rather than after Ctrl+C. Whether the runtime record
outlives the process is not something anyone has measured, and a capture taken with the app up
cannot be wrong either way. Before the app has ever connected there is certainly nothing: that is
the state the page tells the learner not to read as a broken Console.

## Two things to get right

**Export them while the project is alive.** A Diagrid project takes its workflow runs with it when
it is deleted, and so does `diagrid agent delete damage-control`. Part A lost a task's Console
evidence exactly this way and could not re-verify it afterwards. Capture the screenshot in the same
session as the run, before tearing anything down.

**The Type column is the shot that matters most.** It is where the track's "any agent framework"
claim stops being a sentence and becomes something the learner can see, and it is the one image the
page's own words cannot fully replace.

## Capturing them

1. Run the page end to end on one framework: sections 3 to 5, through to the finished execution.
2. Screenshot the Agents list (only needed once, but check the framework column reads the one you
   actually ran), and the `damage-control` detail page.
3. Open the execution and screenshot the step graph, with the whole graph in frame and the step
   names legible.
4. `diagrid agent delete damage-control --wait --yes` and `diagrid agent create damage-control
   --wait`, then repeat from step 1 with the next framework.
5. Save the files here with the names in the table above, then sync them:
   `node diagrams/sync-hosted-images.mjs --website <v0-website worktree>` (`--dry-run` first).
   The sync adds the `-v<N>` suffix and records the hash in `diagrams/hosted-images.json`.
