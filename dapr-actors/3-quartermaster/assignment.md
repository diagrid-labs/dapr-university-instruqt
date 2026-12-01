# Actors calling actors

In this lab, a quartermaster actor moves crates between cargo holds by calling the hold actors, and you'll call a hold yourself from the Dev Dashboard. This hands-on lab takes about 8 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. Open the **Dev Dashboard** tab and look at the **Applications** page. If an application is running, for example `operations` from the previous lab, use the **Dapr CLI** window to stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Then clear the state of earlier labs, as in the first lab. `hold-a` still has the 100 crates of the previous lab. Use the **Dapr CLI** window, with no app running:

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL"
```

```bash,run
dapr scheduler delete-all actor/LifeSupport
```

## 1. The quartermaster

The *ISV Meridian* has one quartermaster: the actor type `Quartermaster` with the ID `meridian`. It moves crates from one hold to another. To do that, it calls two `CargoHold` actors through proxies, the same way the app's endpoints call actors: first `RemoveCrates` on the hold it takes from, then `AddCrates` on the hold it adds to. Each of those calls is a turn on the hold it calls, and the transfer itself is a turn on the quartermaster.

![POST /transfers calls the Quartermaster actor meridian, which counts the transfer, calls RemoveCrates on CargoHold hold-a first and then AddCrates on CargoHold hold-b.](https://github.com/diagrid-labs/dapr-university-instruqt/blob/dapr-actors-a1-feedback/dapr-actors/3-quartermaster/images/transfer.png?raw=true)

The app keeps the endpoints of the first lab, so you can load holds, and adds two:

- `POST /transfers` calls `Transfer` on the quartermaster, with a body such as `{"from": "hold-a", "to": "hold-b", "count": 10}`.
- `GET /quartermaster` reads how many transfers succeeded.

When the hold to take from has too few crates, `RemoveCrates` says so in its *result*: `ok` is `false` and the reason is `INSUFFICIENT_CRATES`. The quartermaster stops there and returns the refusal, and the endpoint answers `409`. The refusal is a return value, not an exception, because an exception loses its type on the way back through the sidecar.

Use the **Editor** tab to open the quartermaster of your language:

<details>
   <summary><b>.NET</b></summary>

Open `QuartermasterActor.cs` in the `dotnet/Demo3-Quartermaster/Operations` folder. `Transfer` gets proxies for both holds with `proxies.Create<ICargoHold>(...)`, calls `from.RemoveCrates(...)` and, when that worked, `to.AddCrates(...)`. A refusal comes back as `new TransferResult(Ok: false, ...)`. In `Program.cs`, the `/transfers` endpoint turns `!result.Ok` into `TypedResults.Conflict`.

</details>

<details>
   <summary><b>Python</b></summary>

Open `actors.py` in the `python/demo3-quartermaster/operations` folder. `Quartermaster.transfer` gets proxies for both holds with `ActorProxy.create("CargoHold", ...)`, calls `remove_crates` and, when that worked, `add_crates`. `CargoHold.remove_crates` returns `{"ok": False, ..., "reason": INSUFFICIENT_CRATES}` for a refusal. In `app.py`, the `transfer` endpoint turns it into a `409`.

</details>

<details>
   <summary><b>Java</b></summary>

Open `QuartermasterActor.java` in the `java/demo3-quartermaster/operations/src/main/java/io/diagrid/university/actors/operations` folder. `transfer` calls `from.removeCrates(...)` and, when that worked, `to.addCrates(...)`. In `TransferController.java`, a result that isn't `ok()` becomes a `TransferRefusedException`, which `ApiErrors.java` turns into a `409`.

</details>

<details>
   <summary><b>TypeScript</b></summary>

Open `actors.ts` in the `typescript/demo3-quartermaster/operations` folder. `Quartermaster.transfer` calls `from.removeCrates(...)` and, when that worked, `to.addCrates(...)`. In `app.ts`, the `/transfers` route answers a refusal with `res.status(409)`.

</details>

## 2. Run the demo

Use the **Dapr CLI** window to go to the `actors` folder first:

```bash,run
cd /root/university-labs/actors
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder of your language: `Demo3-Quartermaster` for .NET, `demo3-quartermaster` for Python, Java and TypeScript. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

<details>
   <summary><b>.NET</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *dotnet/Demo3-Quartermaster* folder:

```bash,run
cd dotnet/Demo3-Quartermaster
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Python</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *python/demo3-quartermaster* folder:

```bash,run
cd python/demo3-quartermaster
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>Java</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *java/demo3-quartermaster* folder:

```bash,run
cd java/demo3-quartermaster
```

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

</details>

<details>
   <summary><b>TypeScript</b></summary>

Use the **Dapr CLI** window to run the commands.

Navigate to the *typescript/demo3-quartermaster* folder:

```bash,run
cd typescript/demo3-quartermaster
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

## 3. Move crates

Use the **curl** window to load 10 crates into `hold-a`:

```bash,run
curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 10}' | jq
```

Ask the quartermaster to move all 10 to `hold-b`:

```bash,run
curl -s -X POST http://localhost:5401/transfers -H 'Content-Type: application/json' -d '{"from": "hold-a", "to": "hold-b", "count": 10}' | jq
```

```json,nocopy
{
  "transfers": 1,
  "from": {
    "holdId": "hold-a",
    "crates": 0
  },
  "to": {
    "holdId": "hold-b",
    "crates": 10
  }
}
```

Read both holds and the quartermaster:

```bash,run
curl -s http://localhost:5401/holds/hold-a | jq
```

```bash,run
curl -s http://localhost:5401/holds/hold-b | jq
```

```bash,run
curl -s http://localhost:5401/quartermaster | jq
```

`hold-a` has 0 crates, `hold-b` has 10, and the quartermaster counts 1 transfer. `hold-b` had never been called before: the quartermaster's call activated it.

`hold-a` is empty now. Run the same transfer again:

```bash,run
curl -s -X POST http://localhost:5401/transfers -H 'Content-Type: application/json' -d '{"from": "hold-a", "to": "hold-b", "count": 10}' | jq
```

```json,nocopy
{
  "error": "INSUFFICIENT_CRATES"
}
```

The status of this answer is `409`. `hold-a` refused, the quartermaster passed the refusal on, and nothing moved: the quartermaster still counts 1 transfer.

## 4. Both actor types on the Dev Dashboard

Open the **Dev Dashboard** tab and go to the **Actors** page. It now lists two actor types hosted by `operations`: `CargoHold` and `Quartermaster`. Their **Active** counts drop to 0 about 15 seconds after the last call, as in the first lab; the state stays.

Select `CargoHold` and then `hold-a` and `hold-b`: their `crates` are `0` and `10`. Go back to the **Actors** page, select `Quartermaster` and then `meridian`: its state, `transfers`, is `1`. Each actor keeps its own state, also when one actor changes another one's state by calling it.

## 5. Call a hold from the Dev Dashboard

You don't need an endpoint in your app to call an actor: the Dapr sidecar has an HTTP API for it, and the Dev Dashboard uses it. Go to the actor page of `hold-b` (**Actors**, `CargoHold`, `hold-b`) and click **Invoke**. In the dialog, the **Actor ID** is `hold-b`. Leave the **HTTP verb** at `POST` and the **Body** empty, and enter the method name of your language in **Method**:

<details>
   <summary><b>.NET</b></summary>

`GetCrates`

</details>

<details>
   <summary><b>Python</b></summary>

`get_crates`

</details>

<details>
   <summary><b>Java</b></summary>

`getCrates`

</details>

<details>
   <summary><b>TypeScript</b></summary>

`getCrates`

</details>

Click **Invoke**. The dialog shows the **Status** `200` and the answer, `10`. The method name is the name your SDK registers for the method, which is why it follows each language's own naming style. The call is a turn on `hold-b` like any other.

## 6. Ten transfers at once

Load `hold-a` with 10 crates again, then start ten 1-crate transfers at the same time. Use the **curl** window:

```bash,run
curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 10}' | jq
```

```bash,run
for i in $(seq 1 10); do curl -s -o /dev/null -X POST http://localhost:5401/transfers -H 'Content-Type: application/json' -d '{"from": "hold-a", "to": "hold-b", "count": 1}' & done; wait
```

Read the holds and the quartermaster again with the three `curl` commands of section 3, or on the **Dev Dashboard**: `hold-a` has 0 crates, `hold-b` has 20, and the quartermaster counts 11 transfers. No crate was lost or counted twice. The quartermaster takes one transfer at a time, and so does each hold.

> [!NOTE]
> Two things actors don't give you:
>
> - **No transactions across actors.** Each actor is consistent with itself, not with other actors. If `AddCrates` on `hold-b` failed after `RemoveCrates` on `hold-a` succeeded, the crates would be gone: nothing rolls back the remove. A process that must undo earlier steps when a later one fails belongs in Dapr Workflow.
> - **No calling back.** A hold never calls the quartermaster. While the quartermaster waits for a hold, its own turn is still running, so a call from the hold back into the quartermaster would wait for that turn to end, while the turn waits for the hold: a deadlock. Dapr's *reentrancy* setting allows such a call back; these demos don't use it.

## 7. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

The quartermaster actor moved crates by calling the hold actors, each call a turn on the hold. A refusal came back as a result value, and ten transfers at once still added up.

## What's next?

In the last lab you'll give life support on deck 7 a timer and a reminder, restart the app, and see which of the two survives.
