# Better together

*Ship's log, stardate 47654.4.* The patch at frame 12 holds, but hours of the Drift are still ahead, and nobody can watch every gauge for that long. Captain Ilsa Varn wants the hull to call for help on its own. Lieutenant Commander Dayo Okafor puts it in one line: "A sensor that runs hot sends one drone, not ten. Connect the two."

In this final lab, you'll let the `HullSensor` actor start its own repair workflow when a reading runs hot, see the actor's state stop a second repair, and watch the workflow hand the sensor back. This hands-on lab takes about 8 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dapr Dev Dashboard** tab and look at the **Applications** page. If an application is running, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Then use the **Dapr CLI** window to clear the previous run's data, as in the first lab:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
dapr scheduler delete-all actor/HullRepair
```

## 1. The sensor calls for help

This demo puts the two tools in one design. The `HullSensor` actor takes every reading and notices when one needs action. `HullRepairWorkflow` runs the repair. The sensor's state gets three new values: `mode`, which is `active` or `maintenance`, `repairs`, a count, and `lastRepairResult`, which the workflow sets when it hands the sensor back.

- **A hot reading starts a repair.** When a reading is over 80.0 and the sensor is `active`, the actor calls `engineering`'s `POST /repairs` with service invocation, through its own sidecar, with the repair ID `repair-<sensorId>-<repairs + 1>`. Then, in the same actor turn — one call, handled start to finish — it sets `mode` to `maintenance` and adds one to `repairs`.
- **A second hot reading starts nothing.** The sensor is in `maintenance`, so it records the reading and starts no second repair.
- **The workflow hands the sensor back.** `HullRepairWorkflow` is the repair workflow from the previous lab. Its last activity, `RestoreSensorActivity`, calls `CompleteRepair` on the `HullSensor` actor in `sensor-grid`, which sets `mode` back to `active`.

![On a hot reading, the HullSensor actor node-a2 in sensor-grid starts HullRepairWorkflow in engineering with service invocation. The workflow's last activity, RestoreSensorActivity, calls CompleteRepair on the actor and hands the sensor back.](https://www.diagrid.io/university-images/dapr-workflows-actors/5-better-together/loop-v1.png)

Use the **Editor** tab and open the demo folder of your language: `dotnet/Demo5-BetterTogether`, `python/demo5-better-together`, `java/demo5-better-together` or `typescript/demo5-better-together`.

<details>
   <summary><b>.NET</b></summary>

Open `HullSensorActor.cs` in the `SensorGrid` folder and `RepairActivities.cs` in the `Engineering` folder. `RecordReading` starts the repair with the HTTP client that `DaprClient.CreateInvokeHttpClient("engineering")` returns; `RestoreSensorActivity` calls `CompleteRepair` through an actor proxy.

</details>

<details>
   <summary><b>Python</b></summary>

Open `actors.py` in the `sensor-grid` folder and `workflow.py` in the `engineering` folder. `record_reading` starts the repair with a POST to its own sidecar and a `dapr-app-id: engineering` header; `restore_sensor_activity` calls `complete_repair` through an actor proxy.

</details>

<details>
   <summary><b>Java</b></summary>

Open `HullSensorActor.java` in `sensor-grid/src/main/java/io/diagrid/university/workflowsactors/sensorgrid` and `RestoreSensorActivity.java` in `engineering/src/main/java/io/diagrid/university/workflowsactors/engineering`. `recordReading` starts the repair with a POST to its own sidecar and a `dapr-app-id: engineering` header; the activity calls `completeRepair` through an actor proxy.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `actors.ts` in the `sensor-grid` folder and `workflow.ts` in the `engineering` folder. `recordReading` starts the repair with a POST to its own sidecar and a `dapr-app-id: engineering` header; `restoreSensorActivity` calls `completeRepair` through an actor proxy.

</details>

## 2. Run the demo

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Dapr CLI** window to go to the `workflows-actors` folder first. The terminal stays in whatever folder it was in when you move between labs, so this makes sure the commands below start from the right place:

```bash,run
cd /root/university-labs/workflows-actors
```

> [!NOTE]
> The `cd` in the block below matters: `dapr run -f .` reads `dapr.yaml`, whose `resourcesPaths` are relative to the demo folder.

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo5-BetterTogether* folder:

```bash,run
cd dotnet/Demo5-BetterTogether
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo5-better-together* folder:

```bash,run
cd python/demo5-better-together
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo5-better-together* folder:

```bash,run
cd java/demo5-better-together
```

Run both applications using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo5-better-together* folder:

```bash,run
cd typescript/demo5-better-together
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

A repair you didn't finish, in the previous lab or in an earlier attempt at this one, carries on in this lab's `engineering` app and changes what you see. The **Dapr CLI** window is busy running the apps, so `dapr` commands go in the **curl** window. Check that no repair is left:

```bash,run
dapr workflow list -a engineering
```

```text,nocopy
❌  No workflow found in namespace "default" for app ID "engineering"
```

<details>
   <summary><b>If the list shows a repair that is RUNNING</b></summary>

Use the **curl** window to terminate every `repair-` workflow whose status is `RUNNING`, with its ID in place of `<repairId>`: `dapr workflow terminate <repairId> -a engineering`. Then remove its history with `dapr workflow purge <repairId> -a engineering`. If the purge fails, wait a second and retry it.

Run the list again: it shows no `repair-` workflow that is `RUNNING`.

</details>

## 3. Normal readings

Use the **curl** window to read `node-a2`, then send it a normal reading and one of exactly 80.0:

```bash,run
curl -s http://localhost:5601/sensors/node-a2 | jq
curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 41.5}' | jq
curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 80.0}' | jq
```

```json,nocopy
{
  "sensorId": "node-a2",
  "lastReading": null,
  "readings": 0,
  "mode": "active",
  "repairs": 0
}
{
  "sensorId": "node-a2",
  "lastReading": 41.5,
  "readings": 1,
  "mode": "active",
  "repairs": 0
}
{
  "sensorId": "node-a2",
  "lastReading": 80,
  "readings": 2,
  "mode": "active",
  "repairs": 0
}
```

Python and Java write `80.0`. A reading of 80.0 isn't over the limit, so nothing starts: the sensor stays `active` with `repairs` `0`.

## 4. A hot reading

Open the **Workflows** page of the **Dapr Dev Dashboard** first, so you see the repair appear. Then use the **curl** window to send a hot reading and read the repair it starts:

```bash,run
curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 95.0}' | jq
curl -s http://localhost:5301/repairs/repair-node-a2-1 | jq
```

```json,nocopy
{
  "sensorId": "node-a2",
  "lastReading": 95,
  "readings": 3,
  "mode": "maintenance",
  "repairs": 1,
  "repairId": "repair-node-a2-1"
}
{
  "repairId": "repair-node-a2-1",
  "status": "RUNNING",
  "customStatus": "CURING",
  "output": null
}
```

Python and Java write `95.0`. You didn't start the repair: the sensor did. Its answer has a `repairId`, and the sensor is now in `maintenance` with `repairs` `1`. The repair's `customStatus` can still be `null` in the first moment.

`repair-node-a2-1` is on the **Workflows** page, **Running**. Now open the **Actors** page, select `HullSensor`, and then `node-a2`: its **State** shows `mode` `"maintenance"` and `repairs` `1`.

## 5. Another hot reading

The hull is still hot. Use the **curl** window to send another hot reading while the repair runs, and list the `engineering` workflows:

```bash,run
curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 96.0}' | jq
dapr workflow list -a engineering
```

```text,nocopy
{
  "sensorId": "node-a2",
  "lastReading": 96,
  "readings": 4,
  "mode": "maintenance",
  "repairs": 1
}
NAME                ID                STATUS   CUSTOM STATUS  AGE
HullRepairWorkflow  repair-node-a2-1  RUNNING  "CURING"       4s
```

Python and Java write `96.0`. The sensor recorded the reading, but its answer has no `repairId`, and there is still one repair. The custom status and the age depend on how long ago the hot reading was, and Python shows the custom status without quotes.

## 6. The inspection

About 12 seconds after the hot reading, the repair waits for Okafor's inspection. Use the **curl** window to read the repair and pass the inspection:

```bash,run
curl -s http://localhost:5301/repairs/repair-node-a2-1 | jq
curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs/repair-node-a2-1/inspection | jq
```

```json,nocopy
{
  "repairId": "repair-node-a2-1",
  "status": "RUNNING",
  "customStatus": "AWAITING_INSPECTION",
  "output": null
}
{
  "repairId": "repair-node-a2-1"
}
202
```

If the repair still said `CURING`, that's fine: as in the previous lab, the workflow keeps an inspection that arrives early.

Use the **curl** window to read the repair and the sensor. If the status is still `RUNNING`, wait a second and run it again:

```bash,run
curl -s http://localhost:5301/repairs/repair-node-a2-1 | jq
curl -s http://localhost:5601/sensors/node-a2 | jq
```

```json,nocopy
{
  "repairId": "repair-node-a2-1",
  "status": "COMPLETED",
  "customStatus": "AWAITING_INSPECTION",
  "output": {
    "repairId": "repair-node-a2-1",
    "sensorId": "node-a2",
    "result": "RESTORED"
  }
}
{
  "sensorId": "node-a2",
  "lastReading": 96,
  "readings": 4,
  "mode": "active",
  "repairs": 1
}
```

Python and Java write `96.0`. The workflow handed the sensor back: `node-a2` is `active` again, with `repairs` `1`, ready to call for the next repair. Its actor page shows `mode` `"active"` and `lastRepairResult` `"RESTORED"`, and the **Workflows** page shows `repair-node-a2-1` as **Completed**.

## 7. One hot sensor, one repair

The order of the steps and the repair ID make this safe:

- **The call comes before the state change.** If `engineering` can't be reached, the call fails, the turn fails and nothing is saved: the sensor stays `active`, and the next hot reading tries again. The other way round, a sensor could sit in `maintenance` with no repair behind it, and nothing would ever set it back.
- **The repair ID is deterministic.** If the turn fails after `engineering` started the workflow, the new `repairs` count wasn't saved, so the next hot reading asks for the same ID. `engineering` answers `409 {"error":"REPAIR_ALREADY_EXISTS"}` for a repair ID that is still running, and the actor counts that as started, so no second drone goes out.
- **One call at a time.** The actor handles one call at a time, so no second reading can arrive between the start of the repair and the switch to `maintenance`. The guard is the actor's own state.
- **The workflow calls the actor from an activity**, never from the workflow code. Dapr replays the workflow code, so a call made there would run again on every replay. `CompleteRepair` sets the same values every time, so a retried activity is safe too.

If nobody inspects, the workflow's timeout ends the repair as `ESCALATED` after 300 seconds, and `RestoreSensorActivity` still runs, so the sensor never stays in `maintenance`. You don't have to wait for it here.

## 8. Clean up

The repair has finished. Use the **curl** window to purge it while the apps still run:

```bash,run
dapr workflow purge repair-node-a2-1 -a engineering
```

If you left a repair waiting for its inspection, terminate it first with `dapr workflow terminate <repairId> -a engineering`. Otherwise the next `engineering` app you start picks it up again.

## 9. Stop the applications

Use the **Dapr CLI** window to stop both applications by pressing `Ctrl+C`.

---

The *Meridian* clears the Tessaly Drift with section A on one firmware version and every hot sensor able to call for its own repair. You've built a design that fits many systems: the actor notices, the workflow runs the process, and the actor's state keeps it from running twice. Captain Ilsa Varn wants a report before the next crossing, and Okafor hands that job to you.

## Your report to the captain

Here is what you did in this track:

1. **A thing and a process:** the hull sensor kept its current reading as an actor, and the self-test ran its steps as a workflow, ran to an end and kept its history.
2. **Crash halfway:** a power surge left the old rollout tool's fleet on two firmware versions, and the workflow rollout carried on after the restart and finished.
3. **The telemetry firehose:** 100 readings left 2 keys in the actor and 800 as workflows, so the readings stay in the actor.
4. **Waiting:** the hull repair needed a hand-written state machine as an actor, and straight-line code as a workflow that showed what it was waiting on.
5. **Better together:** a hot reading made the sensor start its own repair workflow, its state stopped a second one, and the workflow handed the sensor back.

And here is how to choose next time:

1. Does it have a start and an end? A **workflow**. Does it exist with an ID and get called over and over? An **actor**.
2. Must several steps all finish, even across crashes and deploys? A **workflow**.
3. Do many callers change the same thing at the same time? An **actor**.
4. Does it wait hours or days, for a timeout or for a person? A **workflow**. Recurring work for one entity, such as a heartbeat or a cleanup? An **actor reminder**.
5. Do you need to see where it is, pause it, terminate it or retry it? A **workflow**.
6. Many small, frequent, low-latency updates per entity? An **actor**.
7. A process that touches shared entities? **Both**: a workflow whose activities call actors.

Each tool only lost where it was the wrong shape for the job. Actors are right for things that exist and get called over and over, such as a sensor: they keep the current state cheaply and take one call at a time. Workflows are right for processes with steps, waits and an end, such as a rollout or a repair: they carry on after a crash and show where they are.

## Feedback and further learning

Congratulations! 🎉 You've completed the Dapr University Dapr Workflows and Actors learning track!

### Next steps

We have more opportunities for you to learn and share knowledge:

**Try another university track**
- [Dapr Workflow 101: workflow patterns and how to manage workflows](https://www.diagrid.io/university/dapr-workflow)
- [Dapr Actors: identity, turn-based concurrency, timers and reminders](https://www.diagrid.io/university/dapr-actors)

**Read the Dapr docs**
- [Dapr Workflow overview](https://v1-19.docs.dapr.io/developing-applications/building-blocks/workflow/workflow-overview/)
- [Dapr Actors overview](https://v1-19.docs.dapr.io/developing-applications/building-blocks/actors/actors-overview/)

**Try these Dapr tools**
- [Dapr Dev Dashboard](https://docs.diagrid.io/dapr-open-source/dapr-dev-dashboard/), a free & OSS companion tool for local Dapr development.
- [Dapr Ops Dashboard](https://docs.diagrid.io/dapr-open-source/dapr-ops-dashboard/), a free SaaS solution that automates the operational management of Dapr on Kubernetes.

**Join the community**
- Join the [Dapr Discord](https://diagrid.ws/dapr-discord) where thousands of developers share knowledge about Dapr. There are dedicated *#workflow*, *#agents* and language channels.
- Register for one of [our webinars](https://www.diagrid.io/webinars) to learn more about building reliable applications.

### Rate this track

Please rate this track so we can keep improving it, then click **Finish & Exit** to finish the lab 🚀.

<instruqt-feedback id="dapr-workflows-actors-feedback"></instruqt-feedback>

<instruqt-completion text="You've completed Dapr Workflows and Actors!"></instruqt-completion>
