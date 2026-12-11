# Actor identity and lifecycle

*Ship's log, stardate 47628.4.* The *Meridian* is docked at Calder Station, taking on cargo before a long run out. The quartermaster wants a running count for every cargo hold. Each hold should keep its own, and nothing should have to stay open between loads.

In this lab, you'll load crates into the cargo holds of a starship, where every hold is its own Dapr actor, and watch on the Dapr Dev Dashboard how Dapr activates the holds and puts them away again. This hands-on lab takes about 6 minutes to complete.

## 1. What is an actor?

Some state belongs to one thing: a cargo hold, a shopping cart, a sensor. A Dapr *actor* is a small object for one such thing. It has an ID, it has its own state, and Dapr runs its calls one at a time.

You never create an actor yourself. Your app asks the Dapr SDK for a *proxy* with an actor type and an ID, such as `CargoHold` and `hold-a`, and calls a method on it. The call goes to the Dapr sidecar, and Dapr finds the actor. If the actor isn't in memory, Dapr *activates* it first: it creates the object in your app, and the actor reads its state from the state store. When the actor has had no calls for a while, Dapr *deactivates* it and drops it from memory. Its state stays in the store. Because an actor always exists in this sense, and is only in memory while it's used, Dapr actors are called *virtual actors*.

![A call activates hold-a and puts it in memory; after 15 seconds without a call, Dapr deactivates it. Its crates stay in statestore the whole time.](https://www.diagrid.io/university-images/dapr-actors/1-cargo-holds/lifecycle-v1.png)

The **operations** console runs the ship's cargo holds, a quartermaster who moves crates between them, and life support on the decks. Each of them is an actor. In this lab you'll start with the cargo holds.

## 2. The cargo hold actor

Use the **Editor** tab and open the demo folder of your language:

- .NET: `dotnet/Demo1-CargoHolds`
- Python: `python/demo1-cargo-holds`
- Java: `java/demo1-cargo-holds`
- TypeScript: `typescript/demo1-cargo-holds`

The folder holds one app, `operations`, which listens on port 5401.

`CargoHold` is the actor type. Each hold ID is one actor of that type with one piece of state, `crates`: the number of crates in the hold. One method adds crates and one reads them. The app also has two HTTP endpoints, `POST /holds/{holdId}/crates` and `GET /holds/{holdId}`, which call those two methods through a proxy.

<details>
   <summary><b>.NET</b></summary>

Open `CargoHoldActor.cs` in the `dotnet/Demo1-CargoHolds/Operations` folder. `AddCrates` reads `crates` with `State.GetOrCreateAsync("crates", () => 0, ...)` and adds the count. `OnActivateAsync` and `OnDeactivateAsync` log when Dapr activates and deactivates a hold.

Open `Program.cs`. The endpoint gets a proxy with `proxies.Create<ICargoHold>(ActorId.Create(holdId), "CargoHold")`, and `options.ActorIdleTimeout = TimeSpan.FromSeconds(15)` sets how long a hold can be idle before Dapr deactivates it.

</details>

<details>
   <summary><b>Python</b></summary>

Open `actors.py` in the `python/demo1-cargo-holds/operations` folder. `add_crates` reads `crates` from the state manager, adds the count and sets it again with `self._state_manager.set_state("crates", total)`. `_on_activate` and `_on_deactivate` log when Dapr activates and deactivates a hold.

Open `app.py`. The endpoint gets a proxy with `ActorProxy.create("CargoHold", ActorId(hold_id), CargoHoldInterface)`, and `actor_idle_timeout=timedelta(seconds=15)` sets how long a hold can be idle before Dapr deactivates it.

</details>

<details>
   <summary><b>Java</b></summary>

Open `CargoHoldActor.java` in the `java/demo1-cargo-holds/operations/src/main/java/io/diagrid/university/actors/operations` folder. `addCrates` reads `crates` from the state manager and adds the count. `onActivate` and `onDeactivate` log when Dapr activates and deactivates a hold.

Open `ActorProxies.java`: the controller gets a proxy with `new ActorProxyBuilder<>(CargoHold.class, actorClient)` and `.build(new ActorId(holdId))`. In `ActorRegistrations.java`, `setActorIdleTimeout(Duration.ofSeconds(15))` sets how long a hold can be idle before Dapr deactivates it.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `actors.ts` in the `typescript/demo1-cargo-holds/operations` folder. `addCrates` reads `crates` from the state manager, adds the count and sets it again with `this.getStateManager<number>().setState("crates", now)`. `onActivate` and `onDeactivate` log when Dapr activates and deactivates a hold.

Open `app.ts`. The endpoint gets a proxy with `holds.build(new ActorId(id))` from an `ActorProxyBuilder`, and `actorIdleTimeout: "15s"` sets how long a hold can be idle before Dapr deactivates it.

</details>

There is no `new CargoHold` anywhere in the code. The proxy only names the actor type and the ID. Dapr decides where the actor runs, not your code.

![In the operations app, the proxy sends the call to the Dapr sidecar, and the sidecar delivers it to the actor CargoHold hold-a. The sidecar keeps the actor state in statestore.](https://www.diagrid.io/university-images/dapr-actors/1-cargo-holds/architecture-v1.png)

## 3. Run the demo

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Dapr CLI** window to go to the `actors` folder first. The terminal stays in whatever folder it was in when you move between labs, so this makes sure the commands below start from the right place:

```bash,run
cd /root/university-labs/actors
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder of your language: `Demo1-CargoHolds` for .NET, `demo1-cargo-holds` for Python, Java and TypeScript. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo1-CargoHolds* folder:

```bash,run
cd dotnet/Demo1-CargoHolds
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo1-cargo-holds* folder:

```bash,run
cd python/demo1-cargo-holds
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo1-cargo-holds* folder:

```bash,run
cd java/demo1-cargo-holds
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo1-cargo-holds* folder:

```bash,run
cd typescript/demo1-cargo-holds
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

If the app fails because `tsx` or a package is not found, the sandbox is still installing the packages. Wait a few seconds and run `dapr run -f .` again.

</details>

###

> [!NOTE]
> When the app starts, the Editor shows a popup saying *Your application running on port `<number>` is available*. In .NET it can show twice, because the .NET app also listens on port 5402, where its sidecar sends the actor calls. Close the popup, or click the settings gear to dismiss it. There is no UI to open, so don't click *Open in Browser*.

> [!IMPORTANT]
> Wait until the application is running before continuing. The Java application can take a little longer to start.
>
> Open the **Dapr Dev Dashboard** tab and check the application health on the **Applications** page: `operations` is ready when the **Health** column shows a green dot. You can also inspect the output of the **Dapr CLI** window.

## 4. Load two holds

Open the **Dapr Dev Dashboard** tab and go to the **Actors** page, before you call the holds. It lists the actor type `CargoHold`, hosted by `operations`, with **0** in the **Active** column: no hold has had a call yet. Keep this page open while you run the commands below. It refreshes by itself every few seconds.

Use the **curl** window to load 5 crates into `hold-a`:

```bash,run
curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 5}' | jq
```

```json,nocopy
{
  "holdId": "hold-a",
  "crates": 5
}
```

The **Active** count of `CargoHold` goes to **1**: Dapr activated `hold-a` for this call.

Load 3 more into `hold-a`, and 2 into `hold-b`:

```bash,run
curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 3}' | jq
```

```bash,run
curl -s -X POST http://localhost:5401/holds/hold-b/crates -H 'Content-Type: application/json' -d '{"count": 2}' | jq
```

`hold-a` answers `"crates": 8` and `hold-b` answers `"crates": 2`. The code is one class, but each ID is its own actor with its own state.

The **Active** count of `CargoHold` is now **2**: `hold-a` and `hold-b` are in memory. Keep watching the page without calling the holds. About 15 seconds after the last call, the count drops back to **0**: Dapr deactivated both holds and dropped them from the app's memory.

## 5. Look at the hold details

On the **Actors** page of the **Dapr Dev Dashboard**, select `CargoHold`. The actor type page lists the two actor IDs, `hold-a` and `hold-b`. They are still listed, even though Dapr deactivated them.

Select `hold-a`. Its **State** section has one entry, `crates`, with the value `8`: deactivation doesn't touch the state.

To see where that value lives in the state store, go to the **State** page. It lists the records of the state store with their full keys. The record for the `crates` of `hold-a` has this key:

- Python, Java and TypeScript: `operations||CargoHold||hold-a||crates`
- .NET: `operations||actors-next:CargoHold:hold-a:crates`

The key is the app ID, the actor type, the actor ID and the state name. Actor state is ordinary keys in your state store, the Redis container that `dapr init` started. The component in the `resources` folder of your language, `statestore.yaml`, has one extra line, `actorStateStore: "true"`, which makes it the store where the sidecar keeps actor state.

> [!NOTE]
> The .NET SDK, `Dapr.Actors.Next`, saves actor state through the regular State API with its own key format, and wraps each value in a small JSON envelope that records how it was serialized. The Dapr Dev Dashboard shows the value inside the envelope, `8`, as it does for the other languages.

## 6. Activate a hold again

Go back to the **Actors** page of the **Dapr Dev Dashboard**. The **Active** count of `CargoHold` is **0**. Keep this page open, and use the **curl** window to read `hold-a`:

```bash,run
curl -s http://localhost:5401/holds/hold-a | jq
```

```json,nocopy
{
  "holdId": "hold-a",
  "crates": 8
}
```

The call activated `hold-a` again, and the **Active** count on the **Actors** page goes back to **1**. The hold read its 8 crates back from the state store. The app also logs every activation and deactivation, as `operations CargoHold hold-a activated` and `operations CargoHold hold-a deactivated`; you can find those lines on the **Logs** page of the **Dapr Dev Dashboard**.

## 7. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

Each cargo hold was its own actor with its own state. Dapr activated the holds on their first call, deactivated them when they were idle, and kept their state in the state store the whole time.

## What's next?

In the next lab you'll send 100 loads to one hold at the same time, once through the actor and once without it, and see why it matters that Dapr runs an actor's calls one at a time.
