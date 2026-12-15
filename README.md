# Dapr University Tracks

This repo contains content and configuration for the Dapr University tracks hosted with Instruqt. Each track is a self-paced, browser-based learning experience that teaches a specific area of Dapr (workflow, agents, .NET Aspire integration, Diagrid, and Dapr fundamentals) through hands-on challenges. The repository is the source of truth for the track definitions, challenge instructions, setup scripts, and assignment code that Instruqt renders for learners.

You can access the Dapr University lessons here: https://www.diagrid.io/dapr-university

## Prerequisites

The tracks are designed to be consumed through the [Dapr University](https://www.diagrid.io/dapr-university) site — no local installation is required by learners. To preview or edit a track locally you need an [Instruqt](https://instruqt.com/) account with access to the track configuration.

## Running the tracks

The tracks are not intended to be run locally — they are hosted on Instruqt and launched from [Dapr University](https://www.diagrid.io/dapr-university). To make changes, edit the track folder in this repo and push to the relevant Instruqt track.

## Project structure

- `dapr-101/` — Dapr 101 lab: what Dapr is, the Dapr CLI, and the State Management, Service Invocation and Pub/Sub APIs, with .NET, Python, Java and JavaScript demos.
- `dapr-secrets/` — Dapr Secrets track: read a secret through the Secrets API, configure the secret store component, scope secrets per application, and swap the local file store for HashiCorp Vault without changing application code.
- `dapr-pubsub/` — Dapr Pub/Sub track: subscription types, streaming subscriptions, CloudEvents, bulk messages, routing and dead letters, and swapping the broker without changing application code.
- `dapr-bindings/` — Dapr Bindings track: a cron input binding, a PostgreSQL output binding, the State API compared with a binding, and bindings combined with service invocation.
- `dapr-workflow-101/` — Dapr Workflow 101 track: durable execution, task chaining, fan-out/fan-in, monitor, human in the loop, and workflow management, with .NET, Python, Java and TypeScript demos.
- `dapr-actors/` — Dapr Actors track: actor identity and lifecycle, turn-based concurrency, actors calling actors, and timers vs reminders, each checked on the Dapr Dev Dashboard, with .NET, Python, Java and TypeScript demos.
- `dapr-workflows-actors/` — Dapr Workflows and Actors track: when to use which and how they work together: a thing and a process, a crash halfway, the telemetry firehose, waiting, and an actor that starts a workflow, each checked on the Dapr Dev Dashboard, with .NET, Python, Java and TypeScript demos.
- `dapr-workflow-aspire/` — Dapr Workflow with .NET Aspire track: build a Dapr Workflow app from scratch with Aspire 17, a single-file AppHost, a Redis state store and the Dapr Dev Dashboard (.NET).
- `durable-agents/` — Durable Agents track: durable execution for AI agents on Diagrid. Create a Diagrid account, project and agent from the CLI, run the damage-control agent end to end, crash it halfway through its tools and watch it resume from the last completed step, then find, terminate, rerun and purge the run. The learner picks CrewAI, LangGraph or Strands; all three are Python.
- `dapr-dotnet-aspire/` — Dapr + .NET Aspire integration track.
- `dapr-agents/` — Dapr Agents track: LLM calls through Dapr, durable agents (HTTP and pub/sub), an LLM workflow and a workflow of agents, with Python demos.
- `dapr-agents-web-context/` — Dapr Agents Advanced track: build a Chainlit-powered expert agent that uses a `before_llm_call` hook to inject fresh Tavily web-search results into every prompt.
- `ai-agents-deepagents/` — Make a [DeepAgents](https://docs.langchain.com/oss/python/deepagents) app durable with Dapr Workflow (Python): crash it mid-investigation and watch it resume from durable state without re-running completed LLM calls.
- `ai-agents-maf/` — Make Microsoft Agent Framework (MAF) agents reliable with Dapr Workflow (.NET Aspire): crash a multi-agent app mid-run and watch it resume from durable state.
- `catalyst-101/` — Introductory Diagrid track.
- `tools/track-tester/` — Robot Framework harness that drift-tests the tracks (see below).

## The story of the 2.0 tracks

The newer Instruqt 2.0 tracks share one sci-fi story. Learners work on board the starship *Meridian*, and the demo apps are its ship systems. The `engineering` console logs warp-core readings and pings a subspace beacon in `dapr-bindings`, and it prepares every warp jump as a workflow in `dapr-workflow-101`. Captain Ilsa Varn authorizes the jumps, and the default destination is Vesper Reach. See [AGENTS.md](AGENTS.md#the-isv-meridian-story) for the crew, the ship systems and the naming rules.

## Testing

Because the runnable tracks depend on upstream code (`diagrid-labs/university-labs` for `dapr-101`, `dapr-secrets`, `dapr-pubsub`, `dapr-bindings`, `dapr-workflow-101`, `dapr-actors`, `dapr-workflows-actors`, `dapr-agents`, `dapr-workflow-aspire` and `durable-agents`), the assignment instructions can silently drift out of sync with the commands and output learners actually see. To catch this, `tools/track-tester/` holds an end-to-end test harness built on [Robot Framework](https://robotframework.org/): it runs the *actual* commands from each challenge's `assignment.md` and asserts on their output.

Each runnable challenge has a suite next to its assignment, e.g. `dapr-workflow-101/2-task-chaining/tests/challenge.robot`, with tests tagged per language (`dotnet` / `java` / `python` / `javascript` / `typescript`). `durable-agents` is the exception: it is Python only and what varies is the agent framework, so its tests are tagged `crewai` / `langgraph` / `strands`. A [doc-sync](tools/track-tester/README.md) checker additionally verifies every runnable command in an `assignment.md` is covered by its suite. See [`tools/track-tester/README.md`](tools/track-tester/README.md) for how to run the suites locally.

### GitHub workflows

Ten workflows in [`.github/workflows/`](.github/workflows/) run the suites automatically. Each triggers on a schedule, on `workflow_dispatch`, and on pull requests that touch the track, the harness, or the workflow file. Most run daily; `dapr-agents` runs weekly, to keep its OpenAI usage down. `durable-agents` also calls OpenAI but runs daily, because it is the drift test for a track whose demos can break from the Diagrid side as well as from the demo repo — its per-run cost is a fraction of a cent. When a run fails, the `report` job opens (or updates) a `drift-report` issue linking the failing run and the downloadable Robot report.

| Workflow | Track | Schedule (UTC) | Languages / notes |
| --- | --- | --- | --- |
| [`test-dapr-101.yml`](.github/workflows/test-dapr-101.yml) | `dapr-101` | 06:00 daily | dotnet, java, python, javascript + a language-agnostic `shared` leg (doc-sync + per-language matrix) |
| [`test-dapr-workflow-aspire.yml`](.github/workflows/test-dapr-workflow-aspire.yml) | `dapr-workflow-aspire` | 06:30 daily | doc-sync + one `build-and-run` leg (.NET 10, Aspire CLI, Dapr Dev Dashboard) that runs the pages in order |
| [`test-dapr-secrets.yml`](.github/workflows/test-dapr-secrets.yml) | `dapr-secrets` | 06:45 daily | dotnet, java, python + a language-agnostic `shared` leg (doc-sync + per-language matrix, HashiCorp Vault) |
| [`test-dapr-pubsub.yml`](.github/workflows/test-dapr-pubsub.yml) | `dapr-pubsub` | 07:00 daily | dotnet, java, python + a language-agnostic `shared` leg (doc-sync + per-language matrix, RabbitMQ in challenge 6) |
| [`test-dapr-bindings.yml`](.github/workflows/test-dapr-bindings.yml) | `dapr-bindings` | 07:15 daily | dotnet, java, python + a language-agnostic `shared` leg (doc-sync + per-language matrix, Postgres started by the setup script) |
| [`test-dapr-workflow-101.yml`](.github/workflows/test-dapr-workflow-101.yml) | `dapr-workflow-101` | 07:30 daily | dotnet, java, python, typescript + a language-agnostic `shared` leg (doc-sync + per-language matrix) |
| [`test-dapr-actors.yml`](.github/workflows/test-dapr-actors.yml) | `dapr-actors` | 07:45 daily | dotnet, java, python, typescript + a language-agnostic `shared` leg (doc-sync + per-language matrix; the setup starts the Dapr Dev Dashboard, whose Actor data every page checks) |
| [`test-dapr-workflows-actors.yml`](.github/workflows/test-dapr-workflows-actors.yml) | `dapr-workflows-actors` | 08:00 daily | dotnet, java, python, typescript + a language-agnostic `shared` leg (doc-sync + per-language matrix; the setup starts the Dapr Dev Dashboard, whose Actors and Workflows data the pages check) |
| [`test-dapr-agents.yml`](.github/workflows/test-dapr-agents.yml) | `dapr-agents` | 07:45 Mondays | one `python` job (doc-sync + the challenges; needs the `OPENAI_API_KEY` repo secret, skipped with a notice when it is absent) |
| [`test-durable-agents.yml`](.github/workflows/test-durable-agents.yml) | `durable-agents` | 08:15 daily | crewai, langgraph, strands — a leg per **framework**, not per language, each running the four pages in order against a Diagrid project it creates and deletes for itself (doc-sync + per-framework matrix; needs the `DIAGRID_API_KEY` and `OPENAI_API_KEY` repo secrets, skipped with a notice when either is absent) |

One more workflow is not a drift test. [`sweep-durable-agents-projects.yml`](.github/workflows/sweep-durable-agents-projects.yml) runs at 07:45 UTC daily and deletes `ci-durable-agents-*` Diagrid projects that a dead runner left behind, so the durable-agents workflow never meets a full org. It deletes a project only when the GitHub run in its name has finished and the project is at least two hours old, and it deletes nothing if more than ten qualify. A manual run is a dry run unless you untick `dry_run`, and a pull request that changes the sweeper runs it as a dry run.

## Contributing

Working on the tracks or the test harness? See [`AGENTS.md`](AGENTS.md) for a detailed guide to the repository — track and challenge anatomy, assignment annotations, and an in-depth reference for the `track-tester` drift-testing harness (shared keywords, variable resolution, doc-sync, and the CI workflows).

---

Join the [Dapr Discord](https://diagrid.ws/dapr-discord) for Q&A and chat with other community members!
