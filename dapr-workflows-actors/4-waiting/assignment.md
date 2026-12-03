# Waiting

*Ship's log, ISV Meridian.* A micrometeorite holes a hull plate at frame 12, right next to `node-a2`. You'll patch it twice, with the old repair system and with the new repair workflow. Every patch needs Lieutenant Commander Dayo Okafor's inspection, but he's on the bridge, so his sign-off will come late or early.

In this lab, you'll run the same hull repair as an actor with reminders and as a workflow with a timer and an external event, and see which one tells you what it's waiting on. This hands-on lab takes about 8 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dev Dashboard** tab and look at the **Applications** page. If an application is running, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Then use the **Dapr CLI** window to clear the previous run's data, as in the first lab:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
dapr scheduler delete-all actor/HullRepair
```

## 1. One repair, two ways

A drone is dispatched (about 1 second), it applies a patch (about 1 second), the sealant cures for **10 seconds**, and the repair waits for Okafor's inspection. Then the sensor is restored, with the result `RESTORED`, or `ESCALATED` if nobody inspects within 300 seconds.

- **The actor way** is the old repair system: a `HullRepair` actor in `sensor-grid`, one per repair. It's a state machine you write yourself: a `stage` in its state, moved on by two reminders:

  | Step | Moves the stage to |
  |---|---|
  | Start (the drone and the patch run in this turn) | `CURING`, and registers the reminder `CureComplete` (10 s) |
  | Reminder `CureComplete` | `AWAITING_INSPECTION`, and registers the reminder `InspectionTimeout` (300 s) |
  | Inspection, only in `AWAITING_INSPECTION` | `COMPLETED`, `RESTORED`, and cancels `InspectionTimeout` |
  | Reminder `InspectionTimeout` | `COMPLETED`, `ESCALATED` |

- **The workflow way** is `HullRepairWorkflow` in `engineering`, in straight-line code: two activities, a durable timer of 10 seconds, a wait for the external event `InspectionPassed` with a timeout, and the restore activity. It sets the custom status `CURING`, then `AWAITING_INSPECTION`.

Use the **Editor** tab and open the demo folder of your language: `dotnet/Demo4-Waiting`, `python/demo4-waiting`, `java/demo4-waiting` or `typescript/demo4-waiting`.

<details>
   <summary><b>.NET</b></summary>

Open `HullRepairActor.cs` in the `SensorGrid` folder. `Start`, `CureComplete`, `PassInspection` and `InspectionTimeout` each check the stage first, and `ScheduleOnce` registers a reminder whose name is the method it calls.

Open `HullRepairWorkflow.cs` in the `Engineering` folder. It awaits two activities, `context.CreateTimer` and `context.WaitForExternalEventAsync` with the timeout, and catches `TaskCanceledException` for `ESCALATED`.

</details>

<details>
   <summary><b>Python</b></summary>

Open `actors.py` in the `sensor-grid` folder. `HullRepair` has `start` and `pass_inspection`, and `receive_reminder` picks the next step from the reminder's name. Each step checks the stage first.

Open `workflow.py` in the `engineering` folder. `hull_repair_workflow` yields two activities and `ctx.create_timer`, then waits with `when_any` for the `InspectionPassed` event or a timeout timer.

</details>

<details>
   <summary><b>Java</b></summary>

Open `HullRepairActor.java` in the `sensor-grid/src/main/java/io/diagrid/university/workflowsactors/sensorgrid` folder. It has `start` and `passInspection`, and `receiveReminder` picks the next step from the reminder's name. Each step checks the stage first.

Open `HullRepairWorkflow.java` in the `engineering/src/main/java/io/diagrid/university/workflowsactors/engineering` folder. The workflow class awaits two activities, `ctx.createTimer` and `ctx.waitForExternalEvent` with the timeout, and catches `TaskCanceledException` for `ESCALATED`.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `actors.ts` in the `sensor-grid` folder. `HullRepair` has `start` and `passInspection`, and `receiveReminder` picks the next step from the reminder's name. Each step checks the stage first.

Open `workflow.ts` in the `engineering` folder. `hullRepairWorkflow` yields two activities and `ctx.createTimer`, then waits with `whenAny` for the `InspectionPassed` event or a timeout timer.

</details>

## 2. Run the demo

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Dapr CLI** window to go to the `workflows-actors` folder first. The terminal stays in whatever folder it was in when you move between labs, so this makes sure the commands below start from the right place:

```bash,run
cd /root/university-labs/workflows-actors
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder of your language: `Demo4-Waiting` for .NET, `demo4-waiting` for Python, Java and TypeScript. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo4-Waiting* folder:

```bash,run
cd dotnet/Demo4-Waiting
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo4-waiting* folder:

```bash,run
cd python/demo4-waiting
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo4-waiting* folder:

```bash,run
cd java/demo4-waiting
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo4-waiting* folder:

```bash,run
cd typescript/demo4-waiting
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
> Open the **Dev Dashboard** tab and check the application health on the **Applications** page: `sensor-grid` and `engineering` are ready when the **Health** column shows a green dot for both. You can also inspect the output of the **Dapr CLI** window.

## 3. The old repair system

Use the **curl** window to start the actor repair, read it, and pass the inspection straight away. The POST commands also print the HTTP status:

```bash,run
curl -s -w ' %{http_code}\n' -X POST http://localhost:5601/actor-repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-001", "sensorId": "node-a2"}' | jq
curl -s http://localhost:5601/actor-repairs/repair-001 | jq
curl -s -w ' %{http_code}\n' -X POST http://localhost:5601/actor-repairs/repair-001/inspection | jq
```

```json,nocopy
{
  "repairId": "repair-001"
}
202
{
  "repairId": "repair-001",
  "sensorId": "node-a2",
  "stage": "CURING",
  "result": null
}
{
  "error": "NOT_AWAITING_INSPECTION"
}
409
```

The start takes about 2 seconds, because the drone and the patch run inside the actor's turn. The inspection came during the cure, and the actor refused it with `409`: it only accepts an inspection in `AWAITING_INSPECTION`.

Open the **Actors** page of the **Dev Dashboard**, select `HullRepair`, and then `repair-001`. Its **State** shows `stage` `"CURING"`, and **Reminders** shows `CureComplete`, due `10s`. If more than 10 seconds have passed, the page already shows the next step.

About 10 seconds after the start, `CureComplete` fires and moves the stage on. Use the **curl** window to read the repair again:

```bash,run
curl -s http://localhost:5601/actor-repairs/repair-001 | jq
```

```json,nocopy
{
  "repairId": "repair-001",
  "sensorId": "node-a2",
  "stage": "AWAITING_INSPECTION",
  "result": null
}
```

The actor page now shows `stage` `"AWAITING_INSPECTION"` and the reminder `InspectionTimeout`, due `5m`. In .NET, the **Period** column shows `@every 24h0m0s`; section 6 explains why. That's all the actor can tell you: a stage you saved and a reminder name. What comes next, and when, you work out from the code.

Now Okafor's inspection comes in. Use the **curl** window to pass it and read the repair:

```bash,run
curl -s -w ' %{http_code}\n' -X POST http://localhost:5601/actor-repairs/repair-001/inspection | jq
curl -s http://localhost:5601/actor-repairs/repair-001 | jq
```

```json,nocopy
{
  "repairId": "repair-001"
}
202
{
  "repairId": "repair-001",
  "sensorId": "node-a2",
  "stage": "COMPLETED",
  "result": "RESTORED"
}
```

The actor page shows `stage` `"COMPLETED"`, `result` `"RESTORED"` and no reminders: the inspection cancelled `InspectionTimeout`.

## 4. The repair workflow

Open the **Workflows** page of the **Dev Dashboard** first, so you can select the repair as soon as it starts. Then use the **curl** window to start the workflow repair:

```bash,run
curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-002", "sensorId": "node-a2"}' | jq
```

```json,nocopy
{
  "repairId": "repair-002"
}
202
```

The start answers at once: the workflow runs in the background. If it answers `{"error": "WORKFLOW_ERROR"}` and `500` instead, a `repair-002` from an earlier attempt is still waiting for its inspection. Use the **curl** window to terminate it:

```bash,run
dapr workflow terminate repair-002 -a engineering
```

Then remove its history and run the start again. If the purge fails, wait a second and retry it:

```bash,run
dapr workflow purge repair-002 -a engineering
```

Use the **curl** window to read the repair:

```bash,run
curl -s http://localhost:5301/repairs/repair-002 | jq
```

```json,nocopy
{
  "repairId": "repair-002",
  "status": "RUNNING",
  "customStatus": "CURING",
  "output": null
}
```

`customStatus` can still be `null` in the first moment, before the workflow's first line has run.

Select `repair-002` on the **Workflows** page. While the sealant cures, **Waiting on** shows a timer that fires within 10 seconds. After the cure, it shows a countdown of about 5 minutes: the inspection timeout. If you got there after the cure, you see only the countdown, and the cure timer is in the **Event history** as `TimerCreated` and `TimerFired`.

Use the **curl** window to read the repair again:

```bash,run
curl -s http://localhost:5301/repairs/repair-002 | jq
```

```json,nocopy
{
  "repairId": "repair-002",
  "status": "RUNNING",
  "customStatus": "AWAITING_INSPECTION",
  "output": null
}
```

The workflow tells you its state and its deadline: the custom status says it's waiting for the inspection, and **Waiting on** counts down to the timeout. The custom status is one line in the workflow code, and **Waiting on** needs no code at all: the Dashboard reads it from the workflow's history.

Use the **curl** window to pass the inspection:

```bash,run
curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs/repair-002/inspection | jq
```

```json,nocopy
{
  "repairId": "repair-002"
}
202
```

Read the repair. If the status is still `RUNNING`, wait a second and run it again:

```bash,run
curl -s http://localhost:5301/repairs/repair-002 | jq
```

```json,nocopy
{
  "repairId": "repair-002",
  "status": "COMPLETED",
  "customStatus": "AWAITING_INSPECTION",
  "output": {
    "repairId": "repair-002",
    "sensorId": "node-a2",
    "result": "RESTORED"
  }
}
```

The custom status keeps its last value; `status` and `output` say the repair is done. On the workflow page, **Waiting on** is gone, and the **Event history** has an `EventRaised` row for `InspectionPassed`.

## 5. An early inspection

This time Okafor calls in before the sealant has cured. Use the **curl** window to start a third repair:

```bash,run
curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-003", "sensorId": "node-a2"}' | jq
```

Pass its inspection right away, within 10 seconds:

```bash,run
curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs/repair-003/inspection | jq
```

```json,nocopy
{
  "repairId": "repair-003"
}
202
```

Both calls answer `202`. About 12 seconds after the start, use the **curl** window to read the repair:

```bash,run
curl -s http://localhost:5301/repairs/repair-003 | jq
```

```json,nocopy
{
  "repairId": "repair-003",
  "status": "COMPLETED",
  "customStatus": "AWAITING_INSPECTION",
  "output": {
    "repairId": "repair-003",
    "sensorId": "node-a2",
    "result": "RESTORED"
  }
}
```

Dapr keeps an event that arrives before the workflow waits for it, and the wait returns at once when the workflow gets there. On the **Workflows** page, `repair-003`'s **Event history** shows the `EventRaised` row before the cure timer's `TimerFired`.

The actor answered `409` to the same early call, because a hand-written state machine only knows the events its current stage expects. To keep an early inspection, you'd store it in the actor's state and check it in `CureComplete`: more state machine to maintain.

## 6. Who keeps track

Both versions work, and both survive a restart, because reminders and durable timers live in the Dapr Scheduler. In the actor, you keep track: the stages, the guards, two reminders and a cancel, spread over four methods, with no history. In the workflow, Dapr keeps track, and the code reads in the order things happen.

**If nobody inspects.** After 300 seconds, the actor's `InspectionTimeout` reminder and the workflow's timeout both end the repair as `ESCALATED`, and the restore step still runs, so the sensor is handed back either way. You don't have to wait for it here. On your own machine, `INSPECTION_TIMEOUT_SECONDS=20 dapr run -f .` shortens the timeout for both apps.

**One-shot reminders.** Each reminder here fires once. In Dapr 1.19.2, a reminder with a period of zero fires non-stop in every SDK, so don't use that. Python, Java and TypeScript register the reminder with a due time and no period, and Dapr removes it after it fires. .NET (`Dapr.Actors.Next`) requires a period, so it registers a long period, `@every 24h0m0s`, plus a TTL (time to live) just after the due time, which removes the reminder after its first firing.

**The opposite mistake** is a workflow used as an entity: an eternal workflow (continue-as-new) that holds a sensor's state and takes "method calls" as external events. It works, but every call costs a history write, you can't read the state without a call, and it handles one event at a time. A sensor that exists and gets called over and over is an actor.

Actor reminders are still the right tool for an actor's own scheduled work, such as a sensor that recalibrates itself every hour: one entity and one schedule, with no process to follow step by step.

## 7. Clean up

Both workflow repairs have finished. Use the **curl** window to purge them while the apps still run:

```bash,run
dapr workflow purge repair-002 -a engineering
dapr workflow purge repair-003 -a engineering
```

If you left a repair waiting for its inspection, terminate it first with `dapr workflow terminate <repairId> -a engineering`. Otherwise the next `engineering` app you start picks it up again.

## 8. Stop the applications

Use the **Dapr CLI** window to stop both applications by pressing `Ctrl+C`.

---

Okafor signs off the patch at frame 12. The bridge has one more question for the rest of the Drift: can the hull call for help on its own, without someone watching every gauge?

## What's next?

In the next lab, you'll connect the two: a hot reading makes the `HullSensor` actor start its own repair workflow, and the workflow hands the sensor back when the repair is done.
