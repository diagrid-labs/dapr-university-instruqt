# Crash halfway

*Ship's log, stardate 47653.1.* The sensors look healthy, so Lieutenant Commander Dayo Okafor goes back through the maintenance log. He stops at the last firmware push to section A: a power surge cut it off halfway. "Replay it," he says. "The old rollout tool first, then the engineering console, with the same surge."

In this lab, you'll roll new firmware out to three hull sensors with an actor and with a workflow, crash the apps halfway through each rollout, and see which one finishes. This hands-on lab takes about 8 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dapr Dev Dashboard** tab and look at the **Applications** page. If an application is running, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Every demo in this track uses the app IDs `sensor-grid` and `engineering`, and Dapr stores state per app ID, so each lab from here on starts by clearing the previous lab's data, with no app running. Use the **Dapr CLI** window to delete the `sensor-grid` keys from the Redis container that `dapr init` started, and the `HullRepair` reminders, which a later lab creates, from the Dapr Scheduler:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
dapr scheduler delete-all actor/HullRepair
```

Run this block only here. Later in this lab you restart the apps twice without it, on purpose: the crash has to leave its traces behind.

## 1. One rollout, two ways

A rollout installs firmware `2.4` on the nodes `node-a1`, `node-a2` and `node-a3`, one after the other. Each `HullSensor` actor now has a `firmware` version, `2.3` until something installs another one, and an `InstallFirmware` method that takes 3 seconds and then saves the version.

An actor handles one call at a time, start to finish, before it takes the next. That's a **turn**, and `InstallFirmware` runs inside one. Installing the version a node already has changes nothing, so the method is safe to run twice.

The demo runs the same rollout two ways, and both call the same `InstallFirmware` on each node:

- **The actor way:** the `SensorHub` actor `hub-a` in `sensor-grid` calls `InstallFirmware` on one node after another. This is the old rollout tool.
- **The workflow way:** `FirmwareRolloutWorkflow` in `engineering` calls the activity `InstallFirmwareActivity` once per node, and the activity calls `InstallFirmware` on the `HullSensor` actor.

Use the **Editor** tab and open the demo folder of your language:

- .NET: `dotnet/Demo2-CrashHalfway`
- Python: `python/demo2-crash-halfway`
- Java: `java/demo2-crash-halfway`
- TypeScript: `typescript/demo2-crash-halfway`

<details>
   <summary><b>.NET</b></summary>

Open `SensorHubActor.cs` in the `SensorGrid` folder. `RolloutFirmware` awaits `InstallFirmware` on each node in a `foreach` loop.

Open `FirmwareRolloutWorkflow.cs` in the `Engineering` folder. `RunAsync` awaits `context.CallActivityAsync` once per sensor, with a retry policy.

</details>

<details>
   <summary><b>Python</b></summary>

Open `actors.py` in the `sensor-grid` folder. `SensorHub.rollout_firmware` awaits `install_firmware` on each node in a `for` loop.

Open `workflow.py` in the `engineering` folder. `firmware_rollout_workflow` yields `ctx.call_activity` once per sensor, with a retry policy.

</details>

<details>
   <summary><b>Java</b></summary>

Open `SensorHubActor.java` in the `sensor-grid/src/main/java/io/diagrid/university/workflowsactors/sensorgrid` folder. `rolloutFirmware` calls `installFirmware` on each node in turn with `concatMap`.

Open `FirmwareRolloutWorkflow.java` in the `engineering/src/main/java/io/diagrid/university/workflowsactors/engineering` folder. The workflow class calls `ctx.callActivity(...).await()` once per sensor, with a retry policy.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `actors.ts` in the `sensor-grid` folder. `SensorHub.rolloutFirmware` awaits `installFirmware` on each node in a `for` loop.

Open `workflow.ts` in the `engineering` folder. `firmwareRolloutWorkflow` yields `ctx.callActivity` once per sensor, with a retry policy.

</details>

## 2. Run the demo

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Dapr CLI** window to go to the `workflows-actors` folder first:

```bash,run
cd /root/university-labs/workflows-actors
```

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo2-CrashHalfway* folder:

```bash,run
cd dotnet/Demo2-CrashHalfway
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo2-crash-halfway* folder:

```bash,run
cd python/demo2-crash-halfway
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo2-crash-halfway* folder:

```bash,run
cd java/demo2-crash-halfway
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo2-crash-halfway* folder:

```bash,run
cd typescript/demo2-crash-halfway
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

Use the **curl** window to read the firmware of the three nodes:

```bash,run
curl -s http://localhost:5601/hubs/hub-a | jq
```

```json,nocopy
{
  "hubId": "hub-a",
  "sensors": [
    {
      "sensorId": "node-a1",
      "firmware": "2.3"
    },
    {
      "sensorId": "node-a2",
      "firmware": "2.3"
    },
    {
      "sensorId": "node-a3",
      "firmware": "2.3"
    }
  ]
}
```

## 3. Crash the actor rollout

Timing matters in this step, so read it up to the end of the callout before you run anything.

Use the **curl** window to start the rollout with the old rollout tool. The call answers only when all three nodes are done, after about 9 seconds. Right after you run it, click in the **Dapr CLI** window, so it's ready for `Ctrl+C`, and watch its output:

```bash,run
curl -s -X POST http://localhost:5601/hubs/hub-a/rollout -H 'Content-Type: application/json' -d '{"version": "2.4"}' | jq
```

> [!IMPORTANT]
> When `sensor-grid HullSensor node-a1 firmware 2.4 installed` appears, press `Ctrl+C` in the **Dapr CLI** window. You have about 3 seconds: from the `node-a1` line until `node-a2` finishes.

That's the power surge: it stops both apps and both sidecars while `node-a2` is installing. The **curl** window prints the error `ACTOR_CALL_FAILED` or nothing, depending on your language. Wait until the prompt is back (Java takes a few seconds), and use the **Dapr CLI** window to start the apps again, **without** the clean start:

```bash,run
dapr run -f .
```

Wait about 10 seconds after both apps are running. Nothing happens: no `installed` line appears. Use the **curl** window to read the nodes again:

```bash,run
curl -s http://localhost:5601/hubs/hub-a | jq
```

```json,nocopy
{
  "hubId": "hub-a",
  "sensors": [
    {
      "sensorId": "node-a1",
      "firmware": "2.4"
    },
    {
      "sensorId": "node-a2",
      "firmware": "2.3"
    },
    {
      "sensorId": "node-a3",
      "firmware": "2.3"
    }
  ]
}
```

What you see decides what to do next:

- **`node-a1` on `2.4`, `node-a2` and `node-a3` on `2.3`.** The expected result. Carry on.
- **All three on `2.3`.** You pressed too early, and nothing was saved. Run the rollout again.
- **`node-a1` and `node-a2` on `2.4`.** You were a little late. The fleet is still mixed, so carry on.
- **All three on `2.4`.** The rollout finished before the crash. Stop the apps, run the block from **Before you start** again, start the apps and run the rollout again.

Each actor turn is atomic, so the node whose install was running when the apps stopped kept `2.3` and didn't end up half installed. But nothing ties the three turns together. The hub's place in its loop lived only in memory, so nothing remembers that a rollout was running, and nothing will finish it. The Dashboard's **Actors** page can't show this mixed fleet: `node-a2` and `node-a3` never saved a version, so their `2.3` is only the default in the code.

## 4. Crash the workflow rollout

Use the **curl** window to start the same rollout as a workflow, and click in the **Dapr CLI** window again right after:

```bash,run
curl -s -X POST http://localhost:5301/rollouts -H 'Content-Type: application/json' -d '{"rolloutId": "rollout-001", "version": "2.4"}' | jq
```

```json,nocopy
{
  "rolloutId": "rollout-001"
}
```

> [!IMPORTANT]
> Press `Ctrl+C` in the **Dapr CLI** window at the same moment, when `sensor-grid HullSensor node-a1 firmware 2.4 installed` appears.

`node-a1` already ran `2.4`, and installing it again is harmless. Wait until the prompt is back, and use the **Dapr CLI** window to start the apps again, still without the clean start:

```bash,run
dapr run -f .
```

Don't send another `curl`. Within a few seconds of the apps being ready, the **Dapr CLI** window shows the rollout carrying on:

```text,nocopy
sensor-grid HullSensor node-a2 firmware 2.4 installed
sensor-grid HullSensor node-a3 firmware 2.4 installed
```

Your output also has the `== APP - sensor-grid ==` prefix, a logger prefix and some `activated` lines around these two.

If you were late, fewer nodes are left after the restart, and the rest of the lab works the same way. Use the **curl** window to read the rollout. If the status is still `RUNNING`, wait a few seconds and run it again:

```bash,run
curl -s http://localhost:5301/rollouts/rollout-001 | jq
```

```json,nocopy
{
  "rolloutId": "rollout-001",
  "status": "COMPLETED",
  "output": {
    "version": "2.4",
    "sensors": [
      "node-a1",
      "node-a2",
      "node-a3"
    ]
  }
}
```

If no `installed` line appeared after the restart and the status was `COMPLETED` straight away, the rollout had already finished when you pressed `Ctrl+C`, and there was nothing left to resume. To try again, purge it with `dapr workflow purge rollout-001 -a engineering` in the **curl** window, stop the apps with `Ctrl+C` in the **Dapr CLI** window, run the clean start block from **Before you start**, start the apps with `dapr run -f .`, and repeat this step.

Use the **curl** window to read the nodes once more:

```bash,run
curl -s http://localhost:5601/hubs/hub-a | jq
```

All three nodes now show `"firmware": "2.4"`. The workflow finished its own rollout, and with it the one the actor rollout left half done.

Open the **Workflows** page of the **Dapr Dev Dashboard** and select `rollout-001`. It's `COMPLETED`, and after the restart its **Event history** carries on with `InstallFirmwareActivity` for `node-a2` and `node-a3` and ends with `ExecutionCompleted`. On the **Actors** page, select `HullSensor`: it now lists all three nodes, and each node's **State** shows `firmware` `"2.4"`.

![After the crash and the restart, the actor rollout of SensorHub hub-a leaves node-a1 on 2.4 and node-a2 and node-a3 on 2.3, and nothing resumes. The workflow rollout rollout-001 resumes and ends COMPLETED, with all three nodes on 2.4.](https://www.diagrid.io/university-images/dapr-workflows-actors/2-crash-halfway/crash-v1.png)

What happened after the restart:

- **Completed steps didn't run again.** Dapr saved the result of each finished activity in the workflow's history, replayed the workflow code from that history and carried on with the first node that wasn't done.
- **The step that was running ran again.** The `node-a2` install hadn't reported back when the apps stopped, so Dapr ran it again. That's why `InstallFirmware` must be safe to run twice.
- **A retry policy covers the restart.** The workflow calls the activity with a retry policy (up to 5 attempts, the first retry after 1 second, then twice as long each time), so an install that fails while `sensor-grid` is still coming back is tried again instead of failing the rollout.

To get the same result with actors, you'd write it yourself: a stored progress marker, a reminder that retries, a way to skip the nodes that are done. That's a workflow engine. The actor is still right for the per-node work: each `HullSensor` guards its own firmware, one turn at a time, and the workflow uses it.

## 5. Clean up

The **Dapr CLI** window is busy running the apps, so `dapr` commands go in the **curl** window. Purge `rollout-001`, which has finished, while the apps still run:

```bash,run
dapr workflow purge rollout-001 -a engineering
```

## 6. Stop the applications

Use the **Dapr CLI** window to stop both applications by pressing `Ctrl+C`.

---

The power surge left section A on two firmware versions, which is why its sensors disagreed. Engineering's workflow pushed `2.4` through the same surge and finished, so section A agrees again, just as the *Meridian* reaches the dense part of the Tessaly Drift.

## What's next?

In the next lab, impacts flood the hull sensors, and you'll measure what it costs to record every reading as a workflow before the bridge decides to do it.
