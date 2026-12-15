# AGENTS.md

Guidance for AI coding agents (and humans) working in this repository. It explains what
this repo is, how the tracks are laid out, and — in depth — how the `track-tester`
drift-testing harness works so you can run, extend, and debug it confidently.

## What this repo is

This repo is the source of truth for the **Dapr University** tracks hosted on
[Instruqt](https://instruqt.com/). Each top-level folder (except `tools/`) is one track: a
self-paced, browser-based course made of ordered **challenges**. Instruqt renders the
challenge instructions and provisions a sandbox VM; this repo holds the track config,
the `assignment.md` instructions, setup scripts, and (for some tracks) the test suites
that guard against drift.

Learners never run anything locally. The only things executed locally or in CI are the
`track-tester` suites, which reproduce what a learner would do and assert on the results.

## Repository layout

```
<track>/                     one folder per track (see list below)
  README.md                  the track's Instruqt config (name, url, teaser, description…)
  _setup/                    sandbox provisioning scripts run by Instruqt at track start (legacy tracks)
  <n>-<slug>/                one folder per challenge, in order
    assignment.md            the learner-facing instructions (Markdown + Instruqt annotations)
    notes.md                 author notes (not shown to learners), optional
    images/                  images referenced by assignment.md, optional
    tests/challenge.robot    the drift-test suite for this challenge, optional
modules/
  dapr-sandbox/              shared Instruqt 2.0 sandbox module (published as diagrid/dapr-sandbox)
docs/                        Instruqt 2.0 runbook and spike checklist
diagrams/                    concept diagrams for lab assignments (create-diagram scenes, exporter output, copy tooling)
tools/
  track-tester/              the Robot Framework drift-testing harness (see below)
  github-collector/          helper tooling (data collection)
.github/workflows/           CI workflows that run the track-tester suites
```

### Diagrams

`diagrams/` holds the concept diagrams shown in lab assignments, drawn with the `create-diagram` skill
(one scene per diagram in `diagrams/scenes/`, registered in `scenes/index.mjs`; `diagrams/labs.mjs` maps
each scene to its page and image file). Never edit `diagrams/_engine/`. Export with
`node diagrams/_engine/export.mjs` (`--only <name>` for one scene, `--check` to verify), copy the dark PNGs
into the page `images/` folders with `node diagrams/copy-to-labs.mjs`, preview a scene on the assignment
background with `node diagrams/preview.mjs <name>`, and test with `node --test "diagrams/*.test.mjs"`
(quote the glob; Node 24 treats a bare `diagrams/` as a module path). `out/` and `bbox.json` are committed.
On a fresh clone, run `npm ci` in `diagrams/`, then `npx playwright install chromium` (from `diagrams/`), before exporting or previewing.
Column constraints: canvas width 440 to 500 units, width / height at least 1.33, labels 13 units
(`TEXT = 13`) or larger, at most three shapes in a row, short labels. The assignment uses
`<name>-dark.png` only (transparent, 2x), shown on `#16181d` in a 424 px column. Image URLs are on the Diagrid
website, not GitHub; see [Lab images](#lab-images).

### Lab images

Every image a lab shows (page diagrams, start-screen and closing badges) loads from
`https://www.diagrid.io/university-images/<lab>/<page>/<name>-v<N>.png`, served from
`public/university-images/` in `diagridio/v0-website`. Images loaded from github.com broke for learners
(rate limits, blocked networks, links that followed `main`), and Instruqt 2.0 shows neither relative
paths nor `data:` URIs. The images stay in this repo, in the page's `images/` folder, as the source.

- The hosted path is the repo path without `images/`, with `-v<N>` before the extension. A name that
  already ends in `-v<N>` keeps it (no `-v1-v1`). `diagrams/hosted-images.json` records each image's
  current version and sha256.
- A hosted file never changes. A changed image gets the next version next to the old one, so published
  labs keep working.
- To add or change an image: put it in the page's `images/` folder, link it with any URL form the sync
  knows (the hosted URL of its current version, or the old GitHub `blob/main/...?raw=true` form for a
  new image), then run
  `node diagrams/sync-hosted-images.mjs --website <v0-website worktree>` (`--dry-run` to preview). It
  copies new versions into the website worktree, rewrites the links and updates the manifest; it
  refuses to overwrite a different hosted file.
- Two PRs, in order: the v0-website PR with the new files merges first; the lab PR merges once the
  images are live. The `image-links` workflow checks every hosted URL on lab PRs and daily, so it
  stays red until the website PR is deployed. A lab imported from a branch shows a new image only after
  that, too.
- `node --test "diagrams/*.test.mjs"` fails when a lab still links to github.com, links to an old
  version, or when an image changed without a sync.

### Tracks

| Folder | What it teaches |
| --- | --- |
| `dapr-101/` | Dapr fundamentals (CLI, state, service invocation, pub/sub). A 2.0 lab of 5 pages; the .NET/Python/Java/JavaScript demo apps live in `diagrid-labs/university-labs` under `dapr-101/`. |
| `dapr-secrets/` | The Secrets API: reading secrets, the secret store component and its parameters, secret scoping, and swapping the local file store for HashiCorp Vault (.NET/Python/Java; demo apps live in `diagrid-labs/university-labs` under `secrets/`). |
| `dapr-pubsub/` | The Pub/Sub API in depth: subscription types (declarative, programmatic), streaming subscriptions, CloudEvents, bulk publish and subscribe, routing and dead-letter topics, and swapping the broker (.NET/Python/Java; demo apps live in `diagrid-labs/university-labs` under `pubsub/`). A 2.0 lab of 6 pages / 45 minutes, a user-approved exception to the 30-minute default. |
| `dapr-bindings/` | Dapr bindings: a cron input binding (the component name is the route, no Dapr code in the app), the PostgreSQL output binding with `exec` and `query`, the State API compared with a binding on the same database, and bindings combined with service invocation (.NET/Python/Java; demo apps live in `diagrid-labs/university-labs` under `bindings/`). A 2.0 lab of 4 pages / 30 minutes; PostgreSQL starts at boot. |
| `dapr-workflow-101/` | Dapr Workflow 101: durable execution (a workflow that survives a crash), task chaining, fan-out/fan-in, monitor, human in the loop (an external event with a timeout), and workflow management (pause, resume, terminate, purge) (.NET/Python/Java/TypeScript; demo apps live in `diagrid-labs/university-labs` under `workflow/`). A 2.0 lab of 6 pages / 45 minutes, a user-approved exception to the 30-minute default. |
| `dapr-actors/` | Dapr Actors: actor identity, state and the activation lifecycle, turn-based concurrency (100 concurrent updates with and without an actor), actors calling actors, and timers vs reminders, each checked on the Dapr Dev Dashboard's Actor pages (.NET with `Dapr.Actors.Next`/Python/Java/TypeScript; demo apps live in `diagrid-labs/university-labs` under `actors/`). A 2.0 lab of 4 pages / 30 minutes. |
| `dapr-workflows-actors/` | Dapr Workflows and Actors: when to use which and how they work together, over five pages: a thing and a process (actor state vs workflow history), a crash halfway through a multi-step operation, the telemetry firehose (what a workflow's durability costs), waiting on a timer and a person, and an actor that starts a workflow (.NET with `Dapr.Actors.Next`/Python/Java/TypeScript; demo apps live in `diagrid-labs/university-labs` under `workflows-actors/`, two apps per demo). A 2.0 lab of 5 pages / 35 minutes (45-minute time limit), checked on the Dapr Dev Dashboard's Actors and Workflows pages. |
| `dapr-workflow-aspire/` | Dapr Workflow with .NET Aspire: the learner builds one app from scratch with Aspire 17 (`aspire new`, a single-file `apphost.cs`), writes the workflow and its activities, runs it with `aspire run` (Dapr sidecar, a Redis state store component on `dapr_redis`, the Dapr Dev Dashboard as a resource) and restarts it mid-run (.NET only; the workspace is `workflow-aspire/` in `diagrid-labs/university-labs`, nearly empty). A 2.0 lab of 4 pages / 30 minutes, and the one 2.0 lab with page checks. |
| `durable-agents/` | Durable Agents: durable execution for AI agents on Diagrid, over four pages: a Diagrid account, project and agent from the CLI; the damage-control agent run end to end with `diagrid dev run`; a crash halfway through its tools and the resume that follows (`TOOL 1` once, `TOOL 2` twice, `TOOL 3` once); and finding, terminating, rerunning and purging a run from the CLI, reading what each one did in the Diagrid Console. The learner picks **CrewAI, LangGraph or Strands** on page 1 — the framework is what varies here, where other tracks vary the language, and all three are Python (demo apps live in `diagrid-labs/university-labs` under `durable-agents/`, two demos per framework). A 2.0 lab of 4 pages / 30 minutes, the first in the sandbox module's `diagrid` mode: no local Dapr, no sidecar and no `dapr_runtime_version`. |
| `dapr-dotnet-aspire/` | Dapr + .NET Aspire integration. |
| `dapr-agents/` | Dapr Agents: calling an LLM through the Conversation API, a durable agent behind an HTTP endpoint (with a restart mid-run), a durable agent triggered by pub/sub, an LLM workflow, and a workflow of agents (Python only; demo apps live in `diagrid-labs/university-labs` under `agents/`, run with `dapr run -f .`, and need the `OPENAI_API_KEY` team secret). A 2.0 lab of 5 pages / 40 minutes, a user-approved exception to the 30-minute default. |
| `dapr-agents-web-context/` | Dapr Agents Advanced: a Chainlit-powered agent using a `before_llm_call` hook to inject Tavily web-search results. |
| `ai-agents-deepagents/` | Making a [DeepAgents](https://docs.langchain.com/oss/python/deepagents) app durable with Dapr Workflow (Python). |
| `ai-agents-maf/` | Making Microsoft Agent Framework (MAF) agents reliable with Dapr Workflow (.NET Aspire). |
| `catalyst-101/` | Introductory Diagrid track. |

`dapr-101`, `dapr-secrets`, `dapr-pubsub`, `dapr-bindings`, `dapr-workflow-101`, `dapr-workflow-aspire`, `dapr-actors`, `dapr-agents`, `dapr-workflows-actors` and `durable-agents` are **Instruqt 2.0 labs** (HCL config, shared sandbox module); every
other track is a legacy 1.0 track. See "Instruqt 2.0 labs" below.

Only `dapr-101`, `dapr-workflow-aspire`, `dapr-secrets`, `dapr-pubsub`,
`dapr-bindings`, `dapr-workflow-101`, `dapr-actors`, `dapr-agents`, `dapr-workflows-actors` and `durable-agents` currently have `track-tester` suites and CI workflows.

## Instruqt 2.0 labs

New tracks are 2.0 labs; `dapr-101`, `dapr-secrets` and `dapr-pubsub` are the references. The legacy sections
that follow (README.md config, `_setup/`, `tabs.md`) describe the other, still-1.0 tracks.

- **Lab layout.** A lab root (`dapr-101/`, `dapr-secrets/`, `dapr-pubsub/`, `dapr-bindings/`, `dapr-workflow-101/`, `dapr-workflow-aspire/`, `dapr-actors/`, `dapr-agents/`, `dapr-workflows-actors/`, `durable-agents/`) holds HCL instead of README config:
  `main.hcl` (the `lab` resource: title, description, timeouts, chapters/pages), `versions.hcl`,
  `layouts.hcl`, `tabs.hcl`, `pages.hcl`, plus `scripts/` (`lab-setup.sh` with the lab's own steps
  only, and helpers such as `seed-vault.sh`) and `<n>-<slug>/` challenge folders with
  `assignment.md` and `tests/challenge.robot`. The labs have no tasks (no `tasks.hcl`, no check or
  solve scripts): a learner can move to the next page at any time. Don't add page checks to a
  2.0 lab; the drift tests cover what a check would. `dapr-workflow-aspire` is the one 2.0 lab with
  page checks (no solve): it builds one app from scratch, so each page must start from a working
  solution. Its `tasks.hcl` has one task per page, and each check is a read-only
  `<page>/scripts/check-*.sh`.
- **`modules/dapr-sandbox/`** is the shared Instruqt module (published as `diagrid/dapr-sandbox`):
  one VM from a pre-built image with the toolchain installed. It owns the shared boot setup
  (`scripts/sandbox-setup.sh`, installed in the image: Docker/DNS wait, demo clone, Editor, Dev
  Dashboard, `dapr init`), which the lab startup script sources from the image, configured by the
  inputs `dapr_runtime_version`, `demo_repo_ref`, `editor_folder` (and `demo_repo_url`). The
  input `mode` chooses between `dapr` (the default: Docker wait, Dapr Dev Dashboard, `dapr init`)
  and `diagrid` (none of those, plus `DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK` in the learner's
  `.bashrc`); `durable-agents` is the only lab in `diagrid` mode so far. It then
  inlines the lab's `lab_startup_script` into the VM startup (the lab's own files are not on the
  VM). A lab's `lab-setup.sh` holds only its own steps (Vault seeding for `dapr-secrets`, the demo
  pre-build for `dapr-pubsub`, `dapr-101`, `dapr-workflow-101`, `dapr-actors`, `dapr-workflows-actors` and `dapr-agents` (which also writes `secrets.json` from the `OPENAI_API_KEY` team secret), the pre-build and starting PostgreSQL for `dapr-bindings`, stopping the module's Dapr Dev Dashboard, installing the Aspire CLI and a background warm-up for `dapr-workflow-aspire`, and the OpenAI key plus a six-folder `uv sync` pre-build for `durable-agents`) and can use the helpers `log`, `die`, `bounded`, `wait_for_docker`
  and `TRACKS_SRC_DIR`. The module owns the ready marker
  `/var/lib/lab-setup/ready`. Instruqt waits for the
  startup script to finish before the sandbox is ready; the module has no VM health check. A change
  to the shared setup needs an image rebuild and a new module version. See
  `modules/dapr-sandbox/README.md`.
- **Two `versions.hcl` files, one pin each.** Toolchain, `image_ref` and
  `prewarm_dapr_runtime_version` live in `modules/dapr-sandbox/versions.hcl`. The lab pins
  (`dapr_runtime_version`, `tracks_src_ref`) and the exact module version live in each lab's
  `versions.hcl` (`dapr-101/`, `dapr-secrets/`, `dapr-pubsub/`, `dapr-bindings/`, `dapr-workflow-101/`, `dapr-workflow-aspire/`, `dapr-actors/`, `dapr-agents/`, `dapr-workflows-actors/`, `durable-agents/`). No pin appears in a second file.
  `durable-agents/versions.hcl` is the one lab with **no** `dapr_runtime_version`: it sets the
  module's `mode = "diagrid"`, so the lab runs no local Dapr at all. `RUNTIME_PIN_LABS` in
  `tools/track-tester/ci/tests/test_read_pin.py` leaves it out, and a test there keeps that
  omission deliberate.
  `dapr-workflow-aspire/versions.hcl` also pins `aspire_cli_version`, which reaches its `lab-setup.sh`
  as `$LAB_ASPIRE_CLI_VERSION` through the module's `lab_environment` input. CI and scripts
  read pins with `tools/track-tester/ci/read_pin.py <file.hcl> <name>`, so keep each pin a plain
  `variable "<name>" { default = "<value>" }` block.
- **Deploy = merge to `main`.** The Instruqt lab is connected to branch `main`, root directory the
  lab's folder (`dapr-101`, `dapr-secrets`, `dapr-pubsub`, `dapr-bindings`, `dapr-workflow-101`, `dapr-workflow-aspire`, `dapr-actors`, `dapr-agents`, `dapr-workflows-actors` or `durable-agents`, one Instruqt lab each). There is no CLI publish.
  The module is imported and versioned in the Instruqt UI. The owner steps are in
  `docs/instruqt-2-runbook.md`; schema facts are in `docs/instruqt-2-spike-checklist.md`.
- **`lab-validate` job** (`.github/workflows/lab-validate.yml`, every PR, no path filter): HCL
  format check, referenced-files check (`check_lab_paths.py`), module and lab validate, shellcheck,
  and the harness pytest suite. The Instruqt CLI version is pinned in that workflow.
- **`image-links` job** (`.github/workflows/image-links.yml`, every PR, no path filter, plus daily):
  the `diagrams` hosted-image tests and a live check that every `www.diagrid.io/university-images`
  URL the labs link to answers 200 `image/png`. See [Lab images](#lab-images).
- **`tools/track-tester/ci/validate-lab.sh <lab-dir> <module-dir>`** exists because `instruqt lab
  validate` cannot resolve registry modules. It copies the lab to a temp dir, copies the module
  into `<tmp>/modules/dapr-sandbox`, rewrites the module block to a local source without a version,
  and validates that. Use it for local validation too.
- **Required checks on `main`** are exactly `lab-validate`, `dapr-101-result`, `dapr-secrets-result`,
  `dapr-pubsub-result`, `dapr-bindings-result` and `dapr-workflow-101-result` (the aggregate jobs of
  `test-dapr-101.yml`, `test-dapr-secrets.yml`, `test-dapr-pubsub.yml`, `test-dapr-bindings.yml` and
  `test-dapr-workflow-101.yml`), set in the "No direct push to main" ruleset. The owner adds
  `dapr-workflow-101-result` to the ruleset when PR 2 merges, and `dapr-workflow-aspire-result`
  (`test-dapr-workflow-aspire.yml`) once the 2.0 `dapr-workflow-aspire` lab merges, and
  `dapr-actors-result` (`test-dapr-actors.yml`) once `dapr-actors` merges, and
  `dapr-agents-result` (`test-dapr-agents.yml`) once `dapr-agents` merges, and
  `dapr-workflows-actors-result` (`test-dapr-workflows-actors.yml`) once `dapr-workflows-actors`
  merges, and `durable-agents-result` (`test-durable-agents.yml`) once `durable-agents` merges.
  `dapr-agents` also needs
  the repository secret `OPENAI_API_KEY` (owner step): without it the challenges are skipped with
  a notice. `durable-agents` needs `OPENAI_API_KEY` **and** `DIAGRID_API_KEY` (CI's own key, in
  Diagrid's internal org); without either, its legs are skipped with a notice and the aggregate
  says so in words. Do not require the individual matrix legs.
- **`durable-agents` creates and deletes a real Diagrid project per leg**, named
  `ci-durable-agents-<run id>-<framework>`, in an organisation shared with colleagues. The
  teardown deletes that one name and nothing else. Never add a delete by pattern or prefix to
  `test-durable-agents.yml` or `tools/track-tester/ci/setup-durable-agents.sh`. Projects leaked
  by a dead runner are removed by `sweep-durable-agents-projects.yml`, a separate scheduled
  workflow and the only place a pattern delete belongs. Both read the name pattern from
  `tools/track-tester/ci/durable-agents-project-pattern.txt`.

### The Meridian story

New 2.0 tracks share one sci-fi story, so a learner who moves from one track to the next stays in the same world. `dapr-bindings`, `dapr-workflow-101`, `dapr-actors`, `dapr-workflows-actors` and `durable-agents` use it, and so does the 2.0 version of `dapr-workflow-aspire`. `dapr-101`, `dapr-secrets` and `dapr-pubsub` came before the story and don't use it. `dapr-agents` is the exception: it keeps the upstream Dapr Agents quickstart content (the weather in London, the blog post, customer Alice) by Marc's decision, so it matches the Dapr Agents docs. Use the story for every other new 2.0 track.

**The ship.** The starship *Meridian*. The bridge gives the orders, and the ship's systems carry them out. Each demo app is one of those systems, and its Dapr app ID is the system's name.

**The crew.** All four appear in `dapr-workflow-aspire`, as the officers `NotifyBridgeActivity` picks from. Keep their ranks and roles when you use them.

| Crew member | Role | Where |
| --- | --- | --- |
| Captain Ilsa Varn | Commanding officer. Authorizes warp jumps. | `dapr-workflow-101` page 5 (`"officer": "Captain Ilsa Varn"` in the authorize request) and pages 4 and 5 (story); `dapr-workflow-aspire` page 2 (`NotifyBridgeActivity`); `dapr-workflows-actors` start screen and page 5 (story) |
| Commander Anja Lindqvist | First officer, on the bridge. | `dapr-workflow-aspire` page 2 (`NotifyBridgeActivity`); `dapr-workflows-actors` page 3 (story) |
| Lieutenant Commander Dayo Okafor | Chief engineer. Runs the engineering console. | `dapr-workflow-101` start screen and pages 1, 2, 4, 5 and 6 (story); `dapr-workflow-aspire` start screen and every page (story), and page 2 (`NotifyBridgeActivity`); `dapr-workflows-actors` start screen and every page (story); `dapr-actors` start screen and page 4 (story) |
| Ensign Mira Varga | Navigation officer. Plots courses and scans the route. | `dapr-workflow-101` pages 3 and 6 (story); `dapr-workflow-aspire` page 2 (`NotifyBridgeActivity`) |

**The ship systems.**

| System | What it does | Where |
| --- | --- | --- |
| Engineering console (`engineering`) | The main app in every themed track. Logs warp-core readings, runs pre-jump checks and prepares each warp jump. Log lines start with `engineering`, for example `engineering jump-001 leg 4/10 complete`. | `dapr-bindings`, `dapr-workflow-101`, `dapr-workflow-aspire` |
| Warp core | Charged in stages before a jump, read on a schedule, and watched until its temperature is stable. | `warp-core-scan` cron binding and `warp_core_readings` table (`dapr-bindings`); `ChargeWarpCoreActivity`, `ReadCoreTempActivity` (`dapr-workflow-101`) |
| Ship database (`ship-db`) | PostgreSQL behind an output binding, with the tables `warp_core_readings` and `comms_log`. | `dapr-bindings` |
| Subspace beacon (`subspace-beacon`) | Opens a communications channel. A plain HTTP app that answers `GET /ping` with a signal strength. | `dapr-bindings` page 4 |
| Nav array | Aligned to the warp factor before the jump. | `AlignNavArrayActivity` (`dapr-workflow-101`) |
| Sensor arrays `alpha` to `epsilon` | Scan the route in parallel and return hazard scores. | `ScanSectorActivity` (`dapr-workflow-101` page 3) |
| Life support and shields | Checked with the warp core in the pre-jump diagnostics. | `DiagnoseSubsystemActivity` with `WarpCore`, `LifeSupport` and `Shields` (`dapr-workflow-aspire` page 2) |
| Operations console (`operations`) | Runs the cargo holds, the quartermaster and life support. Log lines start with `operations`, for example `operations CargoHold hold-a activated`. | `dapr-actors` |
| Cargo holds (`hold-a`, `hold-b`) | One `CargoHold` actor per hold, with a crate count. | `dapr-actors` pages 1 to 3 |
| Quartermaster (`meridian`) | The `Quartermaster` actor that moves crates between holds. In the story the quartermaster is also the officer who runs the loading. | `dapr-actors` page 3; start screen and pages 1 to 3 (story) |
| Life support (`deck-7`) | A `LifeSupport` actor per deck: an `AirCheck` timer and a `ScrubberCycle` reminder. Deck 7 is the deck the cargo holds are on. | `dapr-actors` page 4; start screen (story) |
| Hull sensor grid (`sensor-grid`) | The sensors on the hull, run as actors. Log lines start with `sensor-grid`, for example `sensor-grid HullSensor node-a1 ...`. | `dapr-workflows-actors` |
| Hull sensor nodes (`node-a1`, `node-a2`, `node-a3`) | One `HullSensor` actor per node in hull section A, with a last reading and a firmware version. The text never calls them "sensor arrays", which are the route scanners of `dapr-workflow-101`. | `dapr-workflows-actors` pages 1 to 5 |
| Sensor hub (`hub-a`) | The `SensorHub` actor, the old rollout tool: it pushes firmware to the nodes itself. Deliberately the wrong tool. | `dapr-workflows-actors` page 2 |
| Hull repair (`repair-001`) | The `HullRepair` actor, the old repair system: a reminder state machine, one actor per repair. Deliberately the wrong tool. | `dapr-workflows-actors` page 4 |
| Damage control (`damage-control`) | The damage-control officer, run as an AI agent: it reads the sensor log, checks power routing and orders the repair, in that order. The agent is the same in all three frameworks; only the code around it differs. Log lines are `TOOL 1 read_sensor_log`, `TOOL 2 check_power_routing`, `TOOL 3 order_repair`. Distinct from the `HullRepair` actor of `dapr-workflows-actors`, which is a repair state machine rather than an officer, and the text never calls this one a repair system. | `durable-agents` |
| Engineering workflows | `DiagnoseSensorWorkflow` (the self-test), `FirmwareRolloutWorkflow`, `RecordReadingWorkflow` and `HullRepairWorkflow`, run by the `engineering` console. Instance IDs start with `diag-`, `rollout-`, `reading-` and `repair-`. | `dapr-workflows-actors` |

**Places.** Vesper Reach is the default jump destination. Calder Station is the second destination used in the examples. The Tessaly Drift is a micrometeorite field the ship crosses, and hull section A is the part of the hull where the `HullSensor` nodes sit (`dapr-workflows-actors`). Deck 7 is the deck the cargo holds sit on (`dapr-actors`) and the deck whose hull plating faults in `durable-agents`, where the fault is `deck7-plating`.

**Naming rules.**

- Make up every name. Use no names, ships, organizations, places or characters from an existing sci-fi franchise, so no "Enterprise", "Starfleet" or "USS". The ship carries no prefix: it is the *Meridian*, not an "ISV Meridian" or a "USS" anything.
- Generic genre words are fine: *starship*, *stardate*, *bridge*, *warp core*, *warp jump*, *warp factor*, *sensor array*, *nav array*, *subspace*.
- Keep the story light. It names the apps, activities and log lines; the Dapr concept on the page stays the focus.
- Use the same names in every language. Workflows, activities, endpoints, log lines and outputs match across .NET, Python, Java and TypeScript, so the track-tester suites and the assignment text work for all of them.
- Use fixed values (hazard scores, temperatures, signal strengths) so every run and every language prints the same output, which the suites assert on.
- Add any new crew member, system or place to the tables above in the same PR.

**Story arcs.** A themed track can carry a narrative arc, so a learner is pulled from page to page and not just handed the ship's names. Seven rules:

1. **Two frames.** *Mission*: a goal up front, each page an obstacle, the last page reaches it. *Investigation*: a question up front, each page part of the answer, the last page resolves it. Pick the frame by what the pages already do. A track whose pages are comparisons or independent demos may take neither.
2. **Three levels.** *Full arc* uses all six devices. *Light arc* uses devices 1, 2 and 6. *Motive sentences* use device 6 only. Pick by whether the track teaches a judgment or an API surface.
3. **The two-paragraph rule.** At the top of a page, the story paragraph comes first, then the concept paragraph, never interleaved. The rule governs the opener only. Below the closing `---`, the story line and the concept summary may share one paragraph.
4. **Length.** Two to three short, present-tense sentences per page for an opener; a motive sentence is one. No jokes that depend on wordplay, because many learners read English as a second language.
5. **Self-contained.** No page references another track. The shared world travels through naming only. The one exception is the start page's prerequisites line (start-page order item 4), which may name the tracks to take first.
6. **Start-page order.** Every themed lab's `main.hcl` description follows the order below.
7. **A per-track arc row** in the table below: the track, its frame, its level and its mission or question in one line. Add the row in the PR that writes the arc or the motive sentences.

The six devices, taken from `dapr-workflows-actors`:

| # | Device | Where |
| --- | --- | --- |
| 1 | Start-screen brief: the situation, the stakes, who assigns the job | `main.hcl` `description` |
| 2 | Opener with the italic *Ship's log, stardate NNNNN.N.* lead, 2 to 3 sentences. The italics are on the lead, not the whole paragraph | top of each `assignment.md`, in its own paragraph above "In this lab, you'll…" |
| 3 | Story-closing line | first line after the `---`, before the concept summary, or merged into it |
| 4 | "What's next" that is also a story beat | the `## What's next?` section |
| 5 | Final recap under a story heading, keeping the technical content | the last page, a story `##` heading above "Here is what you did in this track:" |
| 6 | A named officer — or, in a track with no frame, the department — supplying the motive | inside devices 1 to 3; device 4 may name the officer but needn't; in a motive-sentences track, in the opening paragraph of the first numbered section |

The start-page order for the `main.hcl` description:

1. Action line (italic): Start, about three minutes, fullscreen tip.
2. "In this self-paced track, you'll learn:" bullets.
3. Time estimate, sandbox and idle rules.
4. Prerequisites, where they apply.
5. The story brief: the situation, the stakes, who assigns the job. Present only where the track has a frame. Its lead is *Ship's log, starship Meridian, stardate NNNNN.N.* The start screen is the one place that says *starship*, so the page leads need not repeat it.
6. Badge line and image.
7. Art iframe, last.

Items 1 to 4 are what the learner skims before clicking Start. Items 5 to 7 are what they read while the sandbox boots. Keep the story above the badge and the iframe, which both push content down. Don't add new raw HTML to the description.

**Stardates.** Every log entry carries one, and they climb in the ship's own chronology rather than in the order a learner takes the tracks:

| Track | Band | Where the ship is |
| --- | --- | --- |
| `dapr-actors` | 47628 to 47629 | docked at Calder Station, loading |
| `dapr-workflow-aspire` | 47632 to 47634 | building the pre-jump console |
| `dapr-workflow-101` | 47641 to 47644 | the long-range run |
| `dapr-workflows-actors` | 47652 to 47654 | hours into the Tessaly Drift |
| `durable-agents` | 47659 to 47660 | the deck 7 plating that took the cargo reports a fault |

A new page takes the next free stardate inside its track's band; a new track takes a band of its own, placed by where its story sits in the voyage.

The era is fixed by `dapr-workflow-aspire`, whose demo payload carries `starDate: "47634.4"`. That track's last log entry is 47634.2, so the jump the learner schedules is the next thing that happens. `dapr-bindings` is the exception: its warp-core readings are generated by the demo apps in `university-labs` and print in the 85700s. It has no frame and no log entries, so nothing on a page contradicts anything else, but a reading and a log entry side by side would not agree.

**The arcs.** One row per track that has an arc or a motive-sentence treatment. A track not listed here has neither.

| Track | Frame | Level | Mission or question |
| --- | --- | --- | --- |
| `dapr-workflows-actors` | Investigation | Full arc | Why do the hull sensors in section A disagree? |
| `dapr-workflow-101` | Mission | Full arc | Get the engineering console ready for a long-range jump. |
| `dapr-workflow-aspire` | Mission | Full arc | Build engineering a pre-jump diagnostics console and prove it before the next crossing. |
| `dapr-actors` | Mission | Light arc | Load and secure the ship at Calder Station before a long run out. |
| `durable-agents` | Mission | Full arc | Get the damage-control officer running durably, and prove it survives a crash. |
| `dapr-bindings` | none | Motive sentences | — |

## Writing the assignment prose

The story rules above cover the voice. These cover the explaining: the sentences that
introduce a command, name a value, or tell the learner what they just saw. They come from
review passes over `durable-agents` (PRs #284 to #287) and `dapr-workflows-actors` (PR #289),
where the same faults turned up in both tracks.

**Who the page is written for.** Someone who skipped the prerequisite tracks, because the
start screen says they help but aren't needed; who landed on this page without reading the
one before it, because a 2.0 lab lets them; and who is reading in a 424 px column on a screen
they're also working in. The page owes that reader every term it uses.

### Every page stands on its own

- **Define a term where the page first uses it, not where it becomes load-bearing.**
  `dapr-workflows-actors` used "the actor's turn" in passing on page 2 and then rested the
  lesson on it two sections later ("Each actor turn is atomic"), with no definition anywhere
  in the track.
- **Account for every value the page puts on screen.** A port, a column, a state key, a
  status: if the learner can see it, the page says where it came from. Page 1 of
  `dapr-workflows-actors` sent a `curl` to port 3530 having only ever named 5601 and 5301;
  page 5 said the sensor gained "two new values" and then told the learner to look for a
  third.
- **No forward references.** Answer the question where it is raised. `dapr-workflows-actors`
  page 4 deferred to "section 6" three times, once inside the paragraph carrying the section's
  own lesson. A detail that genuinely belongs later goes in a `<details>` block at the place
  that owes the answer.
- **Use only words the page has earned.** Page 1 of `durable-agents` leaned on "register", "a
  clean registration" and "the framework in their workflow name" before any of them had been
  introduced, and before the reader had seen a run listed at all.

### Say what a command does before asking for it

- **Describe the command in the learner's terms, above the block**: what it makes happen, not
  what it posts where. "Use the **curl** window to run the agent that generates the report",
  then the `curl`.
- **Explain the parts the lab chose for the learner** — the window, a pipe, a flag — and say
  which part is the lesson. `durable-agents`: "The `jq` half is there for the window, not for
  the lesson." `dapr-workflows-actors` sent every `dapr` command to the window labelled
  **curl** on all five pages without once saying why (the **Dapr CLI** window is running the
  apps).
- **Quote output you actually captured.** Never hand-write a sample of what a tool prints.
- **Branching outcomes are bullets, one per state the learner can really see, including the
  expected one.** `dapr-workflows-actors` page 2 packed three crash-recovery branches into one
  run-on sentence, read at the moment the learner is least sure what they are looking at.

### Name things the way the product does

- **Use the UI's own label.** The Diagrid Console calls them **Agent workflows**, not
  "Executions".
- **Use the concept, not the implementation, when the concept is the point.** "a local state
  store", not "a local Redis"; "a workflow activity", not "a Dapr activity".
- **Replace a metaphor with the action.** "That is the lesson, and it's arithmetic" became
  "Count the `TOOL` lines across both runs".
- **State a consequence plainly, without alarm, and attach the warning to the irreversible
  thing.** "Changing your mind later costs you the runs you've made" became "You can change
  your mind later. Here's what to know first." The real warning moved to the delete.

### Cut what the page doesn't need

- **Lead each paragraph with its point.** Page 1 of `dapr-workflows-actors` opened its
  internal-actor paragraph with `retentioner`, which isn't the point, and reached the point in
  the second sentence.
- **One section, one job.** Section 6 of page 4 collected five unrelated asides and buried the
  one that mattered under SDK trivia.
- **Say a disclaimer once.** The same sentence about `durationMs` appeared three times on one
  page.
- **Don't retell a section the learner just read,** and never copy a block from another page
  verbatim: `durable-agents` page 3 carried three `<details>` step graphs byte-identical to
  page 2's.
- **Don't state a measurement before the learner takes it.** Page 3 of
  `dapr-workflows-actors` announced "the workflow way leaves 800 keys" before the count that
  was the point of the lab.
- **Where per-language or per-framework blocks would say the same thing in three
  vocabularies, write one sentence that names the three names** instead of three blocks.
- **`<details>` is for the reader who wants more, never for what the next step needs.** It is
  what keeps the reading line short; a learner who skips every block must still be able to
  finish the page.

### Before you invent a shorter version, read the reference labs

Repetition across pages is often real, and the reference labs have usually already solved it.
The prescribed run-section `[!IMPORTANT]` sits on page 1 only in `dapr-101`, `dapr-secrets`,
`dapr-pubsub`, `dapr-bindings`, `dapr-workflow-101` and `dapr-actors`; later pages carry a
one-line anchored `cd` and nothing else. `dapr-workflows-actors` repeated it on all five
pages. The fix was to follow the other six, not to write a shorter callout for this track.

The per-language `<details>` boilerplate is the other side of the same rule: it reads
repetitive to an author reading all four blocks, and a learner reads one. Leave it.

### Terminal width is a constraint on what you can quote

`layouts.hcl` gives the instructions 40% of the width; the two terminals share the bottom row
of the remaining 60%, so each is about **62 columns at 1920 px, and under 50 on a laptop**. A
CLI table of 185 characters wraps three times per row and is unreadable.

- Measure before you quote CLI output. Where a table wraps, ask for JSON and project the
  columns the page talks about: `diagrid workflow list -o json | jq -rRs 'fromjson? // [] | .[]
  | .workflowId + "  " + .status'`.
- `-Rs 'fromjson? // []'` is not decoration: an empty result is often a human sentence rather
  than JSON, and plain `jq` exits non-zero on it.
- Keep a command plain where its output *is* the lesson — an empty-result message, an error —
  and say on the page that you did.
- Avoid backslashes in a `jq` program. Robot Framework eats them, and doc-sync matches the
  page's command text against the suite verbatim.

### Length

A page's "takes about N minutes" is a claim about the whole page, reading included. Count the
prose before trusting it:

````bash
awk '/<details>/{d=1} /^```/{c=!c; next} (!d && !c){print} /<\/details>/{d=0}' \
  <lab>/<page>/assignment.md | wc -w
````

Roughly 200 words a minute, then add the waiting the page asks for. Where the count and the
claim disagree, raise it with the track owner rather than quietly editing either one: the
minutes line, the `timelimit` and the Dapr University listing all have to move together.

## Track & challenge anatomy

*(Legacy 1.0 tracks. For a 2.0 lab see above.)*

- **`<track>/README.md`** is the Instruqt track config, authored as Markdown with headed
  sections (`# Name`, `## Url`, `## Teaser`, `## Time limit (minutes)`, `## Description`,
  etc.). It is not prose documentation — treat the headings as config keys.
- **`_setup/`** holds the sandbox provisioning scripts (e.g. `sandbox-setup.sh`) Instruqt
  runs when a learner starts the track — installing the Dapr CLI, cloning quickstarts,
  running `dapr init`, etc. The `track-tester` CI scripts (below) reproduce this same
  environment so tests run against what learners actually get.
- **`<n>-<slug>/assignment.md`** is the learner-facing instruction file. Its fenced code
  blocks carry **Instruqt annotations** in the info string, comma-separated after the
  language:
  - `run` — renders a *Run* button that executes the command in the sandbox terminal
    (`bash,run`, `curl,run`, `shell,run`).
  - `copy` — renders a *Copy* button (`csharp,copy`, `yaml,copy`); used for code/files the
    learner pastes.
  - `nocopy` — a plain display block, no button (`text,nocopy`, `json,nocopy`).
  - `wrap` — soft-wrap long lines.

  When editing an assignment, keep these annotations intact — the doc-sync checker keys off
  `bash,run` / `shell,run` blocks (see below), and learners rely on the buttons.

When you change assignment commands, expected output, or upstream-dependent steps, update
the matching `tests/challenge.robot` suite too (or the doc-sync CI job will fail).

---

# The `track-tester` harness

`tools/track-tester/` is an end-to-end **drift** test harness built on
[Robot Framework](https://robotframework.org/). The runnable tracks depend on upstream code
(`dapr-101`, `dapr-secrets`, `dapr-pubsub`, `dapr-bindings`,
`dapr-workflow-101` and `dapr-workflow-aspire` use [`diagrid-labs/university-labs`](https://github.com/diagrid-labs/university-labs)); when that upstream code
or the tooling around it changes, a track's `assignment.md` can silently fall out of sync
with the commands and output a learner actually sees. The harness catches this by running
the *actual* commands from each assignment and asserting on their real output.

It also has a **doc-sync** checker that verifies each runnable command in an `assignment.md`
is present in the neighboring suite — so a *new or changed* upstream step can't be added to
an assignment without a corresponding test.

## Directory map

```
tools/track-tester/
  pyproject.toml         project + deps (robotframework 7.x; pytest for unit tests); uv-managed
  uv.lock                locked dependencies
  README.md              human-facing run instructions (local dev, macOS notes, limitations)
  resources/             shared, track-agnostic Robot keywords (the "standard library")
    dapr.resource        generic Dapr process lifecycle + assertions
    workflow.resource    workflow-specific keywords (imports dapr.resource)
    aspire.resource      `aspire run` lifecycle and resource queries (imports dapr.resource)
    durable_agents.resource  starting the damage-control app with `diagrid dev run` and waiting for
                         its own readiness line, stopping it with the page's Ctrl+C, and the port
                         5601 checks that keep two apps of that track apart (imports dapr.resource;
                         no Dapr, the track runs against Diagrid)
    tests/smoke.robot    a smoke suite for the resources themselves
  variables/             shared Python-valued variables imported by suites
    dapr_101.py          TRACKS_SRC_DIR + DAPR101_BASE (demo repo's dapr-101/ folder), demo folder
                         names and log markers for dapr-101
    dapr_workflow_aspire.py TRACKS_SRC_DIR + WORKSPACE (the demo repo's workflow-aspire/ folder),
                         SOLUTION_DIR, APP_URL, DEV_DASHBOARD_URL, ASPIRE_CLI_VERSION (read from
                         versions.hcl) and MANIFEST_PAGE2 for dapr-workflow-aspire
    dapr_secrets.py      TRACKS_SRC_DIR + SECRETS_BASE, demo folder names and the
                         denied/missing error constants for dapr-secrets
    dapr_pubsub.py       TRACKS_SRC_DIR + PUBSUB_BASE and the demo folder names for dapr-pubsub
    dapr_bindings.py     TRACKS_SRC_DIR + BINDINGS_BASE, the demo and app folder names, the Postgres
                         image and container, and PSQL (non-interactive psql) for dapr-bindings
    dapr_workflow_101.py TRACKS_SRC_DIR + WF101_BASE, APP_URL, DAPR_HTTP_PORT and the per-language
                         demo folders (DEMO1 to DEMO6) for dapr-workflow-101
    dapr_agents.py       TRACKS_SRC_DIR + AGENTS_BASE (agents/python), DEMO1 to DEMO5, AGENT_URL,
                         and DEV_DASHBOARD_URL for dapr-agents
    dapr_workflows_actors.py TRACKS_SRC_DIR + WA_BASE, SENSOR_URL and ENG_URL, both apps' Dapr ports,
                         DEV_DASHBOARD_URL, the clean-start commands, TRACK_WF_PREFIXES and the
                         per-language demo folders (DEMO1 to DEMO5) for dapr-workflows-actors
    dapr_actors.py       TRACKS_SRC_DIR + ACTORS_BASE, APP_URL, the Dapr ports, DEV_DASHBOARD_URL,
                         the clean-start commands, the per-language demo folders (DEMO1 to DEMO4)
                         and GET_CRATES_METHOD for dapr-actors
    durable_agents.py    TRACKS_SRC_DIR + DA_BASE, APP_URL, APP_ID, READY_LINE, INSTANCE_ID,
                         FAULT_ID, ORDER_ID and the demo folders for durable-agents. The folder
                         dicts are keyed by FRAMEWORK (crewai/langgraph/strands), not by language
  libraries/             Python keyword libraries
    assignment_blocks.py parses ,copy/,run fenced blocks (used by dapr-workflow-aspire,
                         which builds the app from the assignments, and by dapr-bindings page 2,
                         which runs its restart Run block verbatim); a heredoc is one command
    dev_dashboard.py     reads the Dapr Dev Dashboard API (actor counts, IDs, state, reminders, timers,
                         Invoke, State records, and workflow instances, status, custom status,
                         history and Waiting on) for the dapr-actors and dapr-workflows-actors suites
    sidecar_logs.py      tails each Dapr sidecar's own log (`<app>/.dapr/logs/*_daprd_*.log`, which
                         `dapr run -f` never prints) for a demo that didn't get ready; used by
                         dapr-workflows-actors, whose workflow also uploads those files
    ports.py             checks demo ports the way `dapr run` does before it starts a sidecar: no
                         instance in `dapr list` claims them and each one binds. A curl probe is
                         not enough: a sidecar in graceful shutdown stops answering while
                         `dapr list` still shows it (dapr-workflows-actors' `Wait For The Ports
                         To Be Free`)
    tests/               pytest unit tests for the libraries
  docsync/
    check_doc_sync.py    the doc-sync presence checker (a standalone Python script)
    tests/               pytest unit tests for it
  ci/                    scripts that reproduce each track's sandbox in CI
    setup-dapr-101.sh       (reads pins via read_pin.py, clones the demo repo, inits Dapr; writes
                            DAPR_CLI_VERSION/DAPR_RUNTIME_VERSION to GITHUB_ENV for the ch2 suite)
    setup-dapr-workflow-aspire.sh (as setup-dapr-workflow-101.sh, plus the Aspire CLI at the lab's
                            pin and the Dapr Dev Dashboard binary at the module's pin)
    setup-dapr-secrets.sh   (reads pins via read_pin.py, sources dapr-secrets/scripts/seed-vault.sh)
    setup-dapr-pubsub.sh    (reads pins via read_pin.py, clones the demo repo, inits Dapr)
    setup-dapr-bindings.sh  (as setup-dapr-pubsub.sh, then sources dapr-bindings/scripts/start-postgres.sh)
    setup-dapr-workflow-101.sh (as setup-dapr-pubsub.sh)
    setup-dapr-actors.sh (as setup-dapr-pubsub.sh, then the Dapr Dev Dashboard at the module's pin)
    setup-dapr-agents.sh (as setup-dapr-actors.sh, plus secrets.json from $OPENAI_API_KEY and `uv sync` per demo app)
    setup-dapr-workflows-actors.sh (as setup-dapr-actors.sh, with the dapr-workflows-actors pins)
    setup-durable-agents.sh (the odd one out: no Dapr and no runtime pin. Installs the Diagrid CLI at
                         the module's pin, logs in with $DIAGRID_API_KEY, creates and selects one
                         project per leg with page 1's `--wait --use`, and exports its name as
                         DURABLE_AGENTS_CI_PROJECT. `setup-durable-agents.sh teardown` deletes that
                         one project, by its exact name, never by pattern)
    durable-agents-project-pattern.txt  the ci-durable-agents-* name pattern, read by both
                         setup-durable-agents.sh (teardown) and the sweeper
    sweep_durable_agents_projects.py  the scheduled sweeper for leaked ci-durable-agents-* projects
                         (sweep-durable-agents-projects.yml); tests in ci/tests/
    read_pin.py, validate-lab.sh, check_lab_paths.py   2.0 lab helpers; tests in ci/tests/
                         (test_read_pin, test_validate_lab, test_check_lab_paths, test_sandbox_setup,
                         test_pubsub_lab_setup, test_pubsub_pins, test_dapr101_pages,
                         test_dapr101_pins, test_dapr_init, test_bindings_lab_setup,
                         test_bindings_pins, test_workflow_aspire_lab_setup,
                         test_workflow_aspire_pins, test_workflows_actors_lab_setup)
    dapr-init.sh         sourced by setup-dapr-101/secrets/pubsub/bindings/workflow-101/workflow-aspire.sh: `dapr init`.
                         In CI it first reserves the host ports Dapr publishes that sit in the kernel's ephemeral
                         range (sysctl net.ipv4.ip_local_reserved_ports), so an outgoing connection cannot be
                         given one, and it retries when a port was taken before that
  results/               (gitignored) output dirs from local/CI runs
```

## How a suite is structured

Each runnable challenge has one suite at `<track>/<n>-<slug>/tests/challenge.robot`. A suite
imports the shared resources/variables by **relative path** back into `tools/track-tester/`,
and defines one test case per language, tagged `dotnet` / `java` / `python` / `javascript` / `typescript`.

Example (`dapr-workflow-101/2-task-chaining/tests/challenge.robot`, abbreviated):

```robot
*** Settings ***
Name              Ch2 Task Chaining
Resource          ../../../tools/track-tester/resources/dapr.resource
Variables         ../../../tools/track-tester/variables/dapr_workflow_101.py
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}        ${TEMPDIR}/dapr-workflow-101-ch2.log
${STARTED_1}  {"jumpId":"jump-001"}

*** Test Cases ***
DotNet Chain Of Four Activities
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Run And Expect RC Zero    dotnet build    ${WF101_BASE}/${DEMO2}[dotnet]/Engineering
    Walk Through Task Chaining    dotnet
```

Notes that trip people up:

- **Paths are relative to `tools/track-tester/`**, not to the suite. That's why `robot`
  is always invoked from inside `tools/track-tester/` and suites are addressed as
  `../../<track>/...`.
- **`${WF101_BASE}`** etc. come from the `Variables` file and resolve to the demo-repo
  checkout (see variable resolution below).
- **Escaping expected output**: Dapr double-JSON-encodes string workflow outputs, so the
  status response contains escaped inner quotes. In Robot, `\\"` collapses to a single
  backslash-quote at runtime, matching the escaped substring in the real response.
- **A trailing `# doc-sync coverage` comment block** lists commands that the suite performs
  implicitly (via `cwd=` or `bash -c '… && …'`) rather than as literal command strings, so
  the doc-sync checker can still find them. Keep it accurate when you edit a suite.

## Shared keyword libraries

### `resources/dapr.resource` — generic Dapr process lifecycle + assertions

| Keyword | Purpose |
| --- | --- |
| `Start Background Process` | Launch a command non-blocking under an alias, merging stdout+stderr into a fresh log file. |
| `Wait Until Log Contains` | Poll a log file for a substring until it appears or times out (default 60s). |
| `File Should Contain` | Assert a file contains a substring. |
| `Stop Process With SIGINT` | Gracefully stop a background process **and its whole tree**. Sends SIGINT to the tracked process's group, as a Ctrl+C would; if that doesn't stop it within the timeout (15 s), walks the real OS PID tree and SIGKILLs every descendant. The SIGINT only reaches the Dapr CLI when the CLI *is* the tracked process, so suites start it as `exec dapr run …` (a venv wrapper as `exec bash -c '… && exec dapr run …'`). Without `exec`, Linux's `/bin/sh` (dash) forks the command, `dapr run` then calls `setpgid(0,0)` and moves into its own process group, and the SIGINT only hits the shell: every stop waits out the timeout and ends in the tree-kill. macOS's `/bin/sh` (bash) execs a single command, so this only shows on Linux CI. The tree-kill stays as the safety net: `daprd` and the app run in process groups of their own and otherwise survive as orphans squatting fixed ports, corrupting the next test. **Do not "simplify" this to a single-PID kill.** |
| `Stop Process With SIGINT If Running` | For teardowns: calls `Stop Process With SIGINT` only when the alias still runs, so a test that failed before its start (or between a stop and a restart) doesn't add a `ProcessLookupError`. |
| `Run And Expect RC Zero` | Run a command to completion; fail unless it exits 0. Returns the result (with `.stdout`). |
| `Assert Command Output Contains` | Run (rc 0) and assert stdout contains a substring. |
| `Run Multi-App And Assert Markers` | Start a multi-app `dapr run -f .` and wait for each expected log marker, then stop. |
| `Assert Redis Keys Contain` | Assert a key exists in the Dapr Redis container via `redis-cli KEYS`. |
| `Assert Version Line Matches Minor` | Assert a `dapr -v` style `<label>: X.Y.Z` line matches the major.minor of a pinned version, with any patch or pre-release suffix — so a patch bump doesn't fail a suite but a minor/major bump does. |
| `Wait Until App Responds` | Language-agnostic readiness probe: curl the app port until the connection succeeds (any HTTP response ⇒ rc 0; refused ⇒ rc 7). Avoids depending on framework log lines. |
| `Capture Command Output` | Run (rc 0) and return stripped stdout — for example an ID extracted by an assignment's curl/grep/sed pipeline. |
| `Wait Until Command Output Contains` | Poll a command until its output contains a substring. |

### `resources/actors.resource` and `libraries/dev_dashboard.py` — dapr-actors

`actors.resource` imports `dapr.resource`, the `dev_dashboard.py` library and `dapr_actors.py`, and adds the
keywords every actors page shares: the port checks, `Run The Clean Start` (the page's two commands),
`Seed A Stray Key`, `Start The Demo` (ready when the app answers and the sidecar lists the actor type),
`Stop The Demo` and `Build Step For`. `dev_dashboard.py` reads the Dapr Dev Dashboard API at
`DEV_DASHBOARD_URL`: `Wait Until Actor Type Count`, `Actor Ids`, `Actor State Value`, `Actor State Key`,
`Actor Reminder Names`, `Actor Timer Names`, `Invoke Actor Via Dashboard` and `State Value`, so a suite
fails when the Dashboard stops showing what a page tells learners to look at. Every actor keyword takes
`app_id` (default `operations`, so the dapr-actors suites are unchanged; the dapr-workflows-actors suites
pass `sensor-grid`).

### `resources/workflows_actors.resource` and the workflow keywords — dapr-workflows-actors

`workflows_actors.resource` imports `dapr.resource`, `dev_dashboard.py` and `dapr_workflows_actors.py`, and
holds what every page of this lab shares: the port checks for both apps (`The Demo Ports Should Be Free`,
`Wait For The Ports To Be Free`) and `Run The Clean Start` (the page's two commands). The page suites add their
own keywords as they are written. `dev_dashboard.py` adds the workflow keywords, which take the app that hosts
the workflows (`engineering`) first: `Workflow Instances`, `Wait Until Workflow Status`, `Workflow Custom Status`
(the Dashboard API returns the custom status with protobuf wrapper bytes in front; the keyword strips them and
unquotes a JSON string), `Workflow Waiting On` (the page's Waiting on list, derived from the history because the
API has no field for it) and `Workflow History Event Types`. Suites clean up only workflows whose IDs start with
`TRACK_WF_PREFIXES` and never run `purge --all`.

### `resources/agents.resource` and the workflow functions of `libraries/dev_dashboard.py` — dapr-agents

`agents.resource` imports `dapr.resource`, `dev_dashboard.py` and `dapr_agents.py`. Keywords: `Start Agent Demo` / `Stop Agent Demo` (`dapr run -f .`
in a demo folder, ready when the Dashboard lists each app as healthy), `Start Agent Task` (POST `/agent/run`, returns
the instance ID), `Wait Until Agent Instance Completed`, and the Dashboard keywords `Dashboard Workflow Status`,
`Dashboard Workflow Activities`, `Dashboard Workflow Instances`, `Dashboard Child Workflows` and `Dashboard App Components`.
Suites assert structure only (log markers, statuses, activity names), never LLM wording. CI needs the
`OPENAI_API_KEY` repo secret and skips with a notice when it is empty.

### `resources/workflow.resource` — workflow-specific (imports `dapr.resource`)

| Keyword | Purpose |
| --- | --- |
| `Start Workflow App` | Start the app in the background, then wait until it responds. |
| `Enable Testcontainers Reuse` | Idempotently set `testcontainers.reuse.enable=true` so two Java apps in the same suite can share one container. |
| `Wait Until Workflow Completed` | Poll the Dapr workflow status endpoint until `"runtimeStatus":"COMPLETED"`, then optionally assert the output contains an expected substring. |

### `resources/aspire.resource` — `aspire run` (imports `dapr.resource`)

| Keyword | Purpose |
| --- | --- |
| `Start Aspire Run` | Start a page's `aspire run` command in the background as `exec aspire run …`, so a group SIGINT stops the AppHost and every resource like `Ctrl+C`. |
| `Wait Until Loopback Host Answers` | Poll a URL with a loopback `Host` header (the Dapr Dev Dashboard bound to `0.0.0.0` rejects any other) until it answers with a 2xx status. |
| `Aspire Resources` | The display names of the running AppHost's resources from `aspire describe --format Json`, the default-visible ones or, with `hidden=${True}`, all of them. |
| `Aspire Resource Pid` | The process ID of one resource, to assert it did not restart. |
| `Capture Aspire Logs And Stop App` | For teardowns: save `aspire logs` and `aspire export` next to the report while the AppHost runs, stop `aspire run`, and wait until the given ports are free for the next suite. |

### `libraries/assignment_blocks.py`

A Python keyword library used by **dapr-workflow-aspire**, whose learner builds the app from an
empty folder: the two files the learner pastes come from `,copy` fenced blocks (mapped to their
destination by a manifest), every other file is written by a `bash,run` block with a quoted heredoc,
and every command is a `bash,run` (or `shell,run`) block. This module parses those blocks so the
suite can reconstruct the app exactly as the assignments describe, catching drift in the tooling
(Aspire CLI, NuGet packages) the pages depend on. A heredoc (`cat > <file> <<'EOF'` … `EOF`) is
one command with its body kept verbatim, including blank lines and `#:package` lines.
`Apply Challenge` takes `rewrite_from=/root/university-labs rewrite_to=${TRACKS_SRC_DIR}`, so the
pages' anchored `cd` runs in the suite's checkout.

## Variable resolution (where the code under test comes from)

The `variables/*.py` files resolve the demo-repo checkout used by the suites:

```python
TRACKS_SRC_DIR = os.environ.get("TRACKS_SRC_DIR") or os.path.expanduser("~/university-labs")
WF101_BASE = os.path.join(TRACKS_SRC_DIR, "workflow")
```

- If `TRACKS_SRC_DIR` is set, suites use that checkout (CI sets it; locally you can point it
  at an existing clone). Otherwise they fall back to `~/university-labs`, where the `ci/` setup
  scripts clone the repo.
- No `--variable` flag is needed — the suites read the env var directly via these files.
- Every track derives its own base from the same variable: `variables/dapr_secrets.py` gives
  `SECRETS_BASE`, `dapr_bindings.py` gives `BINDINGS_BASE`, and so on. `dapr_secrets.py` also owns
  the expected denied/missing error constants, so a Dapr upgrade that changes the wording fails
  the suite instead of silently drifting from the assignment.

## doc-sync

`docsync/check_doc_sync.py` is a standalone script asserting every **runnable** command in an
`assignment.md` appears in the neighboring suite (a *presence* check, not proof of execution).

- A fenced block counts as runnable only when its info string is `bash` with a `run` flag
  (e.g. ` ```bash,run `). A plain ` ```bash ``` ` block is not required to be covered.
- `<summary>…</summary>` language markers map a command to a language (`.NET`→dotnet,
  `Python`→python, `Java`→java, `JavaScript`→javascript, `TypeScript`→typescript; longest key first so "JavaScript"
  wins over "Java").
- Commands performed via `cwd=`/`bash -c` in the suite are covered by the trailing
  `# doc-sync coverage` comment lines in the suite.
- A heredoc in a Run block (`cat > <file> <<'EOF'` … `EOF`) is one command, body included. It is
  covered when its whole text is in the suite, also as a `# doc-sync coverage` block with one `#`
  in front of each line; a changed body line makes it uncovered.
- `--require-anchored-cd` (used for 2.0 labs, e.g. in `test-dapr-secrets.yml`) also fails on a
  relative `cd` in a runnable block that comes before any absolute `cd` on the page. A 2.0 lab's
  terminals keep their folder and running processes across pages, so `working_directory` in
  `tabs.hcl` only holds for the first page: each page that changes folder first runs a Run block
  that goes to the lab folder (`cd /root/university-labs/secrets` for dapr-secrets) and
  then uses relative paths.

Run it:

```bash
(cd tools/track-tester && uv run python docsync/check_doc_sync.py \
  ../../dapr-101/4-service-invocation-api/assignment.md \
  ../../dapr-101/4-service-invocation-api/tests/challenge.robot)
```

## Running the harness

Everything runs from **`tools/track-tester/`** via `uv` (so paths to suites are
`../../<track>/...`). The examples wrap that in a subshell so you can paste from the repo root.

```bash
# One-time: reproduce the sandbox (installs the Dapr CLI, runs `dapr init` — this re-inits your
# local Dapr). Needs Docker running. The 2.0 labs clone the demo repo to ~/university-labs at
# their `tracks_src_ref` pin.
bash tools/track-tester/ci/setup-dapr-101.sh        # dapr-101 (clones the demo repo, installs the Dapr CLI,
                                                    # guards the runtime MAJOR.MINOR, inits Dapr)
bash tools/track-tester/ci/setup-dapr-secrets.sh    # dapr-secrets (clones the demo repo,
                                                    # pins the Dapr CLI, starts+seeds Vault)
bash tools/track-tester/ci/setup-dapr-pubsub.sh     # dapr-pubsub (clones the demo repo,
                                                    # installs the Dapr CLI, inits Dapr)
bash tools/track-tester/ci/setup-dapr-bindings.sh   # dapr-bindings (as dapr-pubsub, then starts
                                                    # the bindings-postgres container)
bash tools/track-tester/ci/setup-dapr-workflow-101.sh  # dapr-workflow-101 (as dapr-pubsub)
bash tools/track-tester/ci/setup-dapr-agents.sh     # dapr-agents (as dapr-actors, plus secrets.json from $OPENAI_API_KEY)
bash tools/track-tester/ci/setup-dapr-actors.sh     # dapr-actors (as dapr-pubsub, then starts the Dapr Dev Dashboard
                                                    # at the module's pin on DEV_DASHBOARD_PORT, default 9090)
bash tools/track-tester/ci/setup-dapr-workflows-actors.sh  # dapr-workflows-actors (as dapr-actors)
bash tools/track-tester/ci/setup-dapr-workflow-aspire.sh  # dapr-workflow-aspire (as dapr-pubsub, plus the
                                                    # Aspire CLI and the Dapr Dev Dashboard in ~/.aspire-lab/bin;
                                                    # put that folder first on PATH)

# durable-agents is the odd one out and does NOT belong in the list above: it runs no Dapr, takes
# an argument, needs $DIAGRID_API_KEY, and CREATES A REAL DIAGRID PROJECT in a shared org.
export DIAGRID_API_KEY=...   # CI's key, or your own: diagrid login first if you prefer
export OPENAI_API_KEY=...    # pages 2 to 4 call the model
# The teardown learns which project to delete from $DURABLE_AGENTS_CI_PROJECT, which the setup
# half writes to $GITHUB_ENV. Outside CI there is no $GITHUB_ENV, so the name is only printed --
# and a teardown run as a separate command then finds an empty variable, says "nothing to delete",
# exits 0 and LEAVES THE PROJECT IN THE SHARED ORG. Give the script a $GITHUB_ENV of your own and
# source it, so the two halves are one shell:
envfile=$(mktemp)
GITHUB_ENV="$envfile" bash tools/track-tester/ci/setup-durable-agents.sh setup langgraph
set -a; . "$envfile"; set +a      # TRACKS_SRC_DIR, DURABLE_AGENTS_CI_PROJECT, ...
(cd tools/track-tester && uv run robot --include langgraph \
  ../../durable-agents/1-durable-agents/tests/challenge.robot)
bash tools/track-tester/ci/setup-durable-agents.sh teardown    # deletes that one project
rm -f "$envfile"
# Or, if a run died and left one behind, let sweep-durable-agents-projects.yml remove it (daily),
# or delete it by its exact name -- never by pattern. A local run's project is named after the
# shell's PID, which GitHub has no run for, so the sweeper also deletes it once it is two hours
# old: run the teardown when you finish, and don't keep a local project overnight.
#   diagrid project list | grep ci-durable-agents-   # read, then delete one at a time
#   diagrid project delete ci-durable-agents-<n>-<framework> --yes --wait

# Optional: point the suites at an existing demo-repo checkout instead of ~/university-labs.
export TRACKS_SRC_DIR="$HOME/dev/diagrid-labs/university-labs"

# Sync harness deps.
(cd tools/track-tester && uv sync)

# Run one challenge (all languages).
(cd tools/track-tester && uv run robot ../../dapr-workflow-101/2-task-chaining/tests/challenge.robot)

# Run a whole track; --name gives the combined run a clean title.
(cd tools/track-tester && uv run robot --name "Dapr Workflow 101" ../../dapr-workflow-101/*/tests/challenge.robot)

# Filter by language tag (--include/--exclude, repeatable; --include ORs).
(cd tools/track-tester && uv run robot --include python ../../dapr-workflow-101/*/tests/challenge.robot)

# Dry run (resolve syntax/keywords, run nothing — fast, no Docker/Dapr).
(cd tools/track-tester && uv run robot --dryrun ../../dapr-workflow-101/*/tests/challenge.robot)

# Choose an output dir (Robot writes output.xml/log.html/report.html there).
(cd tools/track-tester && uv run robot --outputdir results/ch2 ../../dapr-workflow-101/2-task-chaining/tests/challenge.robot)

# Merge separate runs into one indexed report (as CI does).
(cd tools/track-tester && uv run rebot --outputdir results/combined --name dapr-workflow-101 results/*/output.xml)

# Harness unit tests (docsync + libraries).
(cd tools/track-tester && uv run pytest -v)
```

See `tools/track-tester/README.md` for the full run reference, macOS caveats (Docker daemon,
Homebrew-vs-`/usr/local/bin` Dapr shadowing, per-language runtime notes), and limitations.

## CI workflows

Thirteen workflows in `.github/workflows/`: the ten track workflows below run the suites, plus
`lab-validate.yml` and `image-links.yml`, which run on every PR (see "Instruqt 2.0 labs"), and
`sweep-durable-agents-projects.yml` (see the end of this section). Each triggers on a
**daily schedule**, on **`workflow_dispatch`**, and on **pull requests** touching the track,
the harness (`tools/track-tester/**`), or the workflow file. On a failed schedule or manual run
(never a PR run), a `report` job opens or updates a single **`drift-report`** GitHub issue that
names the failing legs and gives `gh run download` commands for the Robot reports. After a passing
run on `main` (not a PR), a `close-report` job closes that track's open issue, matching the exact
titles its `report` job uses, so every track workflow closes its own issue once it is green again.

| Workflow | Track | Schedule (UTC) | Jobs / matrix |
| --- | --- | --- | --- |
| `test-dapr-101.yml` | `dapr-101` | 06:00 daily | `changes` (path filter); gated doc-sync and per-language matrix: dotnet, java, python, javascript, shared; aggregate `dapr-101-result` |
| `test-dapr-workflow-aspire.yml` | `dapr-workflow-aspire` | 06:30 daily | `changes` (path filter); gated doc-sync and one `build-and-run` leg (.NET 10, Aspire CLI, Dapr Dev Dashboard; the page suites in order); aggregate `dapr-workflow-aspire-result` |
| `test-dapr-secrets.yml` | `dapr-secrets` | 06:45 daily | `changes` (path filter); gated doc-sync and per-language matrix: dotnet, java, python, shared; aggregate `dapr-secrets-result` |
| `test-dapr-pubsub.yml` | `dapr-pubsub` | 07:00 daily | `changes` (path filter); gated doc-sync and per-language matrix: dotnet, java, python, shared; aggregate `dapr-pubsub-result` |
| `test-dapr-bindings.yml` | `dapr-bindings` | 07:15 daily | `changes` (path filter); gated doc-sync and per-language matrix: dotnet, java, python, shared; aggregate `dapr-bindings-result` |
| `test-dapr-workflow-101.yml` | `dapr-workflow-101` | 07:30 daily | `changes` (path filter); gated doc-sync and per-language matrix: dotnet, java, python, typescript, shared; aggregate `dapr-workflow-101-result` |
| `test-dapr-actors.yml` | `dapr-actors` | 07:45 daily | `changes` (path filter); gated doc-sync and per-language matrix: dotnet, java, python, typescript, shared; aggregate `dapr-actors-result`; the setup script also starts the Dapr Dev Dashboard |
| `test-dapr-agents.yml` | `dapr-agents` | 07:45 Mondays | `changes` (path filter); gated doc-sync, a `guard` job (skips with a notice when the `OPENAI_API_KEY` secret is empty) and one `python` job; aggregate `dapr-agents-result` |
| `test-dapr-workflows-actors.yml` | `dapr-workflows-actors` | 08:00 daily | `changes` (path filter); gated doc-sync and per-language matrix: dotnet, java, python, typescript, shared; aggregate `dapr-workflows-actors-result`; the setup script also starts the Dapr Dev Dashboard |
| `test-durable-agents.yml` | `durable-agents` | 08:15 daily | `changes` (path filter); gated doc-sync, a `guard` job (skips with a notice when `DIAGRID_API_KEY` or `OPENAI_API_KEY` is empty) and a per-**framework** matrix: crewai, langgraph, strands, no `shared` leg; aggregate `durable-agents-result`. The only workflow with a `concurrency` group, and the only one that creates and deletes a real Diagrid project |

Details worth knowing when editing CI:

- **Sandbox setup** is done by `tools/track-tester/ci/setup-*.sh`; **language runtimes** are
  provisioned by the workflow's `setup-dotnet`/`setup-java`/`setup-python`/`setup-node` steps,
  not by the setup scripts.
- The dapr-secrets workflow runs a fourth matrix leg, `shared`, for the language-agnostic
  tests (it inverts the language tags with `--exclude`), starts and seeds a **HashiCorp Vault**
  container for challenge 4 (via the sourceable `dapr-secrets/scripts/seed-vault.sh`), and guards
  the pinned Dapr runtime version: `ci/setup-dapr-secrets.sh` reads the Dapr CLI pin from
  `modules/dapr-sandbox/versions.hcl` and the runtime pin from `dapr-secrets/versions.hcl` with
  `ci/read_pin.py`, so each pin lives in exactly one place. The demo repo is checked out at
  `tracks_src_ref`. The workflow's `changes` job gates the other jobs by path so the required
  `dapr-secrets-result` check still reports on PRs that don't touch the track. A pre-test failure is recorded in `failed-<leg>.txt`
  so the drift-report issue names the step that broke rather than reporting a test failure.
- The dapr-pubsub workflow follows the same shape as dapr-secrets (`changes` gate, `shared` leg,
  aggregate `dapr-pubsub-result`). It has no seed step: the challenge 6 suite starts and removes its
  own RabbitMQ container from the assignment's Run block. Pins come from `modules/dapr-sandbox/versions.hcl`
  and `dapr-pubsub/versions.hcl`.
- The dapr-bindings workflow has the same shape (`changes` gate, `shared` leg, aggregate
  `dapr-bindings-result`). `ci/setup-dapr-bindings.sh` starts `bindings-postgres` with the lab's own
  `scripts/start-postgres.sh`, the function the sandbox runs at boot, because challenges 2 to 4
  need it. The challenge 2 suite reads the page's restart Run block from the assignment and runs it,
  also while the demo runs. Pins come from `modules/dapr-sandbox/versions.hcl` and
  `dapr-bindings/versions.hcl`; every lab pins module `3.3.1` (pre-pulls runtime 1.19.2, Dapr Dev Dashboard 0.0.32).
- The dapr-workflow-101 workflow has the same shape (`changes` gate, `shared` leg, aggregate
  `dapr-workflow-101-result`) plus a `typescript` leg with a Set up Node step (`node_major` from
  `modules/dapr-sandbox/versions.hcl`) that runs `npm ci` in every TypeScript demo before the timed
  run. The Java leg pre-warms every pom under `workflow/java`. No service is started: the workflow
  history lives in the Redis container that `dapr init` starts. Pins come from
  `modules/dapr-sandbox/versions.hcl` and `dapr-workflow-101/versions.hcl`; `dapr-workflow-101`
  pins module `3.3.1`.
- The dapr-actors workflow has the same shape as dapr-workflow-101 (`changes` gate, `shared` leg,
  aggregate `dapr-actors-result`, a `typescript` leg with `npm ci` per demo, a Java pre-warm of every
  pom under `actors/java`). `ci/setup-dapr-actors.sh` also installs the Dapr Dev Dashboard at
  `dev_dashboard_version` from `modules/dapr-sandbox/versions.hcl` and starts it with the sandbox's
  arguments, because every page's suite checks the Dashboard's Actor data. Pins come from
  `modules/dapr-sandbox/versions.hcl` and `dapr-actors/versions.hcl`; `dapr-actors` pins module `3.3.1`.
- The dapr-workflows-actors workflow is the dapr-actors workflow with five pages (`workflows-actors/java`
  has two poms per demo, so the Java pre-warm walks ten poms or more, and every TypeScript demo app gets
  `npm ci`). Its setup script, `ci/setup-dapr-workflows-actors.sh`, differs only in the lab folder. Pins come from
  `modules/dapr-sandbox/versions.hcl` and `dapr-workflows-actors/versions.hcl`; it pins module `3.3.1`.
- The dapr-101 workflow has the same shape (`changes` gate, `shared` leg, aggregate `dapr-101-result`) plus a
  `javascript` leg with a Set up Node step (`node_major` from `modules/dapr-sandbox/versions.hcl`). The Java
  leg reads `java_version` from the same file (the demos need JDK 21 or older) and pre-warms every pom under
  `dapr-101/java`. `ci/setup-dapr-101.sh` writes `DAPR_CLI_VERSION` and `DAPR_RUNTIME_VERSION` to
  `GITHUB_ENV` for the challenge 2 suite. Pins come from `modules/dapr-sandbox/versions.hcl` and
  `dapr-101/versions.hcl`.
- The dapr-workflow-aspire workflow has the 2.0 shape (`changes` gate, doc-sync, aggregate
  `dapr-workflow-aspire-result`) with one `build-and-run` leg instead of a language matrix: the lab
  is .NET only and the pages build one app, so the page suites run in page order in one job (each
  leaves the solution in its page's end state, and rebuilds the earlier pages from their
  assignments when it runs alone). `ci/setup-dapr-workflow-aspire.sh` installs the Aspire CLI at
  `aspire_cli_version` (read with `read_pin.py`) and the Dapr Dev Dashboard binary at the module's
  `dev_dashboard_version` into `~/.aspire-lab/bin`, first on PATH. The job collects
  `~/.aspire/logs` into the artifact.
- The durable-agents workflow is the odd one out, and in four ways. **Its matrix is per
  framework, not per language** (`crewai`, `langgraph`, `strands`): the track is Python only and
  what the learner picks on page 1 is the agent framework. **There is no `shared` leg**, because
  every test carries a framework tag — page 1's carry all three, pages 2 to 4's one each — so the
  three legs already run every test and an inverse filter would select nothing. **Each leg runs
  the four page suites in one job, in page order**, because they share a project, the
  `damage-control` registration and each other's state: page 1 registers the agent, page 3 leaves
  the `fault-4471` run behind and page 4 reads it and then purges it. **And each leg creates its
  own Diagrid project**, `ci-durable-agents-<run id>-<framework>`, with page 1's own
  `--wait --use` flags, selected so the pages' commands carry no `--project`; a project per
  framework is what keeps the fixed instance ID `fault-4471` unambiguous across the three.
  `ci/setup-durable-agents.sh` does the login, the create and the proof that `diagrid workflow
  list` and `diagrid dev run` resolve that project unqualified; `setup-durable-agents.sh teardown`,
  run `if: always()`, deletes that one project by its exact name. It does **not** create the agent:
  `diagrid agent create damage-control --wait` is page 1's command and page 1's suite is where it
  is tested. `diagrid agent delete damage-control --wait --yes` — page 2's framework-switch
  command, which no suite can run — is exercised as the last action of a leg, after page 4.
  There is no `dapr init` and no runtime guard: the lab runs no local Dapr.
- **`sweep-durable-agents-projects.yml`** removes `ci-durable-agents-*` projects that a dead
  runner left in the shared org, daily at 07:45 UTC, half an hour before the durable-agents
  workflow. The rules are in `tools/track-tester/ci/sweep_durable_agents_projects.py` and its
  tests: the name matches `ci/durable-agents-project-pattern.txt`, the GitHub run in the name has
  finished (a run GitHub has no record of counts as finished, any other error from GitHub means
  keep), the project is at least two hours old, and no more than ten qualify, or it deletes
  nothing and fails. It deletes one project per `diagrid project delete` call. A manual run is a
  dry run unless `dry_run` is unticked, and a PR that changes the sweeper runs it as a dry run
  against the real org. It opens no `drift-report` issue; a failed run is GitHub's own failure
  notification.
- Each per-language leg runs **every** challenge even if an earlier one fails (the `if !`
  guard is exempt from `set -e`), writes a `failed-<leg>.txt` summary, merges per-challenge
  results with `rebot`, and uploads a `robot-<lang>` artifact.

## Conventions & gotchas for agents

- **Run `robot`/`rebot`/`pytest` from `tools/track-tester/`** (via `uv run`). Suite paths are
  relative to that directory.
- **Never simplify `Stop Process With SIGINT`** to a single-PID kill — the tree-kill fallback
  is load-bearing on Linux CI (orphaned `daprd`/app processes squat fixed ports).
- **Start `dapr run` with `exec`** in `Start Background Process` / `Start Workflow App`
  (`exec dapr run -f .`, `exec uv run dapr run -f .`, `exec bash -c '… && exec dapr run -f .'`).
  Without it, dash forks the command on Linux CI and `dapr run` moves into its own process group,
  so the stop's SIGINT never reaches the CLI and each stop waits 15 s for the tree-kill. The page's
  `dapr run -f .` is still a substring, so doc-sync coverage holds.
- **Keep assignment annotations and the `# doc-sync coverage` comments in sync** with the
  suite; otherwise the doc-sync job fails.
- **A drift-test failure is often a *correct* signal**, not a harness bug — the upstream
  demo code changed, or an assignment's expected output no longer matches. Read the failing
  Robot `report.html`/`log.html` before assuming the test is wrong.
- **The Aspire 17 pin in `dapr-workflow-aspire`** lives only in its `versions.hcl`
  (`aspire_cli_version`). The pages repeat it (`aspire new --version`, the `#:package` lines of
  `apphost.cs`) and the suites fail when they differ; `lab-setup.sh`, CI and the harness variables
  read it. `ASPIRE_RESOURCE_SERVICE_ENDPOINT_URL` in `apphost.run.json` must stay a loopback URL, or
  the AppHost crashes.
- Only edit tracks in place and push to the relevant Instruqt track — there is no local
  "run the track" path for learners.
