# Turn-based concurrency

*Ship's log, stardate 47628.9.* The deck crew works the same cargo hold all at once, to get the ship loaded in time. Two of them can read the same count, add one each, and write the same number back, so crates go aboard that never reach the manifest. The quartermaster needs a count that survives the rush.

In this lab, you'll send 100 loads to one cargo hold at the same time, once through the actor and once without it, and see what Dapr's one-call-at-a-time rule protects you from, and what it costs. This hands-on lab takes about 7 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dapr Dev Dashboard** tab and look at the **Applications** page. If an application is running, for example `operations` from the previous lab, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Every demo in this track uses the app ID `operations`, and Dapr stores state per app ID, so each lab from here on starts by clearing the previous lab's data, with no app running. Use the **Dapr CLI** window to delete the `operations` keys from the Redis container that `dapr init` started, and the `LifeSupport` reminders, which the last lab creates, from the Dapr Scheduler:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL"
```

```bash,run
dapr scheduler delete-all actor/LifeSupport
```

## 1. Read, modify, write

Loading a crate is three steps: read the count, add one, write the count back. When two loads run at the same time, both can read the same count before either writes, and one load is lost. The more loads run at once, and the longer the gap between the read and the write, the more get lost.

An actor doesn't have this problem. Dapr runs one call at a time per actor ID: a call is a *turn*, and no other call to the same actor starts until the turn is over. This is *turn-based concurrency*. The calls to `hold-a` wait in line, so each one reads the count the previous one wrote.

![Without an actor, two loads both read 0 and both write 1, so the count ends at 1. With an actor, the calls to hold-a wait in line and take one turn at a time, so the count ends at 2.](https://www.diagrid.io/university-images/dapr-actors/2-loading-frenzy/turns-v1.png)

## 2. The loading frenzy

The **operations** console now has one more endpoint, `POST /holds/{holdId}/frenzy`, with two modes:

- `mode=actor` empties the hold, then makes 100 calls to `AddCrates(1)` on the hold's actor, all at once.
- `mode=direct` does the same 100 loads without an actor. It saves `0` under the key `frenzy-{holdId}` with the State API, then runs 100 tasks at once that each read the key, wait 20 milliseconds and save the value plus one. The wait stands for the real work a handler does between its read and its write, such as a price lookup or a validation call.

Both modes answer with the number of loads, `expected`, the count afterwards, `actual`, and `durationMs`, the time the 100 loads took.

Use the **Editor** tab to open the frenzy code of your language:

<details>
   <summary><b>.NET</b></summary>

Open `Program.cs` in the `dotnet/Demo2-LoadingFrenzy/Operations` folder and find the `/{holdId}/frenzy` endpoint. In actor mode, `Task.WhenAll` runs 100 `hold.AddCrates(1, ...)` calls at once. In direct mode, it runs 100 tasks that each call `GetStateAsync`, `Task.Delay(20)` and `SaveStateAsync`. Then open `CargoHoldActor.cs`: `AddCrates` has no lock and no retry.

</details>

<details>
   <summary><b>Python</b></summary>

Open `app.py` in the `python/demo2-loading-frenzy/operations` folder and find the `frenzy` endpoint. In actor mode, `asyncio.gather` runs 100 `hold.add_crates(1)` calls at once. In direct mode, it runs 100 tasks that each call `get_state`, `asyncio.sleep(0.02)` and `save_state`. Then open `actors.py`: `add_crates` has no lock and no retry.

</details>

<details>
   <summary><b>Java</b></summary>

Open `FrenzyController.java` in the `java/demo2-loading-frenzy/operations/src/main/java/io/diagrid/university/actors/operations` folder. In actor mode, `Flux.range(0, CALLS).flatMap(i -> hold.addCrates(1), CALLS)` runs 100 calls at once. In direct mode, each of the 100 runs reads the state, waits 20 milliseconds and saves it. Then open `CargoHoldActor.java`: `addCrates` has no lock and no retry.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `app.ts` in the `typescript/demo2-loading-frenzy/operations` folder and find the `/holds/:id/frenzy` route. In actor mode, `Promise.all` runs 100 `target.addCrates(1)` calls at once. In direct mode, it runs 100 `loadOneCrate` tasks that each call `readCounter`, `sleep(20)` and `server.client.state.save`. Then open `actors.ts`: `addCrates` has no lock and no retry.

</details>

## 3. Run the demo

Use the **Dapr CLI** window to go to the `actors` folder first:

```bash,run
cd /root/university-labs/actors
```

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo2-LoadingFrenzy* folder:

```bash,run
cd dotnet/Demo2-LoadingFrenzy
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo2-loading-frenzy* folder:

```bash,run
cd python/demo2-loading-frenzy
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo2-loading-frenzy* folder:

```bash,run
cd java/demo2-loading-frenzy
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo2-loading-frenzy* folder:

```bash,run
cd typescript/demo2-loading-frenzy
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

###

Wait until `operations` shows a green dot in the **Health** column on the **Applications** page of the **Dapr Dev Dashboard** before you continue.

## 4. Start the frenzy

Before you run them, predict the two answers. Both modes run the same read, add, write, 100 times at once.

Use the **curl** window to run the frenzy through the actor:

```bash,run
curl -s -X POST 'http://localhost:5401/holds/hold-a/frenzy?mode=actor' | jq
```

```json,nocopy
{
  "mode": "actor",
  "expected": 100,
  "actual": 100,
  "durationMs": 93
}
```

All 100 loads landed. Now run it without the actor:

```bash,run
curl -s -X POST 'http://localhost:5401/holds/hold-a/frenzy?mode=direct' | jq
```

```json,nocopy
{
  "mode": "direct",
  "expected": 100,
  "actual": 1,
  "durationMs": 53
}
```

Your `durationMs` values will differ. Run each command a few more times: `actor` stays at 100, and `direct` stays at 1, now and then 2. All 100 direct tasks read 0 before any task wrote, so every task wrote 0 + 1.

## 5. Both counts on the Dapr Dev Dashboard

Open the **Dapr Dev Dashboard** tab, go to the **Actors** page and select `CargoHold`, then `hold-a`. Its `crates` is `100`.

Now go to the **State** page. It lists the records of the state store; find the record with the key `frenzy-hold-a` and the app prefix `operations`. Its value is the `actual` of your last direct run, 1 or 2.

It's the same app and the same state store, and both counts went through the same read, add, write. The actor's count is right because Dapr ran its 100 calls one turn at a time; the other one had nothing to stop the writes from overwriting each other.

## 6. What a turn costs

Compare the two `durationMs` values. The actor mode is slower, because the 100 calls wait in line for `hold-a`. One actor ID can never do two things at once, however many copies of your app run. So a single, very busy actor is a bottleneck.

That tells you when actors fit: when your data splits into many small, independent units, such as holds, carts or devices, each with a modest number of calls. Don't use one actor for data that gets so many calls that they must run in parallel.

> [!NOTE]
> Without actors, the usual fixes for lost updates are an ETag (the State API's first-write-wins option: a write based on a stale read is refused, and the caller retries) or a distributed lock around the read and the write. Both work, but you write that code yourself. An actor gives you the same guarantee per ID without it.

## 7. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

A hundred loads at once all landed through the actor, because Dapr ran them one turn at a time, and nearly all of them got lost without it. The price of the turns was time: one busy actor is a queue.

## What's next?

In the next lab, a quartermaster actor moves crates between holds by calling the hold actors, and you'll call an actor straight from the Dapr Dev Dashboard.
