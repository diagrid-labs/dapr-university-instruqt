# Timers and reminders

In this final lab, you'll give life support on deck 7 a timer and a reminder, restart the app, and see on the Dev Dashboard which of the two survives. This hands-on lab takes about 7 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dev Dashboard** tab and look at the **Applications** page. If an application is running, for example `operations` from the previous lab, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Then clear the state of earlier labs, as in the first lab. The second command matters most here: it removes any `LifeSupport` reminder left from an earlier attempt at this lab. Use the **Dapr CLI** window, with no app running:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL"
```

```bash,run
dapr scheduler delete-all actor/LifeSupport
```

## 1. Timers and reminders

An actor can schedule its own work, in two ways:

- A **timer** belongs to the actor while it's active. The sidecar calls the actor on the timer's schedule, and each call counts as activity, so the actor isn't deactivated while its timer runs. When the app stops, the timer is gone.
- A **reminder** is stored outside the app, as a job in the Dapr Scheduler, the same service that the Jobs API and Dapr Workflow use. It outlives the app: after a restart the Scheduler fires it again, and Dapr activates the actor to receive it.

The `LifeSupport` actor keeps the air breathable on one deck; each deck ID is an actor. `start` registers two things:

- `AirCheck`, a timer: first after 5 seconds, then every 5 seconds.
- `ScrubberCycle`, a reminder: first after 10 seconds, then every 10 seconds.

![The AirCheck timer fires every 5 seconds and the ScrubberCycle reminder, stored in the Dapr Scheduler, fires every 10 seconds. Both reach LifeSupport deck-7 in the operations app through its Dapr sidecar.](https://github.com/diagrid-labs/dapr-university-instruqt/blob/dapr-actors-a1-feedback/dapr-actors/4-life-support/images/timer-reminder.png?raw=true)

Each one adds to a counter in the actor's state, `airChecks` and `scrubberCycles`. `stop` unregisters both. The app has three endpoints: `POST /life-support/{deckId}/start`, `POST /life-support/{deckId}/stop` and `GET /life-support/{deckId}`, which reads the two counters.

Use the **Editor** tab to open the `LifeSupport` actor of your language:

<details>
   <summary><b>.NET</b></summary>

Open `LifeSupportActor.cs` in the `dotnet/Demo4-LifeSupport/Operations` folder. `Start` registers the timer with `timers.ScheduleAsync(...)`, which names the method to call, `AirCheck`, and the reminder with `reminders.ScheduleAsync(...)`. Dapr calls the method with the reminder's name, `ScrubberCycle`.

</details>

<details>
   <summary><b>Python</b></summary>

Open `actors.py` in the `python/demo4-life-support/operations` folder. `start` calls `self.register_timer(...)` with the callback `air_check`, and `self.register_reminder(...)`. Every reminder arrives in `receive_reminder`, with the reminder's name.

</details>

<details>
   <summary><b>Java</b></summary>

Open `LifeSupportActor.java` in the `java/demo4-life-support/operations/src/main/java/io/diagrid/university/actors/operations` folder. `start` calls `registerActorTimer("AirCheck", "airCheck", ...)` and `registerReminder(...)`. Every reminder arrives in `receiveReminder`, with the reminder's name.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `actors.ts` in the `typescript/demo4-life-support/operations` folder. `start` calls `this.registerActorTimer(...)` with the callback `airCheck`, and `this.registerActorReminder(...)`. Every reminder arrives in `receiveReminder`.

</details>

## 2. Run the demo

Use the **Dapr CLI** window to go to the `actors` folder first:

```bash,run
cd /root/university-labs/actors
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder of your language: `Demo4-LifeSupport` for .NET, `demo4-life-support` for Python, Java and TypeScript. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo4-LifeSupport* folder:

```bash,run
cd dotnet/Demo4-LifeSupport
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo4-life-support* folder:

```bash,run
cd python/demo4-life-support
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo4-life-support* folder:

```bash,run
cd java/demo4-life-support
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo4-life-support* folder:

```bash,run
cd typescript/demo4-life-support
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

###

> [!IMPORTANT]
> Wait until the application is running before continuing. The Java application can take a little longer to start.
>
> Open the **Dev Dashboard** tab and check the application health on the **Applications** page: `operations` is ready when the **Health** column shows a green dot. You can also inspect the output of the **Dapr CLI** window.

## 3. Start life support on deck 7

Use the **curl** window to start deck 7:

```bash,run
curl -s -o /dev/null -w '%{http_code}\n' -X POST http://localhost:5401/life-support/deck-7/start
```

```text,nocopy
202
```

Wait about 20 seconds, then read the counters:

```bash,run
curl -s http://localhost:5401/life-support/deck-7 | jq
```

```json,nocopy
{
  "deckId": "deck-7",
  "airChecks": 4,
  "scrubberCycles": 2
}
```

Your counts will be higher if you waited longer. Run the command again after a few seconds: both counters keep going up, and you didn't call the deck in between. The deck isn't deactivated after 15 seconds either, because each air check counts as activity.

## 4. See what is scheduled

Open the **Dev Dashboard** tab, go to the **Actors** page and select `LifeSupport`, then `deck-7`. The actor page shows:

- the **State** entries `airChecks` and `scrubberCycles`, going up as the page refreshes;
- under **Timers**, `AirCheck`, with a **Period** of `@every 5s`;
- under **Reminders**, `ScrubberCycle`, with a **Period** of `@every 10s`.

The sidecar lists the same through its actor API. Use the **curl** window:

```bash,run
curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/timers | jq '.timers | map({name, period})'
```

```json,nocopy
[
  {
    "name": "AirCheck",
    "period": "@every 5s"
  }
]
```

```bash,run
curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/reminders | jq '.reminders | map({name, period})'
```

```json,nocopy
[
  {
    "name": "ScrubberCycle",
    "period": "@every 10s"
  }
]
```

The sidecar answers with an object that holds the list, `{"timers":[...]}` and `{"reminders":[...]}`, and the `jq` filter shows the name and period of each entry. The reminder is also a job in the Dapr Scheduler. The **Dapr CLI** window is busy running the app, so use the **curl** window to list the Scheduler's jobs:

```bash,run
dapr scheduler list | grep LifeSupport
```

```text,nocopy
actor/LifeSupport/deck-7/ScrubberCycle   -21.38s   2   -1.38s
```

The job name is the actor type, the actor ID and the reminder name. The timer isn't there: the Scheduler only holds reminders.

## 5. Restart the app

> [!IMPORTANT]
> Don't run the clean start of *Before you start* in this step. This step is about what survives a restart.

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`, and wait until the prompt is back. Then start it again, from the same folder:

```bash,run
dapr run -f .
```

Wait until `operations` is running again, and don't call deck 7 yet. Within about 10 seconds the reminder fires into the new process: Dapr activates the deck to receive it. Look at the actor page of `deck-7` on the **Dev Dashboard** again:

- **Timers** is empty. The timer lived in the old process, and nothing brought it back.
- **Reminders** still lists `ScrubberCycle`. It lived in the Scheduler.
- `scrubberCycles` keeps going up, and `airChecks` stays where it was before the restart.

![Before the restart, deck-7 has the AirCheck timer and the ScrubberCycle reminder. After the restart, the timer is gone, and the Scheduler, where the reminder was stored, fires ScrubberCycle again.](https://github.com/diagrid-labs/dapr-university-instruqt/blob/dapr-actors-a1-feedback/dapr-actors/4-life-support/images/restart.png?raw=true)

Check it with the **curl** window, twice, a few seconds apart:

```bash,run
curl -s http://localhost:5401/life-support/deck-7 | jq
```

The sidecar agrees. Its list of timers is empty now, and the reminder is still there:

```bash,run
curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/timers | jq '.timers | map({name, period})'
```

```json,nocopy
[]
```

```bash,run
curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/reminders | jq '.reminders | map({name, period})'
```

```json,nocopy
[
  {
    "name": "ScrubberCycle",
    "period": "@every 10s"
  }
]
```

## 6. Stop life support

Use the **curl** window to stop deck 7:

```bash,run
curl -s -o /dev/null -w '%{http_code}\n' -X POST http://localhost:5401/life-support/deck-7/stop
```

```text,nocopy
204
```

The actor page of `deck-7` on the **Dev Dashboard** now lists no timers and no reminders, and `dapr scheduler list` no longer shows the `ScrubberCycle` job. Nothing fires any more.

Use a timer for work that only matters while the actor is active, such as a periodic check of something it holds in memory. Use a reminder for work that must happen even if the app restarts, such as a deadline or a recurring job. A reminder that you don't stop keeps firing, across restarts, until you unregister it: that is why every lab in this track started by deleting the `LifeSupport` reminders.

## 7. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

The timer stopped with the app, and the reminder came back by itself after the restart, because the Dapr Scheduler held it. The actor's state survived both.

Here is what you did in this track:

1. **Actor identity and lifecycle:** each cargo hold was its own actor with its own state, and you watched Dapr activate and deactivate the holds on the Dev Dashboard.
2. **Turn-based concurrency:** 100 loads at once all landed through the actor and almost all got lost without it, and you saw what the turns cost.
3. **Actors calling actors:** the quartermaster moved crates by calling the hold actors, a refusal came back as a result value, and you called a hold from the Dev Dashboard.
4. **Timers and reminders:** a timer and a reminder counted on deck 7, and only the reminder survived a restart.

## Feedback and further learning

Congratulations! 🎉 You've completed the Dapr University Dapr Actors learning track!

### Next steps

We have more opportunities for you to learn and share knowledge:

**Try another university track**
- [Dapr Workflow: durable execution for reliable distributed applications](https://www.diagrid.io/university/dapr-workflow)
- [Dapr Agents: build LLM-powered applications with tools and workflows](https://www.diagrid.io/university/dapr-agents)

**Try these Dapr tools**
- [Dapr Dev Dashboard](https://docs.diagrid.io/dapr-open-source/dapr-dev-dashboard/), a free & OSS companion tool for local Dapr development.
- [Dapr Ops Dashboard](https://docs.diagrid.io/dapr-open-source/dapr-ops-dashboard/), a free SaaS solution that automates the operational management of Dapr on Kubernetes.

**Join the community**
- Join the [Dapr Discord](https://diagrid.ws/dapr-discord) where thousands of developers share knowledge about Dapr. There are dedicated *#workflow*, *#agents* and language channels.
- Register for one of [our webinars](https://www.diagrid.io/webinars) to learn more about building reliable applications.

### Rate this track

Please rate this track so we can keep improving it, then click **Finish & Exit** to finish the lab 🚀.

<instruqt-feedback id="dapr-actors-feedback"></instruqt-feedback>

<instruqt-completion text="You've completed Dapr Actors!"></instruqt-completion>
