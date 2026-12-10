# Operate an agent run

*Ship's log, stardate 47660.6.* The deck 7 repair is filed and the officer is still on duty. A second report comes in from deck 3, the bridge changes its mind about it while the officer is already working, and changes it back again a minute later. Somebody has to deal with the run that is halfway through.

In this lab you'll work on runs from the outside: find them from the terminal, stop one while it's in flight, start it again from a step you choose, and throw a run's history away once you're certain you don't want it. This hands-on lab takes about 7 minutes to complete.

## 1. Before you start: is the officer still on duty?

The previous lab left the app running on purpose, and this lab needs it. Section 3 starts a run and section 4 reruns one, and both of those are *work*: something has to execute the agent's loop, and that something is your app. Finding and reading runs is a different kind of thing — it asks your project rather than your app, which is why the last lab could look a run up while nothing at all was running.

Check from the **curl** window:

```bash,run
curl -s -o /dev/null -w '%{http_code}\n' localhost:5601/
```

```text,nocopy
404
```

`404` is the app answering: no demo in this track serves `/`, so a 404 from port 5601 means something is there to answer at all. Here that's exactly what you want. (Diagrid asks for the same path every few seconds to check the app connection; the apps keep those probe lines out of your log on purpose, which is why you haven't been reading past them.)

What it tells you is that something is listening on 5601 — not that `diagrid dev run` is still holding that app connected to your project. For that, look at the **Diagrid CLI** window: a connected app is still printing there and the shell prompt has not come back.

If you get `000` instead, nothing is listening and the app has to be started again. Use the **Diagrid CLI** window, and go to the track folder first:

```bash,run
cd /root/university-labs/durable-agents
```

<details>
   <summary><b>CrewAI</b></summary>

Navigate to the *crewai/demo2-crash-recovery* folder:

```bash,run
cd crewai/demo2-crash-recovery
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-crash-recovery.yaml --approve
```

</details>

<details>
   <summary><b>LangGraph</b></summary>

Navigate to the *langgraph/demo2-crash-recovery* folder:

```bash,run
cd langgraph/demo2-crash-recovery
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-crash-recovery.yaml --approve
```

</details>

<details>
   <summary><b>Strands</b></summary>

Navigate to the *strands/demo2-crash-recovery* folder:

```bash,run
cd strands/demo2-crash-recovery
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-crash-recovery.yaml --approve
```

</details>

Either way, wait for the line you've waited for twice already before you run anything else:

```text,nocopy
== APP - damage-control == READY: damage-control accepts runs
```

## 2. Find the runs from the terminal

You met this command on the last lab, where it was the one piece of evidence that didn't need the Console — the unfinished run, listed while nothing at all was running. Use the **curl** window this time; the app has the other one:

```bash,run
diagrid workflow list --id damage-control
```

```text,nocopy
APP ID            WORKFLOW ID                NAME                                     START AT                          END AT                            STATUS       VERIFICATION STATUS
damage-control    graph-6c190342-281c6199    dapr.langgraph.DamageControl.workflow    2026-12-04T16:23:33.249172000Z    2026-12-04T16:23:48.587433000Z    completed
damage-control    fault-4471                 dapr.langgraph.DamageControl.workflow    2026-12-04T16:26:30.519714236Z    2026-12-04T16:27:58.104882911Z    completed
```

The same two rows as on the last lab, and `fault-4471` has finished since: an end time and a status of `completed`. The other one is lab 2's run, still on the books because both demos register as the same agent. Your IDs and timestamps are your own, and `NAME` carries your framework.

> [!IMPORTANT]
> **`--id` is the app ID, not the run's.** Every `diagrid workflow` command uses `--id` for the identity that owns the run — here `damage-control`. The run's own ID goes somewhere else in each command, and the next one puts it first, with no flag at all. Getting these two the wrong way round is the mistake this command set invites.

The list takes filters, and that is what turns it from a listing into an operator's tool. Ask for one status:

```bash,run
diagrid workflow list --id damage-control --status completed
```

Or for the two that are worth a standing alert:

```bash,run
diagrid workflow list --id damage-control --status pending,stalled
```

```text,nocopy
No workflow executions found in project "meridian-repair" that match the selection filters
```

**Read that line carefully, because it looks like an error and isn't one.** It is an empty result: no run of this app matches the filter. The command exits `0`, and your own project name is in the middle of it. You'll see it again at the end of this lab.

Nothing is pending or stalled here, which is the healthy answer. Neither of those states is `running`: a `pending` run has never been handed to a worker, and a `stalled` one stopped being carried by one. They are the two that a count of "running" and "completed" misses entirely, which is why they are worth asking for by name.

The full set of statuses you can filter on is `canceled`, `completed`, `failed`, `pending`, `running`, `stalled`, `suspended` and `terminated`.

> [!NOTE]
> If a run called `readiness-probe-<number>` ever shows up in one of these lists, it's the app's own: every start of these demos schedules a throwaway run to find out when the workflow backend will really accept work, which is what the `READY:` line means, and then removes it again. One that gets left behind is harmless — it's scheduled ten years out, so it never runs and sits as `pending` — and if it's ever in your way it goes the same way as any unfinished run: `diagrid workflow terminate` first, then `diagrid workflow purge`. Section 5 is about why that order is the only one there is.

To read one run rather than list many, ask for it by ID:

```bash,run
diagrid workflow get fault-4471 --id damage-control
```

The run's ID is positional and comes first; `--id` is still the app. The answer is YAML — add `-o json` if you'd rather have JSON — and **it is long**, because it carries every step's full input and output, model messages included. It comes in three parts. Here is one cut right down, to show you the shape rather than the contents:

```text,nocopy
execution:
  appId: damage-control
  createdAt: 2026-12-10T11:05:06.347438607Z
  endAt: 2026-12-10T11:05:22.922913731Z
  executionTimeMs: 16570
  input: "{\"graph_config\": { ... }"
  name: dapr.langgraph.DamageControl.workflow
  output: "{\"output\": {\"messages\": [ ... ]}"
  startAt: 2026-12-10T11:05:06.353548279Z
  status: completed
  workflowId: fault-4471
history:
- date: 2026-12-10T11:05:22.922913731Z
  eventType: ExecutionCompleted
  ...
verification:
  eventCount: 15
  status: unsigned
```

That sample is from a run that was left alone to finish, so its timings are shorter than the crashed-and-resumed `fault-4471` in your own listing. The three parts are the same either way:

**`execution`** is the run itself: its name, its status, when it started and ended, and — if it finished — the output it produced. A run that was stopped part-way has no `output` line at all. You'll stop one in section 3 and see that.

**`history`** is every event the run recorded, **newest first**, and it is the same record the Console draws the step graph from. The graph is a picture of this list; neither of them is the run.

**`verification`** counts the events and reports a `status` for them, which on a project like yours is `unsigned`. Nothing on this track depends on it.

**Not every event in the history has an `eventId`.** The ones that do are the `TaskScheduled` events, one for each step the run started, and those are the events a rerun can start from in section 4. Section 5 is about what happens when you delete the lot.

**The Console shows the same runs, and this lab works from the terminal.** Everything on this page acts on your project rather than on the app, so **Agents → `damage-control` → Agent workflows** is where you watch each change land, exactly as it was on the last two labs. The operations themselves are done here with the CLI, where both the command you ran and the answer you got are things you can read back.

## 3. Stop a run that is going wrong

Deck 3 has filed a coolant leak, and the bridge is about to change its mind about it. Nothing is armed this time — no `kill_after_seconds`, no crash — so the run goes all the way on its own in **15 to 20 seconds**, as on lab 2. That is the window you have to stop it in.

> [!IMPORTANT]
> **Read this section to the end before you run anything in it.** The next three blocks have to go back to back: the run finishes by itself, and a terminate only means something while the run is still going. There's a way back if you miss it, just below.

Report the fault from the **curl** window, under an ID of your choosing as before:

```bash,run
curl -s -X POST localhost:5601/crash/run -H "Content-Type: application/json" -d '{"id": "fault-3188", "prompt": "Coolant leak on deck 3"}' > /tmp/deck3-run.json &
```

The bridge decides deck 3 was a sensor glitch and nobody should be paying a model to think about it. Find the run:

```bash,run
diagrid workflow list --id damage-control --status running
```

`fault-3188` should be there, with no end time.

> [!NOTE]
> **An empty list means the run has already finished.** Nothing is broken — this is the one place on the page where stopping to read costs you the thing you were about to do. Post another one under a new ID: change `fault-3188` to `fault-3189` everywhere in this section and the next, and run the blocks back to back this time.

Stop it:

```bash,run
diagrid workflow terminate --id damage-control --instance-id fault-3188
```

```text,nocopy
Operation:   terminate
Project:     meridian-repair
AppID:       damage-control
WorkflowID:  fault-3188
Status:      success
```

Here the run's ID is `--instance-id`, because `--id` is already the app.

`Status: success` means Diagrid accepted your request, not that the run has stopped. The stop is queued, and the run reaches `terminated` a moment afterwards — which is what the next listing is for.

**Now the trailing `&` on that POST, which isn't decoration.** `POST /crash/run` blocks until the run answers, and the terminate had to go while the run was still going. This lab has two terminals and the app owns one, so the request went into the background instead, and its answer is landing in a file. That's also why the shell handed you the prompt straight back, with a job number.

Check what the project says now:

```bash,run
diagrid workflow list --id damage-control --status terminated
```

`fault-3188` is `terminated` and has an end time. **A terminated run has finished for good.** It can't be resumed and it won't pick up where it was if a worker reconnects, which is what makes it different from the crashed run on the last lab. What it keeps is its history: everything the run had recorded up to the moment it was stopped is still there.

Meanwhile, the request that was waiting in the background got an answer. Read the file it wrote:

```bash,run
cat /tmp/deck3-run.json
```

```json,nocopy
{"id": "fault-3188", "result": null, "message": "run fault-3188 ended as WorkflowStatus.TERMINATED"}
```

`result` is `null` because a terminated run has no output — it never reached the end of the agent's loop, so there is no assessment and no repair order. `message` carries the status in full, the stringified Dapr enum again rather than a bare word.

## 4. Run it again from a step you choose

Deck 3 calls back: the coolant pressure really is down, the sensor was fine, and the officer should finish the job after all.

A terminated run can't be resumed, but it can be the starting point for a new one. You start it from one of the `eventId` values you met in section 2, and because the full history runs to screens of model messages, this pulls out just those lines:

```bash,run
diagrid workflow get fault-3188 --id damage-control | grep -A3 eventId
```

```text,nocopy
  eventId: "4"
  eventType: TaskScheduled
  metadata:
    name: officer
--
  eventId: "3"
  eventType: TaskScheduled
  metadata:
    name: tools
--
  eventId: "2"
  eventType: TaskScheduled
  metadata:
    name: evaluate_condition_activity
--
  eventId: "1"
  eventType: TaskScheduled
  metadata:
    name: officer
```

That's one entry per step the run started before you stopped it, **newest first**, under your framework's own step names — the ones you read off the step graph on lab 2. This example is a LangGraph run, stopped early enough that it got no further than its second `officer` turn. Yours will have its own names, and probably a different number of them.

**`eventId: "1"` is always the run's first step**, so starting there does the whole job over. Pick a higher number and the steps before it are taken from the first run's record instead of being worked out again; only the steps from there on really run.

Then rerun it. **This command needs a value out of your own output**, so it isn't a copy-and-run block — put your `eventId` in place of `<event-id>`:

```bash
diagrid workflow rerun --id damage-control --instance-id fault-3188 --event-id <event-id> --new-workflow-id fault-3188-rerun
```

```text,nocopy
Operation:      rerun
Project:        meridian-repair
AppID:          damage-control
WorkflowID:     fault-3188
EventID:        1
NewWorkflowID:  fault-3188-rerun
NewInstanceID:  fault-3188-rerun
Status:         success
```

Two things to notice. It takes a **new workflow ID**, and you pick it: a rerun is a new run, not a second attempt at the old one. And `fault-3188` is left exactly where it was — still terminated, still carrying the history you just read.

The one thing the old run gains is a link to the new one. Run `diagrid workflow get fault-3188 --id damage-control` again and its `execution` block now has a `rerunWorkflowIds` list naming `fault-3188-rerun`, so the project keeps a record of which run came out of which.

Watch the **Diagrid CLI** window while it runs: the `TOOL` lines you see are the ones from your chosen event onwards. Starting from `eventId: "1"` that's all three of them, working deck 3 this time:

```text,nocopy
== APP - damage-control == TOOL 1 read_sensor_log fault_id=deck3-coolant
== APP - damage-control == TOOL 2 check_power_routing fault_id=deck3-coolant (10s) -- kill the app now (POST /crash/kill) to watch the run resume
== APP - damage-control == TOOL 3 order_repair fault_id=deck3-coolant order_id=RO-0984
```

`TOOL 2` offers you lab 3's crash because nothing is armed on this run either. Ignore it and let the run finish — this lab stops runs from the outside instead. `RO-0984` is deck 3's repair order, worked out from its fault ID exactly as `RO-6812` was from deck 7's.

Then list both:

```bash,run
diagrid workflow list --id damage-control
```

Four runs now: lab 2's, completed long since; `fault-4471`, completed; `fault-3188`, terminated; and `fault-3188-rerun`, running and then completed. Open the **Diagrid Console** tab and refresh the **Agent workflows** list for `damage-control` to see the same four.

**The rerun is listed with the original's `START AT`**, not the time you ran the command. That keeps the pair next to each other when the list is sorted by start time, so don't go looking for the rerun at the bottom.

> [!NOTE]
> That's the second thing on this page the app had to be connected for; section 3's run was the first. A rerun has to be executed by something, and that something is your app — which is why *1. Before you start* is where this lab begins rather than an afterthought.

![A RUNNING run either completes to COMPLETED or, when you terminate it, goes to TERMINATED. A rerun from TERMINATED starts RUNNING again as a new execution. Purging takes either terminal state to PURGED, and its history goes with it, and the step graph drawn from it.](https://www.diagrid.io/university-images/durable-agents/4-operate-the-run/lifecycle-v1.png)

## 5. Purge, and what it costs you

Purging a run deletes it from the project: its state, its input and output, and its history. Start with the deck 7 run:

```bash,run
diagrid workflow purge --id damage-control --instance-id fault-4471 --yes
```

Purging one named run doesn't stop to ask you to confirm, so `--yes` makes no difference to this command. It's kept so that the command can never stop and wait for you, wherever you reuse it. The bulk purge at the end of this section *does* ask, and has a flag of its own for it.

```bash,run
diagrid workflow list --id damage-control
```

`fault-4471` is not in the list any more. Open the **Diagrid Console** tab and refresh the **Agent workflows** list for `damage-control`: it's not there either, and neither is the step graph you spent the last lab reading.

**That is what purging costs, and it is the reason to treat it as a decision rather than a tidy-up.** The step graph is not a view onto a running thing — it is drawn from the run's recorded history, and that history is what you just deleted. The three tools in order, the one step that was executed twice, the timings that showed the ten-second routing check: all of it was that record. Purge is the one operation on this page you cannot walk back. Terminating a run ends it and keeps its history; purging leaves nothing to read, nothing to rerun from, and nothing to export.

It is also why a purge is refused on a run that hasn't finished. There is no "stop it and delete it" in one step: terminate first, then purge.

Now clear the rest:

```bash,run
diagrid workflow purge --bulk --id damage-control --status completed,terminated,failed,canceled --approve
```

`--bulk` purges every run matching the filters instead of one named instance, `--approve` is the bulk form's `--yes`, and `--status` names the four states a run can finish in — `completed`, `terminated`, `failed` and `canceled`, which is the same thing as saying "every run that has finished". Then ask what's left:

```bash,run
diagrid workflow list --id damage-control
```

With nothing left behind, that is the line from section 2 again:

```text,nocopy
No workflow executions found in project "meridian-repair" that match the selection filters
```

An empty result, exit code `0`, and not an error. The officer's work for this track is off the books.

**If something is still listed, the purge didn't fail.** It was filtered to runs that have finished, so anything unfinished survives it on purpose — and the likeliest thing to find there is a `readiness-probe-<number>` an app left behind, sitting as `pending`, which is what the note in section 2 is about. `--status running,pending,stalled,suspended` shows you what you have: those four are the other half of the eight statuses, the ways a run can be unfinished. Each of them goes the same way, and you now know both halves of it — `diagrid workflow terminate`, then `diagrid workflow purge`.

## 6. Stop the application

Use the **Diagrid CLI** window to stop the app by pressing `Ctrl+C`.

> [!IMPORTANT]
> Once, and then wait for the prompt, as on the last lab. `diagrid dev run` takes about ten seconds to stop the app and disconnect the app ID from your project.

Your project stays, and so does your account. On the free plan a project with no activity for 7 days is deleted on its own, so there is nothing else to clean up here.

---

The deck 3 report was stopped mid-run, started again from a step you picked, and cleared off the books, and the deck 7 repair stayed filed as `RO-6812` until you decided it had been read enough. The bridge can now be told that a run going wrong is something the watch can act on, rather than something to wait out.

## Your report to the bridge

Here is what you did in this track:

1. **Durable execution for agents:** you saw why an agent's loop of model calls and tool calls needs durability — a crash halfway through pays for every completed model call again and files the repair order twice — and set up the Diagrid account, project and agent the rest of the track ran on.
2. **Run the agent on Diagrid:** you started the damage-control officer in CrewAI, LangGraph or Strands, reported the deck 7 fault, and found the finished run in the Console, where its step graph showed each model turn and each tool call as a durable step of its own.
3. **Crash it and watch it resume:** you killed the app four seconds into the ten-second routing check and started it again without posting anything. The run finished on its own: `read_sensor_log` once, `check_power_routing` twice, `order_repair` once — and `RO-6812` either way, because the order ID is derived from the fault rather than generated.
4. **Operate an agent run:** you found runs by status from the CLI, read one event by event, terminated one in flight, reran it from an event you chose, and purged a run's history — which is the same record the step graph is drawn from.

## Feedback and further learning

Congratulations! 🎉 You've completed the Dapr University Durable Agents learning track!

### Next steps

We have more opportunities for you to learn and share knowledge:

**Try another university track**
- [Dapr Workflow 101: workflow patterns and how to manage workflows](https://www.diagrid.io/university/dapr-workflow)
- [Dapr Agents: build LLM-powered applications with tools and workflows](https://www.diagrid.io/university/dapr-agents)
- [AI agents with Microsoft Agent Framework](https://www.diagrid.io/university/ai-agents-maf)

**Read more**
- [What is Diagrid](https://docs.diagrid.io/concepts/what-is-diagrid/), the platform your agent ran against in this track.
- [The AI agent quickstart](https://docs.diagrid.io/getting-started/quickstarts/ai-agents), to build and deploy a durable agent of your own on the account you just created.
- [Develop agents](https://docs.diagrid.io/develop/agents), the framework guides — CrewAI, LangGraph and Strands among them.

**Join the community**
- Join the [Dapr Discord](https://diagrid.ws/dapr-discord) where thousands of developers share knowledge about Dapr. There are dedicated *#workflow*, *#agents* and language channels.
- Register for one of [our webinars](https://www.diagrid.io/webinars) to learn more about building reliable applications.

### Rate this track

Please rate this track so we can keep improving it, then click **Finish & Exit** to finish the lab 🚀.

<instruqt-feedback id="durable-agents-feedback"></instruqt-feedback>

<instruqt-completion text="You've completed Durable Agents!"></instruqt-completion>
