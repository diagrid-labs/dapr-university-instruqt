# Durable execution for AI agents

*Ship's log, stardate 47659.5.* Hull plating on deck 7 reports a fault, and the damage-control officer works the same three steps every time: read the sensor log, check power routing, order the repair. The officer is an AI agent, the power-routing check is slow, and anything from a deploy to a power cut can interrupt it halfway.

In this lab you'll set up what the rest of the track runs on: a Diagrid account, the Diagrid CLI logged in, a project and an agent. Nothing runs yet: you'll start the officer in the next lab. This hands-on lab takes about 7 minutes to complete.

## 1. Why an agent needs durable execution

An agent run is a loop. The model picks a tool, the tool runs, the result goes back to the model, and round it goes until the model has an answer. Every turn is a network call that takes seconds and costs money, and the model doesn't make the same choices twice.

Crash halfway through and a process that starts from the top pays for every model call it already made. Worse, it calls the tools again, and the tool that filed a repair order files a second one.

Diagrid, built on Dapr, turns that loop into a durable workflow. Each model turn and each tool call becomes a workflow activity, and Diagrid records the result of each one as it finishes. An interrupted run carries on from the last recorded step instead of from the beginning. What that gives you, in the order it matters here:

- **Durable.** A run survives a crash, a restart or a deploy. Steps that finished are not done again.
- **Verifiable.** Every run is kept step by step, with its inputs and outputs, so you can read what the agent actually did rather than reconstruct it from log lines.
- **Secure.** The agent is a named identity inside a project, and the project is the boundary around what that identity can reach.

> [!NOTE]
> **Diagrid never runs your agent code.** Your app runs where you run it (in this sandbox, on your laptop, in your cluster) and talks to Diagrid over its APIs. That's what `diagrid dev run` does in the next lab: it starts the app here and connects it to your project.

![Under 'Where you run it', the damage-control agent's app.py. Under 'Diagrid', the workflow history. `diagrid dev run` is the line between the two, and the agent code stays on your side of it.](https://www.diagrid.io/university-images/durable-agents/1-durable-agents/architecture-v2.png)

## 2. Sign in to Diagrid

This track runs against your own Diagrid account, so the first thing to do is get one.

Open the **Diagrid Console** tab. A cookie banner comes up over the page: deal with that first, or the sign-in and sign-up controls behind it won't respond.

- **If you already have a Diagrid account**, sign in. This step is done.
- **If you don't**, choose *Sign up* and create one with your email address, or with Google or GitHub.

The free plan is permanent, and a project with no activity for 7 days is deleted on its own, so there's nothing to clean up after this track.

Once you're signed in, the Console shows your organization. A new account has no projects in it yet; you'll create one in *4. Create a project*, below.

The **Diagrid Console** tab is a browser running inside this sandbox. If you'd rather use your own browser, open [https://catalyst.diagrid.io](https://catalyst.diagrid.io) in another tab and sign in there. Everything this track asks you to look at works the same way.

> [!IMPORTANT]
> **If you hit a problem signing up,** send me [an email](mailto:marc@diagrid.io) and we'll figure it out together.

## 3. Log the CLI in

The Diagrid CLI is already installed in this sandbox, so there's nothing to download. It isn't connected to your account yet, though, and every command from here on needs it to be.

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

The command for it is `diagrid login --no-browser`. On your own machine you'd run `diagrid login`, which opens a browser tab for you; this sandbox can't open one, so `--no-browser` prints a link and a code for you to confirm instead:

```text,nocopy
logging in to 'https://api.r1.diagrid.io/'...
Visit: https://login.diagrid.io/activate?user_code=XXXX-XXXX and confirm the code matches: XXXX-XXXX
Code confirmed? (Y/N)
```

That link takes you out of the lab, so here are the four steps first. Read them before you run anything, because once you've followed the link this page is behind another browser tab.

1. Click the link the terminal prints. It opens a tab in **your own browser, outside this lab**, not in the **Diagrid Console** tab.
2. Sign in there if you aren't already, with the account you used in *2. Sign in to Diagrid*.
3. Check that the code shown in the browser matches the code in the terminal, and click *Confirm*.
4. **Come back to this lab tab**, click in the **Diagrid CLI** window, and press `Y` followed by `Enter`.

> [!IMPORTANT]
> The last one of those four, coming back here, is the one people miss. The browser says you're confirmed, the terminal doesn't notice on its own, and a terminal that looks stuck is usually a terminal that is still asking. Come back here and answer it.

Now run it in the **Diagrid CLI** window, and work through the four steps above:

```bash,run
diagrid login --no-browser
```

Once you've answered, the CLI reports:

```text,nocopy
Using organization <ORG_NAME> (<ORG_ID>)
Successfully authenticated
```

Check it:

```bash,run
diagrid whoami
```

```text,nocopy
Organization: <ORG_NAME> (<ORG_ID>)
User: <USER_NAME> (<EMAIL>)
API: https://api.r1.diagrid.io
```

## 4. Create a project

A project is the boundary everything in this track lives inside. It holds the managed workflow store that makes your agent durable, the identities of the apps that connect to it, and the views in the Console where you'll read a run. One project is enough for the whole track.

```bash,run
diagrid project create meridian-repair --wait --use
```

`--wait` holds the terminal until the project is ready to use. `--use` makes it the project every later command works against, so you never have to name it again.

## 5. Create the agent

`damage-control` is the damage-control officer: the identity your app connects as, and the name the Console files its runs under.

```bash,run
diagrid agent create damage-control --wait
```

An agent here is an identity, not a running thing, so this command starts nothing and calls no model. The code that does the work is on disk in the sandbox, and you'll start it in the next lab.

## 6. Pick your framework

The damage-control officer comes in three versions: one built with CrewAI, one with LangGraph and one with Strands. Pick one now and stay with it. Every page from here gives you the same step in all three.

All three connect as the `damage-control` agent you just created. That is how they share one name, one port and one project, and why the commands on every page are the same whichever you pick. What differs is the code behind the name.

Use the **Editor** tab to look at the folders under `durable-agents`:

- CrewAI: `crewai`
- LangGraph: `langgraph`
- Strands: `strands`

**The lesson is the same in all three. The code is not.** Durable execution doesn't belong to any one framework, so what these four labs teach holds whichever you choose. But the three don't wrap the same things, and that shows: which part of the agent loop becomes a durable step differs between them. You'll see it in the code and in the step graph of a real run in the next lab.

Pick the one you'd reach for in your own work. If you have no preference, LangGraph is a fine place to start.

> [!IMPORTANT]
> **Changing your mind later costs you the runs you've made.** All three versions register as the same `damage-control` agent, which is what lets every page give you one set of commands — but it also means a second framework's runs land in the same list as the first's, told apart only by the framework in their workflow name. If you do want to switch, delete the agent and create it again first, so the next one starts from a clean registration:
>
> ```bash
> diagrid agent delete damage-control --wait --yes
> diagrid agent create damage-control --wait
> ```
>
> **The delete takes that agent's workflow runs with it.** Read anything in the Console you still want to see *before* you run it, not after. Moving between the two demos of the *same* framework needs none of this: that is the same framework under the same name, and labs 3 and 4 depend on the runs lab 2 leaves behind.

---

The officer has a name and somewhere to work; nothing has run yet. You created a Diagrid account, logged the CLI in, and created the project and the agent that the rest of this track uses.

## What's next?

In the next lab you'll start the officer against your own project, report the deck 7 fault, and watch it work through its three tools, then find that same run in the Console and read it step by step.
