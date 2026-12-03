# A thing and a process

*Ship's log, ISV Meridian.* Hours into the Tessaly Drift, the hull sensors in section A disagree with each other, and Captain Ilsa Varn won't take the ship any deeper until engineering can trust them. Lieutenant Commander Dayo Okafor, the chief engineer, hands the problem to you: "Bring the grid back up, check `node-a1` and run the standard self-test."

In this lab, you'll run a hull sensor as a Dapr actor and its self-test as a Dapr workflow, side by side, and see what each one keeps after it's done. This hands-on lab takes about 6 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dev Dashboard** tab and look at the **Applications** page. If an application is running, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Every demo in this track, in every language, uses the same two app IDs, `sensor-grid` and `engineering`, and Dapr stores actor state and reminders per app ID. So each lab starts with the same clean start, run with no app running, because a running actor writes its state back.

Use the **Dapr CLI** window to delete the `sensor-grid` keys from the Redis container that `dapr init` started:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
```

Then delete the `HullRepair` reminders, which a later lab creates, from the Dapr Scheduler:

```bash,run
dapr scheduler delete-all actor/HullRepair
```

Both commands only touch this track's data. Workflows get cleaned up at the end of each lab, while the apps still run.

## 1. A thing and a process

Actors and workflows have a lot in common. Both keep state, both survive a restart, both have timers, and every instance has an ID. The difference that decides which one to use is short: **an actor is a thing, a workflow is a process.**

- A hull sensor is a thing. It exists, it keeps reporting, and it holds its *current* state: the last reading. A Dapr *actor* fits: one actor per sensor ID, activated when it's called and deactivated when it's idle, with its state kept in the state store.
- A self-test is a process. It starts, runs its steps in order and ends. A Dapr *workflow* fits: Dapr saves each step as it completes, so the workflow keeps the *history* of what happened, and the run ends with an output.

This track doesn't teach either one from scratch. The **Dapr Actors** and **Dapr Workflow 101** tracks do that.

## 2. The two apps

Use the **Editor** tab and open the demo folder of your language: `dotnet/Demo1-ThingAndProcess`, `python/demo1-thing-and-process`, `java/demo1-thing-and-process` or `typescript/demo1-thing-and-process`. It holds two apps, and one `dapr.yaml` starts both:

- `sensor-grid` hosts the `HullSensor` actor, with two pieces of state: `lastReading`, the latest hull temperature, and `readings`, how many it has had. Its endpoints `POST /sensors/{sensorId}/readings` and `GET /sensors/{sensorId}` listen on port 5601.
- `engineering` hosts `DiagnoseSensorWorkflow`, the self-test: `CheckPowerActivity`, `CheckSignalActivity` and `CheckCalibrationActivity`, about a second each, one after the other. Its endpoints `POST /diagnostics` and `GET /diagnostics/{runId}` listen on port 5301.

In this lab the two apps don't call each other.

<details>
   <summary><b>.NET</b></summary>

Open `HullSensorActor.cs` in the `SensorGrid` folder. `RecordReading` reads `readings` with `State.GetOrCreateAsync`, adds one and sets both values. `OnActivateAsync` and `OnDeactivateAsync` log when Dapr activates and deactivates a sensor, and `Program.cs` sets `options.ActorIdleTimeout = TimeSpan.FromSeconds(15)`.

Open `DiagnoseSensorWorkflow.cs` in the `Engineering` folder. `RunAsync` awaits `context.CallActivityAsync` three times and returns the result, which is the workflow's output.

</details>

<details>
   <summary><b>Python</b></summary>

Open `actors.py` in the `sensor-grid` folder. `record_reading` reads `readings` from the state manager, adds one and sets both values. `_on_activate` and `_on_deactivate` log when Dapr activates and deactivates a sensor, and `app.py` sets `actor_idle_timeout=timedelta(seconds=15)`.

Open `workflow.py` in the `engineering` folder. `diagnose_sensor_workflow` yields `ctx.call_activity` three times and returns the result, which is the workflow's output.

</details>

<details>
   <summary><b>Java</b></summary>

Open `HullSensorActor.java` in the `sensor-grid/src/main/java/io/diagrid/university/workflowsactors/sensorgrid` folder. `recordReading` reads `readings` from the state manager, adds one and sets both values. `onActivate` and `onDeactivate` log when Dapr activates and deactivates a sensor, and `ActorRegistrations.java` sets `setActorIdleTimeout(Duration.ofSeconds(15))`.

Open `DiagnoseSensorWorkflow.java` in the `engineering/src/main/java/io/diagrid/university/workflowsactors/engineering` folder. The stub calls `ctx.callActivity(...).await()` three times and completes with the result, which is the workflow's output.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `actors.ts` in the `sensor-grid` folder. `recordReading` reads `readings` from the state manager, adds one and sets both values. `onActivate` and `onDeactivate` log when Dapr activates and deactivates a sensor, and `app.ts` sets `actorIdleTimeout: "15s"`.

Open `workflow.ts` in the `engineering` folder. `diagnoseSensorWorkflow` yields `ctx.callActivity` three times and returns the result, which is the workflow's output.

</details>

## 3. Run the demo

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Dapr CLI** window to go to the `workflows-actors` folder first. The terminal stays in whatever folder it was in when you move between labs, so this makes sure the commands below start from the right place:

```bash,run
cd /root/university-labs/workflows-actors
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder of your language: `Demo1-ThingAndProcess` for .NET, `demo1-thing-and-process` for Python, Java and TypeScript. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo1-ThingAndProcess* folder:

```bash,run
cd dotnet/Demo1-ThingAndProcess
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo1-thing-and-process* folder:

```bash,run
cd python/demo1-thing-and-process
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo1-thing-and-process* folder:

```bash,run
cd java/demo1-thing-and-process
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo1-thing-and-process* folder:

```bash,run
cd typescript/demo1-thing-and-process
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

If an app fails because `tsx` or a package is not found, the sandbox is still installing the packages. Wait a few seconds and run `dapr run -f .` again.

</details>

###

> [!NOTE]
> When the apps start, the Editor shows a popup saying *Your application running on port `<number>` is available*, for port 5601 and port 5301. In .NET it can also show it for port 5602, where the `sensor-grid` sidecar sends the actor calls. Close the popup, or click the settings gear to dismiss it. There is no UI to open, so don't click *Open in Browser*.

> [!IMPORTANT]
> Wait until both applications are running before continuing. The Java applications can take a little longer to start.
>
> Open the **Dev Dashboard** tab and check the application health on the **Applications** page: `sensor-grid` and `engineering` are ready when the **Health** column shows a green dot for both. You can also inspect the output of the **Dapr CLI** window.

## 4. Send node-a1 three readings

Open the **Actors** page of the **Dev Dashboard**. It lists the actor type `HullSensor`, hosted by `sensor-grid`, with **0** in the **Active** column. The page refreshes by itself every few seconds.

Use the **curl** window to send `node-a1` three hull temperatures:

```bash,run
curl -s -X POST http://localhost:5601/sensors/node-a1/readings -H 'Content-Type: application/json' -d '{"hullTempC": 41.5}' | jq
```

```bash,run
curl -s -X POST http://localhost:5601/sensors/node-a1/readings -H 'Content-Type: application/json' -d '{"hullTempC": 41.0}' | jq
```

```bash,run
curl -s -X POST http://localhost:5601/sensors/node-a1/readings -H 'Content-Type: application/json' -d '{"hullTempC": 42.0}' | jq
```

The last answer:

```json,nocopy
{
  "sensorId": "node-a1",
  "lastReading": 42,
  "readings": 3
}
```

Python and Java write `42.0`. The first call activated `node-a1`, so the **Active** count of `HullSensor` is now **1**. Select `HullSensor`, then `node-a1`: the **State** section shows `lastReading` `42` (`42.0` in Java) and `readings` `3`. Each call overwrote the last reading. The actor keeps only its current value.

## 5. Run the self-test

Use the **curl** window to start the self-test on `node-a1` as the run `diag-001`:

```bash,run
curl -s -X POST http://localhost:5301/diagnostics -H 'Content-Type: application/json' -d '{"runId": "diag-001", "sensorId": "node-a1"}' | jq
```

```json,nocopy
{
  "runId": "diag-001"
}
```

Read the run right away:

```bash,run
curl -s http://localhost:5301/diagnostics/diag-001 | jq
```

```json,nocopy
{
  "runId": "diag-001",
  "status": "RUNNING",
  "output": null
}
```

The three checks take about 3 seconds. Run the same command again until the status is `COMPLETED`:

```json,nocopy
{
  "runId": "diag-001",
  "status": "COMPLETED",
  "output": {
    "sensorId": "node-a1",
    "power": "OK",
    "signalDb": -42,
    "calibrationDrift": 0.4,
    "verdict": "PASS"
  }
}
```

Open the **Workflows** page of the **Dev Dashboard** and select `diag-001`. Its status is `COMPLETED`, and **Event history** lists 12 events: `ExecutionStarted`, a `TaskScheduled` and a `TaskCompleted` for each check in order, `ExecutionCompleted`, and an `OrchestratorStarted` each time the workflow code ran. That is the history Dapr saved step by step. **Replays** shows `3`: after each check, Dapr ran the workflow code again from the top and used the saved results to get to the next step.

## 6. Still there, and over

Go back to the **Actors** page and wait without calling `node-a1`. About 15 seconds after its last call (maybe already while you ran the self-test), the **Active** count of `HullSensor` drops to **0**: Dapr deactivated the sensor and dropped it from the app's memory. Its actor page still shows its state.

Use the **curl** window to read the sensor:

```bash,run
curl -s http://localhost:5601/sensors/node-a1 | jq
```

```json,nocopy
{
  "sensorId": "node-a1",
  "lastReading": 42,
  "readings": 3
}
```

The **Active** count goes back to **1**. The sensor has no end: Dapr activated it again on the next call, with its state, and it's ready for the next reading.

Read the self-test again:

```bash,run
curl -s http://localhost:5301/diagnostics/diag-001 | jq
```

It still answers `COMPLETED` with the same output, but nothing runs any more. The process ended, and what is left is the record of what happened.

## 7. Workflows run on actors

Use the **curl** window to ask the `engineering` sidecar which actor types it hosts:

```bash,run
curl -s http://localhost:3530/v1.0/metadata | jq .actorRuntime
```

```json,nocopy
{
  "runtimeStatus": "RUNNING",
  "activeActors": [
    {
      "type": "dapr.internal.default.engineering.retentioner"
    },
    {
      "type": "dapr.internal.default.engineering.workflow"
    },
    {
      "type": "dapr.internal.default.engineering.activity"
    }
  ],
  "hostReady": true,
  "placement": "placement: connected"
}
```

`engineering` has no actor code, yet the list includes the actor types `dapr.internal.default.engineering.workflow` and `dapr.internal.default.engineering.activity`, in any order. Dapr runs each workflow instance as an internal actor with the run ID as its actor ID, and each activity call as an actor of the activity type. On the **Actors** page of the **Dev Dashboard**, tick **Show internal** to see these rows under `engineering`, tagged `internal`. That's why both apps load a state store component with `actorStateStore: "true"`.

Now compare the keys both apps wrote in Redis. Use the **curl** window:

```bash,run
docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | sort
```

```text,nocopy
sensor-grid||HullSensor||node-a1||lastReading
sensor-grid||HullSensor||node-a1||readings
```

In .NET the keys are `sensor-grid||actors-next:HullSensor:node-a1:lastReading` and `...:readings`, because the .NET SDK, `Dapr.Actors.Next`, uses its own key format.

```bash,run
docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||diag-001||*' | sort
```

```text,nocopy
engineering||dapr.internal.default.engineering.workflow||diag-001||customStatus
engineering||dapr.internal.default.engineering.workflow||diag-001||history-000000
engineering||dapr.internal.default.engineering.workflow||diag-001||history-000001
...
engineering||dapr.internal.default.engineering.workflow||diag-001||history-000011
engineering||dapr.internal.default.engineering.workflow||diag-001||metadata
```

The sensor has one key per value, its current state. The workflow has one key per history event, under the internal workflow actor with the ID `diag-001`.

Neither tool lost here. The actor is right for the sensor, which exists and keeps a current value, and the workflow for the self-test, which runs its steps and ends.

## 8. Clean up

The workflow history stays in Redis after the apps stop. The `dapr workflow` commands talk to the running sidecar, so clean up before you stop the apps. Use the **curl** window to purge `diag-001`, which has finished:

```bash,run
dapr workflow purge diag-001 -a engineering
```

## 9. Stop the applications

Use the **Dapr CLI** window to stop both applications by pressing `Ctrl+C`.

---

The sensor kept its current value and came back after Dapr deactivated it. The self-test ran its three steps, ended and left its history. The sensors look healthy, so why do they disagree?

## What's next?

In the next lab, Okafor remembers that a power surge cut off the last firmware update, and you'll replay that update with an actor and with a workflow to see what each one leaves behind after a crash.
