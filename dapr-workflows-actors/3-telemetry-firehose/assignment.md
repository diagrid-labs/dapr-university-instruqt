# The telemetry firehose

*Ship's log, stardate 47653.5.* In the dense part of the Drift, micrometeorite impacts flood the hull sensors with readings. Commander Anja Lindqvist, the first officer, wants every reading recorded as a workflow, so the bridge has an audit trail. Lieutenant Commander Dayo Okafor asks you to measure what that costs before engineering signs up for it.

In this lab, you'll send one hull sensor 100 readings as actor calls and as 100 workflows, and count what each way leaves in the state store. This hands-on lab takes about 6 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dapr Dev Dashboard** tab and look at the **Applications** page. If an application is running, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Then use the **Dapr CLI** window to clear the previous run's data, as in the first lab:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
dapr scheduler delete-all actor/HullRepair
```

## 1. 100 readings, two ways

`sensor-grid` is the same as in the first lab: the `HullSensor` actor keeps `lastReading` and `readings`. This time `engineering` sends the readings, with one endpoint, `POST /sensors/{sensorId}/burst`, that sends 100 readings one after the other, each one finished before the next starts:

- **`mode=actor`:** each reading is a `RecordReading` call on the `HullSensor` actor.
- **`mode=workflow`:** each reading starts a new `RecordReadingWorkflow`. Its one activity, `StoreReadingActivity`, saves the reading under the key `last-reading-node-a1` with the State API.

Both ways write one value per reading, and neither reads a value first, so the comparison is fair. The readings go one at a time, so this is about the cost of one update, not about concurrency.

Use the **Editor** tab and open the demo folder of your language: `dotnet/Demo3-TelemetryFirehose`, `python/demo3-telemetry-firehose`, `java/demo3-telemetry-firehose` or `typescript/demo3-telemetry-firehose`.

<details>
   <summary><b>.NET</b></summary>

Open `Program.cs` in the `Engineering` folder. The burst endpoint loops 100 times and either calls `RecordReading` or schedules a `RecordReadingWorkflow` and waits with `WaitForWorkflowCompletionAsync`.

`RecordReadingWorkflow.cs` awaits `context.CallActivityAsync` once, and `StoreReadingActivity.cs` calls `SaveStateAsync`.

</details>

<details>
   <summary><b>Python</b></summary>

Open `app.py` in the `engineering` folder. `burst` loops 100 times and either calls `record_reading` or schedules a workflow and waits with `wait_for_workflow_completion`.

In `workflow.py`, `record_reading_workflow` yields `ctx.call_activity` once, and `store_reading_activity` calls `save_state`.

</details>

<details>
   <summary><b>Java</b></summary>

Open `BurstController.java` in the `engineering/src/main/java/io/diagrid/university/workflowsactors/engineering` folder. `burst` loops 100 times and either calls `recordReading` or schedules a `RecordReadingWorkflow` and waits for it to complete.

`RecordReadingWorkflow.java` calls `ctx.callActivity(...).await()` once, and `StoreReadingActivity.java` calls `saveState`.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `app.ts` in the `engineering` folder. The burst route loops 100 times and either calls `recordReading` or schedules a workflow and waits with `waitForWorkflowCompletion`.

In `workflow.ts`, `recordReadingWorkflow` yields `ctx.callActivity` once, and `storeReadingActivity` calls `state.save`.

</details>

Here is what to expect before you run anything:

- **The actor way keeps 2 keys:** `node-a1`'s last reading and its count.
- **The workflow way leaves 800 keys:** 8 per workflow (its `metadata`, its `customStatus` and six history events). They stay until you purge the workflows, and the purge removes all 800.

## 2. Run the demo

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Dapr CLI** window to go to the `workflows-actors` folder first. The terminal stays in whatever folder it was in when you move between labs, so this makes sure the commands below start from the right place:

```bash,run
cd /root/university-labs/workflows-actors
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder of your language: `Demo3-TelemetryFirehose` for .NET, `demo3-telemetry-firehose` for Python, Java and TypeScript. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo3-TelemetryFirehose* folder:

```bash,run
cd dotnet/Demo3-TelemetryFirehose
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo3-telemetry-firehose* folder:

```bash,run
cd python/demo3-telemetry-firehose
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo3-telemetry-firehose* folder:

```bash,run
cd java/demo3-telemetry-firehose
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo3-telemetry-firehose* folder:

```bash,run
cd typescript/demo3-telemetry-firehose
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

If an app fails because `tsx` or a package is not found, the sandbox is still installing the packages. Wait a few seconds and run `dapr run -f .` again.

</details>

###

> [!IMPORTANT]
> Wait until both applications are running before continuing. The Java applications can take a little longer to start.
>
> Open the **Dapr Dev Dashboard** tab and check the application health on the **Applications** page: `sensor-grid` and `engineering` are ready when the **Health** column shows a green dot for both. You can also inspect the output of the **Dapr CLI** window.

## 3. The actor way

Use the **curl** window to send `node-a1` 100 readings as actor calls:

```bash,run
curl -s -X POST 'http://localhost:5301/sensors/node-a1/burst?mode=actor' | jq
```

```json,nocopy
{
  "mode": "actor",
  "readings": 100,
  "durationMs": …
}
```

`durationMs` is how long the 100 readings took, in milliseconds. It differs on every machine and every run, and this lab doesn't compare it.

Count the keys of the `sensor-grid` app:

```bash,run
docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
```

```text,nocopy
2
```

Read the sensor:

```bash,run
curl -s http://localhost:5601/sensors/node-a1 | jq
```

```json,nocopy
{
  "sensorId": "node-a1",
  "lastReading": 40,
  "readings": 100
}
```

Python and Java write `40.0`. 100 calls, and the actor still holds 2 keys: each call overwrote the same two values.

## 4. The workflow way

Use the **curl** window to send the same 100 readings, this time as 100 workflows:

```bash,run
curl -s -X POST 'http://localhost:5301/sensors/node-a1/burst?mode=workflow' | jq
```

```json,nocopy
{
  "mode": "workflow",
  "readings": 100,
  "durationMs": …
}
```

`durationMs` is again how long the 100 readings took. It differs on every machine and every run, and this lab doesn't compare it.

Count the keys the workflows left behind. The workflow instance IDs start with `reading-`, so this pattern counts only this burst's workflows:

```bash,run
docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*' | wc -l
```

```text,nocopy
800
```

Look at the keys of the 100th reading's workflow:

```bash,run
docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*-100||*' | sort
```

```text,nocopy
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||customStatus
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||history-000000
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||history-000001
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||history-000002
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||history-000003
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||history-000004
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||history-000005
engineering||dapr.internal.default.engineering.workflow||reading-28fd5390-100||metadata
```

The part after `reading-` is a burst ID, which is different on every run, followed by the reading's number. The six history events are the workflow starting, a marker for each of the two times the workflow code ran, the activity being scheduled, the activity completing and the workflow completing. That history is what lets a workflow resume after a crash, as the rollout did in the previous lab, and every workflow writes it, even one with a single step.

Open the **Workflows** page of the **Dapr Dev Dashboard** and type `reading-` in the search box. The **Completed** tab counts **100**, one finished workflow per reading. The list shows pages of rows, so read the count on the **Completed** tab, not the rows on screen. The count can take up to 10 seconds to update.

The workflow way also does more work per reading: it starts a workflow, schedules an activity and writes the history. How long that takes depends on the machine and the language, and this lab doesn't compare the two `durationMs` values. Compare the keys.

![100 readings as actor calls overwrite the two keys of HullSensor node-a1, lastReading and readings. 100 readings the workflow way start 100 workflows, and each one leaves 8 keys of history events, metadata and customStatus: 800 keys.](https://www.diagrid.io/university-images/dapr-workflows-actors/3-telemetry-firehose/keys-v1.png)

Workflows still fit a process that needs a durable history. For a rollout or a repair, the history is a fair price. For every reading of a busy sensor, it isn't. Keep the current value in the actor, and start a workflow only for a reading that needs action. The last lab of this track does exactly that.

## 5. Purge the history

The 800 keys stay until you remove them. The `dapr workflow` commands talk to the running sidecar, so purge before you stop the apps. This purge is also this lab's clean-up. Use the **curl** window:

```bash,run
dapr workflow purge --all -a engineering
```

`--all` purges every finished workflow of the `engineering` app, not only the readings. On your own machine that includes the workflows of the Workflow 101 track, which uses the same app ID. In this sandbox, there are only this track's.

Count again:

```bash,run
docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*' | wc -l
```

```text,nocopy
0
```

The key `engineering||last-reading-node-a1`, which the activity wrote with the State API, is still there: it's state, not workflow history. You don't have to purge by hand: a [retention policy](https://v1-19.docs.dapr.io/developing-applications/building-blocks/workflow/workflow-history-retention-policy/) can remove the history of finished workflows for you.

## 6. Stop the applications

Use the **Dapr CLI** window to stop both applications by pressing `Ctrl+C`.

---

The numbers go to the bridge: 2 keys for the sensor against 800 for the same readings as workflows. Your recommendation is to keep the readings in the actor and to use workflows for the processes, like the firmware rollout.

## What's next?

In the next lab, a micrometeorite holes a hull plate next to `node-a2`, and you'll run the repair with the old repair system and with a workflow to see which one shows what it's waiting on.
