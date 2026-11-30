# Actor identity and lifecycle

In this lab, you'll load crates into the cargo holds of a starship, where every hold is its own Dapr actor, and watch on the Dev Dashboard how Dapr activates the holds and puts them away again. This hands-on lab takes about 6 minutes to complete.

## Before you start

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dev Dashboard** tab and look at the **Applications** page. If an application is running, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Every lab in this track runs the same app, `operations`, and Dapr keeps an actor's state and reminders per app. Crates loaded in an earlier lab, or in an earlier attempt at this one, would still be there and change the numbers you see. Use the **Dapr CLI** window to clear them, with no app running:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL"
```

```bash,run
dapr scheduler delete-all actor/LifeSupport
```

The first command deletes the keys of the `operations` app from the Redis container that `dapr init` started, and only those. The second deletes the reminders of the last lab from the Dapr Scheduler. Each lab starts with these two commands.

## 1. What is an actor?

Some state belongs to one thing: a cargo hold, a shopping cart, a sensor. A Dapr *actor* is a small object for one such thing. It has an ID, it has its own state, and Dapr runs its calls one at a time.

You never create an actor yourself. Your app asks the Dapr SDK for a *proxy* with an actor type and an ID, such as `CargoHold` and `hold-a`, and calls a method on it. The call goes to the Dapr sidecar, and Dapr finds the actor. If the actor isn't in memory, Dapr *activates* it first: it creates the object in your app, and the actor reads its state from the state store. When the actor has had no calls for a while, Dapr *deactivates* it and drops it from memory. Its state stays in the store. Because an actor always exists in this sense, and is only in memory while it's used, Dapr actors are called *virtual actors*.

The demos in this track tell one story. The **operations** console of the starship *ISV Meridian* runs the ship's cargo holds, a quartermaster who moves crates between them, and life support on the decks. Each of them is an actor. In this lab you'll start with the cargo holds.

## 2. The cargo hold actor

Use the **Editor** tab and open the demo folder of your language: `dotnet/Demo1-CargoHolds`, `python/demo1-cargo-holds`, `java/demo1-cargo-holds` or `typescript/demo1-cargo-holds`. It holds one app, `operations`, which listens on port 5401.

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

## 3. Run the demo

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
> Open the **Dev Dashboard** tab and check the application health on the **Applications** page: `operations` is ready when the **Health** column shows a green dot. You can also inspect the output of the **Dapr CLI** window.

The **Dapr CLI** window should show this line when the sidecar has started, followed by your application's logs:

```text,nocopy
ℹ️  Started Dapr with app id "operations". HTTP Port: 3540. gRPC Port: 50340
```

## 4. Load two holds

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

Load 3 more into `hold-a`, and 2 into `hold-b`:

```bash,run
curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 3}' | jq
```

```bash,run
curl -s -X POST http://localhost:5401/holds/hold-b/crates -H 'Content-Type: application/json' -d '{"count": 2}' | jq
```

`hold-a` answers `"crates": 8` and `hold-b` answers `"crates": 2`. The code is one class, but each ID is its own actor with its own state.

## 5. See the holds on the Dev Dashboard

Open the **Dev Dashboard** tab and go to the **Actors** page. It lists the actor type `CargoHold`, hosted by `operations`, with **2** in the **Active** column: `hold-a` and `hold-b` are in memory right now. The page refreshes by itself every few seconds. Be quick: about 15 seconds after the last call, the count drops to 0. If it already shows 0, that's what section 6 is about, and you can carry on.

Select `CargoHold`. The actor type page lists the two actor IDs, `hold-a` and `hold-b`.

Select `hold-a`. Its **State** section has one entry, `crates`, with the value `8`, and the **Key** column shows where that value lives in the state store:

- Python, Java and TypeScript: `operations||CargoHold||hold-a||crates`
- .NET: `operations||actors-next:CargoHold:hold-a:crates`

The key is the app ID, the actor type, the actor ID and the state name. Actor state is ordinary keys in your state store, the Redis container that `dapr init` started. The component in the `resources` folder of your language, `statestore.yaml`, has one extra line, `actorStateStore: "true"`, which makes it the store where the sidecar keeps actor state.

> [!NOTE]
> The .NET SDK, `Dapr.Actors.Next`, saves actor state through the regular State API with its own key format, and wraps each value in a small JSON envelope that records how it was serialized. The Dev Dashboard shows the value inside the envelope, `8`, as it does for the other languages.

## 6. Deactivation

Now wait, and don't call the holds. Keep the **Actors** page of the **Dev Dashboard** open. About 15 seconds after their last call, the **Active** count of `CargoHold` drops to **0**: Dapr deactivated both holds and dropped them from the app's memory.

Select `CargoHold` and then `hold-a` again. Both holds are still listed, and `crates` is still `8`: deactivation doesn't touch the state.

Use the **curl** window to read `hold-a`:

```bash,run
curl -s http://localhost:5401/holds/hold-a | jq
```

```json,nocopy
{
  "holdId": "hold-a",
  "crates": 8
}
```

The call activated `hold-a` again, and the **Active** count on the **Actors** page goes back to **1**. The hold read its 8 crates back from the state store. The app also logs every activation and deactivation, as `operations CargoHold hold-a activated` and `operations CargoHold hold-a deactivated`; you can find those lines on the **Logs** page of the **Dev Dashboard**.

## 7. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

Each cargo hold was its own actor with its own state. Dapr activated the holds on their first call, deactivated them when they were idle, and kept their state in the state store the whole time.

## What's next?

In the next lab you'll send 100 loads to one hold at the same time, once through the actor and once without it, and see why it matters that Dapr runs an actor's calls one at a time.
