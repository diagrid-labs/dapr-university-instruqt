# Instruqt 2.0 admin runbook: dapr-secrets lab

Audience: the track owner, who has Instruqt admin rights and GitHub admin rights for
`diagrid-labs/dapr-university-instruqt`, and does every step by hand. Instruqt team slug: `diagrid`.

Do the sections in order. Section 1 to 7 prepare things; nothing is reachable by learners until
section 12 (embed), so merging early is safe.

**About UI paths.** Menu, field and button names were checked against https://docs.labs.instruqt.com/
on 2026-11-10 but have not been clicked through; steps marked *(docs, not verified)* are the ones
whose exact wording the docs do not spell out. If your UI differs, look for the closest menu with
the same name, do the equivalent, and write the real path next to the step. Facts about what Instruqt does
(module import reads the default branch, versions are cut in the UI, no CLI publish) are listed
in `docs/instruqt-2-spike-checklist.md`, Part 1.

**Pins used in this runbook** (all live in the repo, never repeat them elsewhere):

| Pin | Value | File |
| --- | --- | --- |
| Dapr CLI | the value of `dapr_cli_version` | `modules/dapr-sandbox/versions.hcl` (`dapr_cli_version`) |
| Pre-pulled Dapr runtime | the value of `prewarm_dapr_runtime_version` | `modules/dapr-sandbox/versions.hcl` (`prewarm_dapr_runtime_version`) |
| Lab Dapr runtime | the value of `dapr_runtime_version`, once per lab, equal to the pre-pulled runtime | every 2.0 lab's `versions.hcl`: `dapr-101/`, `dapr-secrets/`, `dapr-pubsub/`, `dapr-bindings/`, `dapr-workflow-101/`, `dapr-actors/` and `dapr-agents/` (`dapr_runtime_version`) |
| Demo repo commit | full SHA, once per lab | every 2.0 lab's `versions.hcl`: `dapr-101/`, `dapr-secrets/`, `dapr-pubsub/`, `dapr-bindings/`, `dapr-workflow-101/`, `dapr-actors/` and `dapr-agents/` (`tracks_src_ref`) |
| Module version used by the lab | the value of `version`, once per lab | every 2.0 lab's `versions.hcl`: `dapr-101/`, `dapr-secrets/`, `dapr-pubsub/`, `dapr-bindings/`, `dapr-workflow-101/`, `dapr-actors/` and `dapr-agents/` (`module "sandbox"`, `version`) |
| Image the VM boots from | `diagrid/<image-name>:<tag>` | `modules/dapr-sandbox/versions.hcl` (`image_ref`) |
| RabbitMQ image (dapr-pubsub page 6) | `rabbitmq:<tag>-management` | `modules/dapr-sandbox/scripts/prewarm.sh`, `dapr-pubsub/6-swap-the-broker/assignment.md`, `tools/track-tester/variables/dapr_pubsub.py`; `test_pubsub_pins.py` fails when they differ |
| Postgres image (dapr-bindings) | `postgres:<tag>` | `modules/dapr-sandbox/scripts/prewarm.sh`, `dapr-bindings/scripts/start-postgres.sh`, `dapr-bindings/2-postgres-output-binding/assignment.md`, `tools/track-tester/variables/dapr_bindings.py`; `test_bindings_pins.py` fails when they differ |

Sections 1 to 12 set up `dapr-secrets`. "Module 2.0.0 / dapr-pubsub" and "Checkpoint B" add the
second lab, "Module 3.1.0 / dapr-bindings" adds the bindings lab, and "Module 3.2.0 /
dapr-workflow-101" moves every lab to runtime 1.19.2 and adds the workflow lab, and "Module 3.3.0 /
dapr-actors" moves every lab to Dapr Dev Dashboard 0.0.32 and adds the actors lab; the maintenance
procedures at the end cover the labs.

---

## 1. Authorize the Instruqt GitHub App

Instruqt reads the repo through its GitHub App. Needed for module import, lab import and branch
previews.

1. Instruqt management interface, team `diagrid`: **Integrations** -> **Version control**
   (`/manage/diagrid/version-control`). Not the sidebar's other "Integrations" section, which is
   for LTI and webhooks.
2. Click **Add GitHub account**. This installs the Instruqt GitHub App on a GitHub organization;
   pick `diagrid-labs`.
3. On GitHub, limit the app's repository access to `diagrid-labs/dapr-university-instruqt` and
   confirm *(GitHub's own install screen; the Instruqt docs only say you "choose which
   repositories it can access")*.
4. Back in Instruqt, reload the Version control page.

If `diagrid-labs` was already added earlier, don't add it again: click **Configure on GitHub**
next to the account and add `dapr-university-instruqt` to the repositories the app can access.

**Expected:** `diagrid-labs` is listed with a connected state and `dapr-university-instruqt`
appears as an available repository when you reach the import screens in sections 7 and 9.
If the repository is missing from those screens, the GitHub App has no access to it: use
**Configure on GitHub** next to the account (step 4 above).

---

## 2. Build the `dapr-sandbox` image

The image holds Docker Engine, .NET SDK 10.0, JDK 17 + Maven, Python 3.12 + uv, Node.js 24 +
npm, the Dapr CLI (`dapr_cli_version`), code-server (`code_server_version`, the labs' Editor tab)
and the Dapr Dev Dashboard (`dev_dashboard_version`, the Dapr Dev Dashboard tab), with NuGet/Maven/uv caches warm and the container images pulled. It
must be built by hand: there is no CLI or API to build or publish images.

1. In a terminal on the feature branch (`feat/dapr-secrets-instruqt-2-lab`), from the repo root:

   ```bash
   modules/dapr-sandbox/scripts/render-image-script.sh
   head -12 modules/dapr-sandbox/scripts/image.sh
   ```

   The render script writes `modules/dapr-sandbox/scripts/image.sh` (pass a path to write
   somewhere else, or `-` to print it). That file is committed: commit the re-rendered file with
   any change to a pin, `install-tools.sh`, `prewarm.sh` or `sandbox-setup.sh`. The harness test
   `test_committed_image_script_is_up_to_date` fails on the PR when it is stale.

   **Expected:** the script prints `Wrote modules/dapr-sandbox/scripts/image.sh`, and the file starts with `#!/usr/bin/env bash`, `set -euo pipefail` and the
   `export DOTNET_SDK_CHANNEL=10.0`, `JAVA_VERSION=17`, `NODE_MAJOR=24`,
   `DAPR_CLI_VERSION=<dapr_cli_version>`, `PREWARM_DAPR_RUNTIME_VERSION=<prewarm_dapr_runtime_version>`
   lines (values come from `modules/dapr-sandbox/versions.hcl`, for example `DAPR_CLI_VERSION=1.19.1`). If it fails, the message names the missing pin.
2. Instruqt sidebar: **Building blocks** -> **Images** -> **Create image**.
   - There is no name field here; the image is named when you publish (step 8).
   - Base image: under **System images** pick `ubuntu`, then **Version** `24.04`. Do not leave
     Version on the default **Latest**: `install-tools.sh` was tested on 24.04.
     (A `docker` system image with Docker Engine preinstalled also exists. Stay on `ubuntu`
     24.04: `install-tools.sh` installs Docker itself, and that is the combination that was tested.)
   - **Machine:** Large (options: Small, Medium (default), Large, Extra large).
   - **Disk:** 60 GB (range 20 to 500 GB, default 40 GB). The disk size carries into every VM
     booted from the image.
   - Click **Start building**.

   **Expected:** a build session opens with three panels: Terminal, Editor and Display. The
   session runs for at most two hours and is reclaimed after 15 minutes with no activity.
3. Get `image.sh` into the session. Pick one:
   - Download it from your pushed branch in the session terminal (after you committed and pushed
     the re-rendered file; the script contains no secrets):

     ```bash
     curl -fsSL https://raw.githubusercontent.com/diagrid-labs/dapr-university-instruqt/<branch>/modules/dapr-sandbox/scripts/image.sh -o "$HOME/image.sh"
     ```

   - Or open `modules/dapr-sandbox/scripts/image.sh` locally, copy its contents, create a file
     named `image.sh` in the session's Editor panel and paste.
4. **The session terminal runs `sh` (dash), not bash.** Bash-only syntax typed into it fails, for
   example `${PIPESTATUS[0]}` with `Bad substitution`. So start a bash shell first, and run every
   command below from it:

   ```sh
   bash
   ```

   Always run `image.sh` with `bash`, never with `sh image.sh` or `. image.sh`: dash stops at
   `set -o pipefail` on line 2 with `Illegal option -o pipefail`.

   In that bash shell, find the file first. Don't assume a folder: the terminal starts in `/`,
   the Editor may save the file in `/` or in the home folder, and the session user is not
   always `root`. This finds it in either place and keeps its path in `IMAGE_SH`:

   ```bash
   IMAGE_SH=$(ls "$HOME/image.sh" /image.sh 2>/dev/null | head -1)
   echo "${IMAGE_SH:-image.sh not found}"
   head -12 "$IMAGE_SH"
   ```

   If it prints `image.sh not found`, look for it with
   `find / -xdev -name 'image.sh' 2>/dev/null` and set `IMAGE_SH` to the path it shows.

   **Expected:** the first lines are the shebang, `set -euo pipefail` and the `export ...` pin
   lines from step 1. If they aren't, you pasted the wrong file. For example, `install-tools.sh`
   on its own stops with "ERROR: required environment variable ... is not set".
   Then run it, with the log in the home folder, and watch for errors:

   ```bash
   bash "$IMAGE_SH" 2>&1 | tee "$HOME/image-build.log"; echo "image.sh exit: ${PIPESTATUS[0]}"
   ```

   **Expected:** the last line is `image.sh exit: 0`. Any other number means the script stopped
   early: don't publish, and find the cause in the log. The script prints nothing after the last
   package-cache build (the final `npm ci`), because the step that installs `sandbox-setup.sh`
   is silent, so the exit line is the only sign that it ran to the end.

   Afterwards, `grep -n -i -E 'warning|error' "$HOME/image-build.log"` lists anything to check
   (for example `could not clone the demo repo`, which means cold package caches).

   **Expected:** it finishes without error in well under the 2 hour limit (the cache pre-warm
   builds Demo1 and the two scoping apps in all three languages, so expect several minutes).
   Do **not** run `dapr init` and do **not** start any container or service: the Image Builder
   saves the state of running services into the image.
5. Verify the toolchain and the version block:

   ```bash
   dotnet --version; java -version; mvn -version; python3 --version; uv --version
   node --version; npm --version; dapr --version; docker --version
   code-server --version; diagrid-dev-dashboard --version
   ```

   **Expected:** .NET `10.0.x`, Java 17, Python 3.12, Node `v24.x`, the Dapr CLI at the value of `dapr_cli_version` in `modules/dapr-sandbox/versions.hcl`, a working
   Docker, and code-server and the Dapr Dev Dashboard at the values of `code_server_version` and
   `dev_dashboard_version`. (`dapr --version` prints the CLI version and `Runtime version: n/a` because `dapr init`
   has not run, which is correct.)

   Then check that the shared setup script is in the image and complete:

   ```bash
   ls -l /usr/local/lib/dapr-sandbox/sandbox-setup.sh
   grep -c 'dapr init done' /usr/local/lib/dapr-sandbox/sandbox-setup.sh
   ```

   **Expected:** the file exists and is executable (`-rwxr-xr-x`), and `grep` prints `1`. That line
   is near the end of the script, so a `1` means the file wasn't cut off.
   Without it, every lab on the module fails at boot with `the sandbox image has no
   /usr/local/lib/dapr-sandbox/sandbox-setup.sh`. That is what happened with
   `diagrid/dapr-sandbox-7:v1`: the Dapr Dev Dashboard version check passed, but the file was missing.
6. Verify that the pre-pull happened:

   ```bash
   docker images
   ```

   **Expected:** the list contains every image in `PREWARM_IMAGES` in
   `modules/dapr-sandbox/scripts/prewarm.sh`: `daprio/dapr` with the tag from
   `prewarm_dapr_runtime_version` in `modules/dapr-sandbox/versions.hcl`, `redis`,
   `openzipkin/zipkin`, `hashicorp/vault:1.20`, `rabbitmq:4.4.0-management` and `postgres:18.7`.
   If the images are missing: the script prints `WARNING: Docker daemon is not reachable` when the
   daemon was not up. Check `whoami` and `id` (is the session user root or in the `docker`
   group?) and `sudo docker info`. `install-tools.sh` installs Docker with `sudo sh get-docker.sh`
   and does not add the user to the `docker` group, so if the session user is not root the
   pre-pull needs `sudo docker pull <image>` (the images are daemon-wide, so that is fine). Pull
   the missing images by hand with `sudo`, then record what you needed in `docs/instruqt-2-spike-checklist.md` (Item 3 finding).
   Do not publish an image without the pre-pull: the 1:30 start budget depends on it.
7. Optional: in the **Checkpoints** rail click **Create**. A checkpoint only lets you roll back
   within this build session; it is not a published version.
8. Click **Publish**. Enter **Image name** `dapr-sandbox`; the **Version** tag is prefilled with
   `v1`, keep it.
9. Write down the full image reference: `diagrid/dapr-sandbox:v1` (format
   `team-slug/image-name:tag`). You need it in section 3. Always keep the tag in the reference: an
   untagged reference resolves to the highest published version, so a later rebuild would change
   the lab without a commit.

**Expected:** the image shows as published under Building blocks -> Images, with a size. To
sanity check, a lab VM that uses it can run `docker images` and `dotnet --version` (this is also
spike Item 3 in `docs/instruqt-2-spike-checklist.md`).

---

## 3. Set `image_ref` on the feature branch

1. Edit `modules/dapr-sandbox/versions.hcl`: set the `default` of the `image_ref` variable from
   `ubuntu:24.04` to the reference from section 2 (for example `diagrid/dapr-sandbox:v1`).
2. Verify formatting and validity:

   ```bash
   instruqt lab format modules/dapr-sandbox && git diff --stat
   instruqt lab validate modules/dapr-sandbox
   tools/track-tester/ci/validate-lab.sh dapr-secrets modules/dapr-sandbox
   ```

   **Expected:** only `versions.hcl` changed; both validations print `[SUCCESS] Lab is valid`.
3. Commit only that file (explicit `git add`, so nothing unrelated is swept in), pushing happens in
   section 4 step 1:

   ```bash
   git add modules/dapr-sandbox/versions.hcl
   git commit -m "feat(modules): set dapr-sandbox image_ref"
   ```

   **Expected:** `git show --stat HEAD` lists only `modules/dapr-sandbox/versions.hcl`.

---

## 4. Verify CI on the pull request

CI has not run on this branch yet (nothing was pushed before this point).

1. Make sure the `image_ref` commit from section 3 step 3 exists (`git log -1 --stat`), then push
   the branch and open a pull request to `main`:

   ```bash
   git push -u origin feat/dapr-secrets-instruqt-2-lab
   gh pr create --base main --title "Instruqt 2.0 dapr-secrets lab" --body "See docs/instruqt-2-runbook.md"
   ```
2. On the PR's **Checks** tab wait for the workflows to finish.

   **Expected:**
   - `lab-validate` (workflow "Validate Instruqt labs", `.github/workflows/lab-validate.yml`) passes.
   - `dapr-secrets-result` (workflow "Test dapr-secrets track", `.github/workflows/test-dapr-secrets.yml`)
     passes. Its upstream jobs `docsync` and `languages (dotnet|java|python|shared)` run because the
     PR touches `dapr-secrets/**`; the Java leg is the slowest (up to 60 minutes).
   - If `languages` fails, open the failed leg's `robot-<lang>` artifact (`report.html`). A failure
     is often a real signal (see the repo `AGENTS.md`); fix before continuing.
3. Check that an unrelated PR does not run (or block on) the secrets tests. The throwaway PR must
   branch from the feature branch and target it (`--base`), not `main`: `main` does not have
   `lab-validate.yml` or the new `test-dapr-secrets.yml` yet, so a PR against `main` would run
   none of the new workflows and show nothing.

   ```bash
   git switch feat/dapr-secrets-instruqt-2-lab
   git switch -c throwaway/ci-skip-check
   echo "" >> dapr-101/README.md
   git add dapr-101/README.md
   git commit -m "throwaway: ci skip check"
   git push -u origin throwaway/ci-skip-check
   gh pr create --base feat/dapr-secrets-instruqt-2-lab --title "throwaway: ci skip check" --body "Delete me"
   ```

   **Expected:** `lab-validate` runs and passes. `dapr-secrets-result` passes while `docsync` and
   `languages (...)` show **Skipped** (the `changes` job found only `dapr-101/README.md` changed
   against the feature branch, nothing relevant).
4. Close the throwaway PR without merging and delete its branch:

   ```bash
   gh pr close throwaway/ci-skip-check --delete-branch
   git switch feat/dapr-secrets-instruqt-2-lab
   ```

---

## 5. Required status checks on `main`

You already created a ruleset on `main`. Edit it so it requires exactly two checks.

1. GitHub -> `diagrid-labs/dapr-university-instruqt` -> **Settings** -> **Rules** -> **Rulesets**
   -> open the existing ruleset for `main` -> **Edit**.
2. Under **Require status checks to pass**, make the list exactly:
   - `lab-validate`
   - `dapr-secrets-result`

   Remove any `languages (dotnet)`, `languages (java)`, `languages (python)`, `languages (shared)`
   or `docsync` entries. Those must not be required: a matrix job that is skipped by its `if` never
   reports its per-language check names, so the merge would wait forever.
3. A check name can only be added after it has run once in the repo, which section 4 did. If it
   is not offered in the picker, wait for the PR run to finish, or type the name and pick it from
   the search results.
4. Before saving, confirm both `lab-validate` and `dapr-secrets-result` actually appear in the
   check picker and are listed in the ruleset. They only appear after each has run once in the
   repo (section 4); if either is missing, stop, do not save a ruleset without it, and re-run
   section 4.
5. Save the ruleset (Enforcement status **Active**).

**Expected:** the PR from section 4 lists the two checks as **Required**. (Settings -> Branches
-> branch protection rules is the older equivalent: **Require status checks to pass before
merging**, same two names.)

---

## 6. Merge the pull request

Merge `feat/dapr-secrets-instruqt-2-lab` into `main` once both required checks are green.

**Expected:** `main` now contains `modules/dapr-sandbox/` and `dapr-secrets/` with the real
`image_ref`. This is safe: learners cannot reach the lab until you embed it (section 12).

Why it must be on `main` first: Instruqt reads the **default branch** of the repo when you import
a module and when you import the lab on branch `main`.

---

## 7. Import and publish the module `diagrid/dapr-sandbox` 1.0.0

1. Instruqt sidebar: **Building blocks** -> **Modules** -> **Import module**.
2. Choose the `diagrid-labs` account, then the repository `diagrid-labs/dapr-university-instruqt`.
   There is no branch to pick: the import reads the repository's default branch (`main`), which
   is why section 6 comes first.
3. **Module name:** `dapr-sandbox`. **Description:** "Ubuntu 24.04 VM with Docker, .NET, Java,
   Python + uv, Node and the Dapr CLI for Dapr University labs". **Module directory:**
   `modules/dapr-sandbox`. Leave **Publish to the community registry** off (visibility "Private:
   only this team", the default).
4. Open the imported module. Outside edit mode, click **Publish version** in the editor header and
   enter `1.0.0` (exactly `MAJOR.MINOR.PATCH`, all numeric).

**Expected:** the module is listed as `diagrid/dapr-sandbox` with version `1.0.0`. A version is
immutable: a later change to `modules/dapr-sandbox/` on `main` does **not** change `1.0.0`, and
Instruqt does not read versions from git tags. New content needs a new version cut by hand (see
"Toolchain bump").

The docs describe module import and lab import from subdirectories of a shared repository
separately, but not a module and a lab in the same repository. If the import is refused, record
the message in `docs/instruqt-2-spike-checklist.md` (Item 4 finding).

If the version you publish differs from `1.0.0`, change `version` in the `module "sandbox"`
block of `dapr-secrets/versions.hcl` to match, in a PR.

---

## 8. Secrets

None expected. The Docker Hub PAT (`DockerUSER`/`DockerPAT`) that the old track used is
intentionally **not** used any more: the daprio, redis, zipkin and vault images are pre-pulled
into the image, and a secret in a VM `environment` would be readable by learners. Do not create
team secrets for this lab (Building blocks -> Secrets stays untouched).

**Expected:** `grep -rn "DockerPAT\|DockerUSER" dapr-secrets/scripts dapr-secrets/*.hcl modules`
finds nothing.

That is about **this** lab. `durable-agents` does need a secret, for a different reason and by a
different route -- see [Module 3.4.0 / durable-agents](#module-340--durable-agents).

---

## 9. Import the lab

Use **Import lab**, never **Connect repository**. Connect is for an empty repository or a lab
that already exists on the platform. Connecting a lab to this repository, which already has
content, makes Instruqt ask "Keep the lab's content" or "Keep the repository's content" and then
**Connect and overwrite** one side.

1. Instruqt: on the **Labs** page click **Import lab** (top right). The dialog is titled "Import
   lab from a Git repository".
2. Pick the `diagrid-labs` account from the dropdown, find `dapr-university-instruqt` and click
   **Select**. If the repository is not listed, the GitHub App has no access: see section 1.
3. Review the settings:
   - **Lab name:** prefilled from the repository name (`dapr-university-instruqt`). Change it to
     `dapr-secrets`.
   - **Branch:** `main` (defaults to the repository's default branch).
   - **Root directory:** change it from `/ (root)` to `dapr-secrets` (the directory that holds
     the lab's HCL files).
4. Click **Import lab**.
5. Importing drops you into edit mode. Leave it without publishing: open the **⋮** next to
   **Publish** and click **Exit edit mode**. Publishing from the UI would commit to `main`.

**Warning:** only a lab connected at the repository root (`/`) can be disconnected, so this one
never can. Check the root directory spelling before you confirm.

From now on, every push to `main` syncs to the lab and is validated on the platform (the docs:
"Every push deploys"). After a push, check the sync status on the lab's overview page; if it isn't
"Success", confirm you pushed to `main` and read the validation error. Don't edit content in the
Instruqt UI: **Publish** there commits back to the repository and creates a second place where
content is authored.

**Expected:** on the **Labs** page the lab shows sync status "Success" with a green checkmark
(the lab's overview page shows whether the latest push was picked up and whether validation
passed). The lab is titled "Dapr Secrets - Safely use secrets in your applications" with chapter
"Dapr Secrets" and four pages (What is the Secrets API; The component and its parameters; Secret
scoping; Swap the provider). The module `diagrid/dapr-sandbox` 1.0.0 resolves with no error in
the lab editor. If it does not, the module was not published (section 7) or the version differs
from `version` in `dapr-secrets/versions.hcl`.

---

## 10. Preview and acceptance play-through

### Previewing a branch

Use this whenever you change the lab, before merging.

1. Push the branch (`git push`).
2. In the lab editor, switch to the branch with the branch selector in the top bar.
3. Click **Play** in the top bar *(docs, not verified: the docs say each branch "can be launched,
   played, and previewed on its own", but don't describe Play after switching branches)*.

**Expected:** the branch plays independently of the live version. If a branch of this
sub-directory lab is not listed, record that in `docs/instruqt-2-spike-checklist.md` (Item 9
finding) and play the lab from `main` after merge instead.

### Acceptance play-through

Start a play with **Play** next to the lab on the **Labs** page (or **Play** in the lab's top
bar). While playing, **Go to creator dashboard** leaves the session running (the dashboard then
shows **Resume** and **Stop**); **Finish & Exit** ends the session and stops the sandbox. When the
lab setup or a check misbehaves, the **Logs** button in the lab's top bar shows the scripts'
output, which learners never see. The start-up script's output only appears there once the script
has ended, so while a start is slow or stuck, follow it on the VM instead (as soon as a terminal
opens): `tail -f /var/log/lab-setup.log` (timestamped setup steps, ending with `done after Ns`)
and `tail -f /var/log/lab-prebuild.log` (the demo builds, which run in the background after the
sandbox is ready).

Play the lab three times (see Timing). In each play go through all four pages in one language
(.NET, Python or Java), so that all three languages are covered by the end. Copy this checklist
into your notes per run.

Layout reminder: instructions on the left; on the right one panel on top with the **Editor** and
**Dapr Dev Dashboard** tabs (Editor open by default), with the **Dapr CLI** and **curl** terminals side by
side underneath. The Dev
Dashboard is Diagrid's Dapr Dev Dashboard on the VM, port 9090 (`systemctl status
dev-dashboard-lab`); it only accepts a `localhost` Host header, which its service tab sends. The Editor is code-server (VS Code in the
browser) on the VM, port 8888, opened on `/root/university-labs/secrets`: a `service`
tab, because the built-in `editor` resource showed no files for a VM target. If it doesn't load,
check `cat /var/log/lab-setup.log` ("code-server listening on port 8888"), `systemctl status
code-server-lab` and `curl -sI http://127.0.0.1:8888/` in a terminal.

| Page | .NET | Python | Java |
| --- | --- | --- | --- |
| 1. What is the Secrets API: instructions render, language `<details>` open, `bash,run` buttons paste into the terminal, Demo1 runs with `dapr run -f .` and the curl call returns the secret | [ ] | [ ] | [ ] |
| 2. The component and its parameters: edit the component in the Editor, save, rerun, the single and bulk calls and `secretKeyRef` step work | [ ] | [ ] | [ ] |
| 3. Secret scoping: app A reads `orderdb-password`, app B is refused (403) after enabling `configFilePath`, app B still reads `payments-api-key` | [ ] | [ ] | [ ] |
| 4. Swap the provider: the app in the swap folder (`Demo3-SwapProvider` in .NET, `demo3-swap-provider` in Python and Java) reads `orderdb-password` from Vault | [ ] | [ ] | [ ] |

Also tick once per run: the Editor opens `/root/university-labs/secrets`; you can move
to the next page without doing the current one (the labs have no page checks); the feedback card
("How did you find the content?") on page 4 accepts a rating and a comment, and the rating shows up
in the lab's Happiness score under Reporting; the **Finish & Exit**
button on page 4 completes the lab; no page asks for a
credential; `env | grep -i -E "pat|token|password"` in the terminal shows nothing sensitive.

If the learner sees nothing useful (no hint at all) record that as a finding: Instruqt may show
only a generic failure for conditions.

### Timing against 1:30

1. Stopwatch: start when you click **Start** on the lab's start screen. Stop when the first
   page is usable (instructions shown and the **Dapr CLI** terminal accepts a command).
2. Do **three runs**, each a fresh session. At least one must be a cold start: wait 10 minutes
   since the last run.
3. The target is **at most 1 minute 30 seconds** for every run.
4. In each run, also check the lab setup finished: in the terminal `ls /var/lib/lab-setup/ready`
   (exists once setup succeeded), `docker ps` (dapr_placement, dapr_scheduler, dapr_redis,
   dapr_zipkin and `vault` running) and `curl -s http://localhost:8200/v1/sys/health`
   (`"initialized":true`). `cat /var/log/lab-setup.log` shows how long each setup step took.
   The demo builds continue in the background: `tail /var/log/lab-prebuild.log` ends with
   `prebuild done` once they finish.
5. If a run is over 1:30, list what was slow (VM boot, image pull, `dapr init`, Vault seeding;
   the Logs show the VM boot as the gap between "Create" and "QEMU VM running") and look for what
   can move into the image or be dropped. Hot starts are the remaining option if the VM boot
   alone uses most of the budget.

### Record the results

Write the outcome (date, three times, languages covered, failed boxes, deviations in the UI
paths above) on the `Finding:` lines of Items 3, 5, 9 and 10 in
`docs/instruqt-2-spike-checklist.md`. Item 10 (the 1:30 timing) is the gate for the embed.

---

## 11. `INSTRUQT_TOKEN` (optional)

Only needed if you want `instruqt lab test diagrid/dapr-secrets` to run from CI or locally. No
workflow in the repo uses it yet, so skip this unless you add such a job.

1. Locally, `instruqt auth login` is enough. For CI you need a token: the team API key is under
   **Settings** -> **API keys** (only team Owners can see it; the eye icon reveals it,
   **Regenerate API Key** rotates it) *(docs, not verified: the docs describe this key for the
   GraphQL API and don't say it is the value `INSTRUQT_TOKEN` expects; confirm with one local run of
   `INSTRUQT_TOKEN=<key> instruqt lab test diagrid/dapr-secrets`)*.
2. For CI: GitHub -> repo **Settings** -> **Secrets and variables** -> **Actions** -> **New
   repository secret**, Name `INSTRUQT_TOKEN`, Value the token.
3. Run locally (needs the lab to be imported, section 9):

   ```bash
   instruqt lab test diagrid/dapr-secrets
   instruqt lab test diagrid/dapr-secrets --ref feat/dapr-secrets-instruqt-2-lab
   ```

**Expected:** exit code 0. `lab test` runs each task's check and solve scripts. The labs no
longer have tasks, so it has nothing of the lab's own to test; what it does then is not verified.
It tests the version on the platform for that branch, not your local files. `lab validate` and
`lab format` need no token.

---

## 12. Embed the lab and replace the old embed

1. In the lab editor click the **Share** icon in the header -> **Embeds** -> **New embed**.
2. Fill in:
   - **Name:** `diagrid-university`
   - **Lab version:** `main` (the default branch)
   - **Access window:** `24 hours` (options: 1 hour, 24 hours, 7 days, 30 days)
   - **Plays per end user:** **Limited** `1` (or **Unlimited** if learners need retries; legacy
     tracks allowed 5 starts)
   - **Embed expires:** `Never`
   - **Allowed sites:** the Diagrid University site origin, scheme and host with no path (for
     example `https://www.diagrid.io`)
3. Click **Create embed**. On the Share tab, copy the iframe snippet shown below the
   **Embed / Kiosk link** (**Copy link** copies only the link).
4. On the Diagrid University site, replace the old Dapr Secrets (legacy track) embed code with
   the new snippet, preview the page and start the lab once.

**Expected:** the iframe starts the lab without sign-in; a play beyond the plays limit, or from a
site that is not in Allowed sites, is refused. Record the snippet shape and any `icp_` parameter
you will want later in `docs/instruqt-2-spike-checklist.md` (Item 11 finding). URL parameters
starting with `icp_` set the lab variable of the same name without the prefix.

For the planned HubSpot-gated access, look at the other access options in the docs: the Embed /
Kiosk link can be shared directly, and there are also play tokens, lab access settings and an LTI
integration.

Do this only after Item 10 (timing) and the play-through are done.

---

## Module 2.0.0 / dapr-pubsub

The shared boot setup moved from `dapr-secrets/scripts/lab-setup.sh` into the module
(`modules/dapr-sandbox/scripts/sandbox-setup.sh`, installed in the image). The new module version
is **2.0.0** (breaking: new required inputs `dapr_runtime_version`, `demo_repo_ref`, `editor_folder`
and a new image).

All of this work sits on one branch, `feat/dapr-pubsub-lab`, but Instruqt reads `main` when you
build the image, import the module and sync a lab. So it goes to `main` in **three merges**, in
this order. Do not rebase or split `feat/dapr-pubsub-lab` itself: cut a branch per merge from
`main` and cherry-pick the commits listed for it.

| Merge | Commits on `feat/dapr-pubsub-lab` | What it changes | Merge when |
| --- | --- | --- | --- |
| **A1** | `c61c9ea^..048e6fc` (docs, spec, plan and the `modules/` changes) plus `54afa5f` (module image guard, from the final fix wave) | `docs/`, `modules/dapr-sandbox/`, harness tests | first; safe, because `dapr-secrets` still pins the published module 1.0.2 |
| **A2** | `271f99b` (`dapr-secrets` onto the shared setup and module 2.0.0) plus `a6518e2` (`instruqt lab format` of `dapr-secrets/versions.hcl`) | `dapr-secrets/` | only after module 2.0.0 is published (step 4) |
| **B** | `8401692^..HEAD` (the `dapr-pubsub` lab, its CI and docs, and the final fix wave's `dapr-pubsub` changes) | `dapr-pubsub/`, its workflow, harness, `AGENTS.md`, this runbook | only after A2 is live and verified (Checkpoint B) |

A1 and A2 were checked on their own: cherry-picked onto `main` at `b594fb1`, the harness pytest suite,
`instruqt lab format` and `validate-lab.sh dapr-secrets modules/dapr-sandbox` all pass.

1. **Baseline first.** Start the live `dapr-secrets` lab (still on module 1.0.2), open a terminal
   and run `grep 'done after' /var/log/lab-setup.log`. Record the seconds here before touching
   anything else:

   - Baseline `done after` (module 1.0.2): 52 s (date: 2026-11-17)

2. **Merge A1.** From an up-to-date `main`:

   ```bash
   git switch -c part-a1-module-2 main
   git cherry-pick c61c9ea^..048e6fc
   git cherry-pick 54afa5f
   git push -u origin part-a1-module-2
   ```

   Open the PR into `main`. `lab-validate` and `dapr-secrets-result` must be green; merge it. The
   published module 1.0.2 is immutable, so the live `dapr-secrets` lab does not change.

3. **Build the image from `main` and merge `image_ref`.**
   1. On `main`, render the image script: `modules/dapr-sandbox/scripts/render-image-script.sh`
      (writes `modules/dapr-sandbox/scripts/image.sh`).
   2. Build and publish the image as in section 2 (from the system `ubuntu` 24.04 base this needs a
      new image name, see "Toolchain bump" step 3).
   3. On a new branch from `main`, set `image_ref` in `modules/dapr-sandbox/versions.hcl` to the new
      reference (only the owner knows it after the build), commit only that file, open a PR and
      merge it once `lab-validate` is green.

4. **Publish module 2.0.0.** In the Instruqt UI: Building blocks > Modules > `diagrid/dapr-sandbox`
   > refresh, then **Publish version** `2.0.0`. It now holds the module of A1 with the new
   `image_ref`.

5. **Merge A2 and compare.** Do not merge A2 until module 2.0.0 is published (step 4): the merge
   syncs `dapr-secrets`, and a sync that pins an unpublished version fails with `version 2.0.0 of
   diagrid/dapr-sandbox is not published: not found` until the next push under `dapr-secrets/`.

   ```bash
   git switch -c part-a2-dapr-secrets-module-2 main
   git cherry-pick 271f99b a6518e2
   git push -u origin part-a2-dapr-secrets-module-2
   ```

   Merge the PR once `lab-validate` and `dapr-secrets-result` are green. Wait for the lab sync,
   start `dapr-secrets` live and run `grep 'done after' /var/log/lab-setup.log` again. It must not
   be slower than the baseline from step 1. Then click through the four pages and confirm `ls /var/lib/lab-setup/ready`, `jq --version` and `curl -s
   http://localhost:8200/v1/sys/health`.

   - New `done after`: 56 s (date: 2026-11-17). Baseline: 52 s. Accepted by the owner: 4 s slower, measured from one start each.

## Checkpoint B: dapr-pubsub lab

Do this after the steps in "Module 2.0.0 / dapr-pubsub" above (Checkpoint A) are done: A1 and A2
merged, module 2.0.0 published and `dapr-secrets` live and verified on it.

1. **Open PR B and test it in CI.** Merge `main` into `feat/dapr-pubsub-lab` (A1, the `image_ref`
   change and A2 are already there as cherry-picks, so only the `dapr-pubsub` work remains in the
   diff), push, and open the PR `feat/dapr-pubsub-lab` into `main`. It touches `dapr-pubsub/**`, so
   its `pull_request` trigger runs "Test dapr-pubsub track" (`test-dapr-pubsub.yml`). CI has not run
   for `dapr-pubsub` before. **Expected:** `lab-validate`, `dapr-secrets-result` and
   `dapr-pubsub-result` are green (the Java leg is the slowest). Fix drift before merging.
   Dispatching the workflow by name (`gh workflow run test-dapr-pubsub.yml`) only works once the file
   is on `main`.
2. **Merge PR B** only when A2 is live and verified (Checkpoint A, step 5).
3. **Create the lab.** In Instruqt create a new lab `dapr-pubsub` connected to the repo, branch
   `main`, **Root directory** `dapr-pubsub`. Wait for the sync.
4. **RabbitMQ tab (spike S3).** Open the RabbitMQ tab in a live run and log in with `guest` /
   `guest`. If the login fails, remove the `rabbitmq` service and tab from the lab and rely on the
   page's curl alternative. The tab is only in the `broker` layout, which page 6 uses, and it
   connects once page 6 step 1 has started RabbitMQ.

   - Result (2026-11-17): `guest` / `guest` logs in through the tab.
5. **Required checks.** In the `main` branch protection add `dapr-pubsub-result` (workflow "Test
   dapr-pubsub track"). The required checks are now exactly `lab-validate`, `dapr-secrets-result`
   and `dapr-pubsub-result`.
6. **Timed live run.** Start the lab, pick one language and play all six pages with a timer.
   **Expected:**
   - total time under 45 minutes;
   - no build or image-pull waits;
   - the `docker run` on page 6 prints no pull progress (the RabbitMQ image is in the sandbox image).

   - Time: ______ min (language: ______, date: ______)

---

## Module 3.1.0 / dapr-bindings

The `dapr-bindings` lab needs two things the `3.0.0` image lacks: the `postgres:18.7` image and warm
package caches for the bindings demos (`modules/dapr-sandbox/scripts/prewarm.sh`). That is a new image
and module version `3.1.0`, with no change to the module's inputs. Only `dapr-bindings/versions.hcl`
pinned `3.1.0` when it was added; all labs now pin `3.2.0` (see "Module 3.2.0 / dapr-workflow-101" below). Postgres itself is started at
boot by the lab's `scripts/start-postgres.sh` (inlined before `scripts/lab-setup.sh` through
`lab_startup_script`), and CI starts it with the same function in `ci/setup-dapr-bindings.sh`.

**Order: merge, then publish `3.1.0`, then create the lab.** A module version can only be
published from `main` (section 7: the import reads the default branch, there is no branch to
pick), so the module changes must be merged first. Merging before the publish is safe here: the
`dapr-bindings` lab does not exist in Instruqt yet, so nothing syncs the unpublished pin, and the
other labs pin the published `3.0.0`, which is immutable. **Do not create the lab before step 3 is
done**: its first sync would fail on the unpublished version, and a lab only re-reads its HCL on
the next push to `main` that changes a file under `dapr-bindings/`.

1. **Build the image and set `image_ref`.** On the feature branch, run
   `modules/dapr-sandbox/scripts/render-image-script.sh` (it writes
   `modules/dapr-sandbox/scripts/image.sh`), commit and push it, and build the image from the
   system `ubuntu` 24.04 base as in section 2. Publish it under the next free image name with tag
   `v1` (after `diagrid/dapr-sandbox-4:v1` that is `dapr-sandbox-5`). On the feature branch set
   `image_ref` in `modules/dapr-sandbox/versions.hcl` to the new reference (section 3), commit
   only that file, and push.
   **Expected:** in the build session, `docker images` lists `postgres:18.7`.
2. **Merge.** On the PR, `lab-validate`, `dapr-101-result`, `dapr-secrets-result`,
   `dapr-pubsub-result` and the new "Test dapr-bindings track" (`dapr-bindings-result`) must be
   green. Then merge.
3. **Publish module `3.1.0`.** Building blocks > Modules > `diagrid/dapr-sandbox` > refresh, then
   **Publish version** `3.1.0` (section 7). It now holds the merged module with the new
   `image_ref`. **Expected:** `3.1.0` shows as published.
4. **Create the lab.** In Instruqt create a new lab `dapr-bindings` with **Import lab** (section 9):
   the repo, branch `main`, **Root directory** `dapr-bindings`. Wait for the sync.
   **Expected:** the sync succeeds. If it fails with `version 3.1.0 of diagrid/dapr-sandbox is not
   published`, publish it (step 3) and push a change under `dapr-bindings/` to sync again.
5. **Required checks.** In the `main` branch protection add `dapr-bindings-result` (workflow "Test
   dapr-bindings track").
6. **Live start.** Start the lab and, in a terminal, record
   `grep 'done after' /var/log/lab-setup.log`; compare it with a `dapr-pubsub` start.
   **Expected:** `docker ps` lists `bindings-postgres`, and the setup log shows no `postgres` pull.
   If the bindings start takes more than about 15 seconds longer than `dapr-pubsub`, move
   `start_postgres` into the background and have page 2 wait for the tables instead.

   - Setup time: ______ s (dapr-pubsub: ______ s)
7. **Timed live run.** Pick one language and play all four pages with a timer. Then start a new
   lab, skip page 2, and play pages 3 and 4. **Expected:**
   - total time under 30 minutes;
   - no build or image-pull waits;
   - pages 3 and 4 work without page 2.

   - Time: ______ min (language: ______, date: ______)
8. **Publish to Dapr University.** Add the track with the text of
   `dapr-bindings/website-description.md`. There is no badge yet: when one exists, add the badge
   lines to `main.hcl` and the final page the way `dapr-pubsub` has them.

---

## Module 3.2.0 / dapr-workflow-101

Module `3.2.0` is a new image with no change to the module's inputs. The image pre-pulls Dapr
runtime 1.19.2 (`prewarm_dapr_runtime_version`) and warms the package caches for the workflow demos
(NuGet, Maven, uv and npm; `modules/dapr-sandbox/scripts/prewarm.sh`). Every 2.0 lab pins `3.2.0`,
including the new `dapr-workflow-101` lab.

The work is in two PRs, merged in this order:

| PR | Branch | What it changes | Merge when |
| --- | --- | --- | --- |
| **#212** | `dev-887-runtime-1-19-2` | runtime 1.19.2 in the module and the four existing labs, the workflow cache pre-warm, the re-rendered `image.sh` | first; safe, because the four labs still pin the published `3.1.0`, which pulls 1.19.2 at boot |
| **PR 2** | `dev-887-dapr-workflow-101` | the `dapr-workflow-101` lab, its suites and CI, and `version = "3.2.0"` in all five labs | only after `3.2.0` is published (step 4) |

**Do not merge PR 2 or import the lab before step 4 is done.** PR 2 changes the `versions.hcl` of
`dapr-101`, `dapr-secrets`, `dapr-pubsub` and `dapr-bindings`, so its merge syncs all four live
labs. A sync that pins an unpublished version fails with `version 3.2.0 of diagrid/dapr-sandbox is
not published: not found`, and publishing afterwards does not clear it: a lab only re-reads its HCL
on the next push to `main` that changes a file under its own folder.

1. **Merge PR #212.** `lab-validate` and the `*-result` checks must be green. The published
   `3.1.0` is immutable, so the live labs only move to runtime 1.19.2 (a pin they already pull at
   boot).
2. **Build the image from `main`.** On an up-to-date `main`, the committed
   `modules/dapr-sandbox/scripts/image.sh` is current (the harness test
   `test_committed_image_script_is_up_to_date` checks it). Build the image from the system `ubuntu`
   24.04 base as in section 2 and publish it under the next free image name with tag `v1` (after
   `diagrid/dapr-sandbox-5:v1` that is `dapr-sandbox-6`; see "Toolchain bump" step 3).
   **Expected:** in the build session, `docker images` lists `daprio/dapr:1.19.2`, and
   `ls ~/.npm/_cacache` shows npm's cache.
3. **Merge the `image_ref` PR.** On a new branch from `main`, set `image_ref` in
   `modules/dapr-sandbox/versions.hcl` to the new reference (section 3), commit only that file,
   open a PR and merge it once `lab-validate` is green. No lab pins an unpublished version yet, so
   this changes nothing live.
4. **Publish module `3.2.0`.** Building blocks > Modules > `diagrid/dapr-sandbox` > refresh, then
   **Publish version** `3.2.0` (section 7). It now holds the module from `main` with the new
   `image_ref`. **Expected:** `3.2.0` shows as published.
5. **Merge PR 2.** Rebase it onto `main` first, so its diff is only the lab and the `3.2.0` pins.
   `lab-validate`, `dapr-101-result`, `dapr-secrets-result`, `dapr-pubsub-result`,
   `dapr-bindings-result` and `dapr-workflow-101-result` must be green. Then merge.
6. **Check the four existing labs synced.** In Instruqt, open `dapr-101`, `dapr-secrets`,
   `dapr-pubsub` and `dapr-bindings` and confirm each sync after the merge succeeded and the lab
   pins `3.2.0`. Start one of them and run `grep 'done after' /var/log/lab-setup.log`.
   **Expected:** no sync error, and the start is not slower than before.
7. **Create the lab.** In Instruqt create a new lab `dapr-workflow-101` with **Import lab**
   (section 9): the repo, branch `main`, **Root directory** `dapr-workflow-101`. Wait for the sync.
   **Expected:** the sync succeeds. If it fails with `version 3.2.0 of diagrid/dapr-sandbox is not
   published`, publish it (step 4) and push a change under `dapr-workflow-101/` to sync again.
8. **Required checks.** In the `main` branch protection add `dapr-workflow-101-result` (workflow
   "Test dapr-workflow-101 track").
9. **Timed live run.** Start the lab, record `grep 'done after' /var/log/lab-setup.log`, and play
   all six pages in one language with a timer. Then start the lab three more times and run only
   page 1's first `dapr run -f .` in each of the other languages, right after the sandbox is ready.
   The pre-build log is `/var/log/lab-prebuild.log`. **Expected:**
   - total time under 45 minutes (the pages say around 40);
   - in every language the first `dapr run -f .` starts without a long build or package download,
     and TypeScript does not fail because `tsx` is not found;
   - the **Workflows** page of the **Dapr Dev Dashboard** shows the jumps and their history as pages 1
     and 6 describe. If it differs, fix the pages' wording.

   - Setup time: ______ s
   - Time: ______ min (language: ______, date: ______)
   - First `dapr run -f .` until ready: .NET ______ s, Python ______ s, Java ______ s,
     TypeScript ______ s
10. **Publish to Dapr University.** Add the track with the text of
    `dapr-workflow-101/website-description.md`. There is no badge yet: when one exists, add the
    badge lines to `main.hcl` and the final page the way `dapr-pubsub` has them.

## Module 3.3.0 / dapr-actors

Module `3.3.0` is a new image with no change to the module's inputs. The image has Dapr Dev Dashboard
0.0.32 (`dev_dashboard_version`), the first version with Actor pages for every SDK the actors demos
use, including .NET `Dapr.Actors.Next`. The shared setup starts it with `--no-promotion` (no
promotion banner) and `--resources-collapsed` (the Resources sidebar starts collapsed). Every 2.0
lab pins `3.3.0`, including the new `dapr-actors` lab.

The work is in two PRs, merged in this order, as for module 3.2.0:

| PR | Branch | What it changes | Merge when |
| --- | --- | --- | --- |
| **PR 1** | `dev-968-module-3-3-0` | Dapr Dev Dashboard 0.0.32 and its start flags in the module, the re-rendered `image.sh`, this section | first; safe, because every lab still pins the published `3.2.0` |
| **PR 2** | `dev-917-actors-track` | the `dapr-actors` lab, its suites and CI, and `version = "3.3.0"` in all seven labs (`dapr-workflow-aspire` included; its AppHost starts its own Dapr Dev Dashboard, which gets the same two flags) | only after `3.3.0` is published (step 4) |

**Do not merge PR 2 or import the lab before step 4 is done**, for the reason given under module
3.2.0: PR 2 syncs all six live labs.

1. **Merge PR 1.** `lab-validate` and the `*-result` checks must be green.
2. **Build the image from `main`** as for module 3.2.0, from the system `ubuntu` 24.04 base, under
   the next free image name with tag `v1` (after `diagrid/dapr-sandbox-6:v1` that is
   `dapr-sandbox-7`). **Expected:** in the build session, `diagrid-dev-dashboard --version` prints
   `0.0.32`.
3. **Merge the `image_ref` PR.** On a new branch from `main`, set `image_ref` in
   `modules/dapr-sandbox/versions.hcl` to the new reference, commit only that file, open a PR and
   merge it once `lab-validate` is green.
4. **Publish module `3.3.0`.** Building blocks > Modules > `diagrid/dapr-sandbox` > refresh, then
   **Publish version** `3.3.0` (section 7). **Expected:** `3.3.0` shows as published.
5. **Merge PR 2.** Rebase it onto `main` first. `lab-validate`, `dapr-101-result`,
   `dapr-secrets-result`, `dapr-pubsub-result`, `dapr-bindings-result`, `dapr-workflow-101-result`
   and `dapr-actors-result` must be green, and the `dapr-workflow-aspire` workflow run on the PR too. Then merge.
6. **Check the six existing labs synced** and pin `3.3.0`. Start one and open the **Dev
   Dashboard** tab. **Expected:** no promotion banner, the Resources sidebar collapsed, and the
   pages the lab uses (Applications, Logs, Workflows, State, Subscriptions, Components) as before.
7. **Create the lab.** In Instruqt create a new lab `dapr-actors` with **Import lab** (section 9):
   the repo, branch `main`, **Root directory** `dapr-actors`.
8. **Required checks.** In the `main` branch protection add `dapr-actors-result` (workflow "Test
   dapr-actors track").
9. **Timed live run.** Start the lab, record `grep 'done after' /var/log/lab-setup.log`, and play
   all four pages in one language with a timer. On page 2, run each frenzy mode five times in every
   language. **Expected:**
   - total time under 30 minutes (the pages say around 25);
   - the first `dapr run -f .` in every language starts without a long build or package download;
   - page 2's `actor` mode always answers 100 and `direct` mode clearly less (1 or 2 locally); Python
     answers every frenzy without an error;
   - the Actors pages of the **Dapr Dev Dashboard** show what each page describes, in every language.

   - Setup time: ______ s
   - Time: ______ min (language: ______, date: ______)
   - Page 2 `direct` results: .NET ______, Python ______, Java ______, TypeScript ______
10. **Publish to Dapr University.** Add the track with the text of
    `dapr-actors/website-description.md`. There is no badge yet.

### Module 3.3.1: the 3.3.0 image fix

The first `3.3.0` image, `diagrid/dapr-sandbox-7:v1`, was published without
`/usr/local/lib/dapr-sandbox/sandbox-setup.sh`. Every 2.0 lab on `3.3.0` then failed at boot with
`the sandbox image has no /usr/local/lib/dapr-sandbox/sandbox-setup.sh`, and #241 rolled them
back to `3.2.0`. The image was rebuilt from the same `image.sh` as `diagrid/dapr-sandbox-8:v1`
(#243) and published as module `3.3.1`, with no other change. Every 2.0 lab pins `3.3.1`. `3.3.0`
stays published but must never be pinned. Section 2 now checks for `sandbox-setup.sh` before an
image is published.

---

## Module 3.4.0 / durable-agents

The first lab in **`diagrid` mode** (`modules/dapr-sandbox` `mode = "diagrid"`): no `dapr init`, no
Dev Dashboard, no Docker. Workflows run on the learner's own Diagrid project, and the Diagrid
Console is a `virtual_browser` tab rather than a process on the VM.

Build and publish exactly as for the earlier modules (Toolchain bump, steps 2 to 7). Two things are
specific to this one.

### Secrets

Section 8 says the reference lab deliberately has none. **This lab has one**, and the reasoning
there does not carry over.

| Secret | Why | How it reaches the app |
| --- | --- | --- |
| `OPENAI_API_KEY` | the agents call `gpt-4.1-mini`; an app started without it stops immediately | `versions.hcl` resolves the team secret and renders it into `scripts/lab-setup.sh`, which appends an `export` to `$HOME/.bashrc` |

**Nothing has to be created.** `OPENAI_API_KEY` already exists as a team secret (Building blocks > Secrets) and is the same one `dapr-agents` and the 1.0 agent tracks
use. The lab picks it up the way `dapr-agents` does:

```hcl
resource "secret" "openai_api_key" {
  reference = "OPENAI_API_KEY"
}

lab_startup_script = template_file("scripts/lab-setup.sh", {
  OPENAI_API_KEY = resource.secret.openai_api_key.value
})
```

The value is resolved at session start and rendered into the `{{OPENAI_API_KEY}}` placeholder in
`lab-setup.sh`; it is never in the repository. Because the renderer is Handlebars, that script
may contain no other double-brace text.

Three things to know about it.

**It must end up as an environment variable, not a file.** All six demo apps read
`os.environ.get("OPENAI_API_KEY")` and none imports `python-dotenv`, so the `.env` pattern the 1.0
agent tracks use does nothing here. Measured in DEV-1032, after a `.env` was written and the app
still stopped with `OPENAI_API_KEY is not set`.

**It must not go through `lab_environment`.** That input's value is written in the lab's
`versions.hcl`, which is committed to a public repo. That is the real objection -- not that a
learner could read it on the VM, which is true either way. Nor can the script read it from the
VM environment: an Instruqt secret is an HCL value, and the platform does not export it into the
sandbox. The `template_file` route above is the only one that works.

**The learner has a root shell on the VM the key lands on.** That is already true of the four 1.0
agent tracks, so it is not new, but it should be written down rather than implied: assume rate
limiting and rotation on the key, because without the LLM proxy there is no per-project ceiling to
fall back on.

The Diagrid side needs no secret at all. Learners log in with `diagrid login --no-browser` on their
own account and create their own project, which is the point of page 1.

### The lab's `network`

A Diagrid-mode lab declares its own `network` with a subnet, because the Console tab is a
`virtual_browser` and a container with no lab network fails at launch with `virtual browser
container has no assigned address`. `durable-agents` uses `10.42.0.0/24`.

The module deliberately does not own this. `modules/dapr-sandbox/README.md` holds the subnet
table; add a row there when a second Diagrid-mode lab appears, and move the `network` into the
module once there are three or four.

### While the sandbox is up, record the boot time

This module keeps one image for both modes, and that rests on an assumption nobody has measured:
that a fatter image costs the learner nothing at boot. A Diagrid-mode lab uses none of the Docker,
.NET, Java or Node.js in the image.

On the first play-through, note the wall-clock from launch to the lab being usable, and compare it
with an existing `dapr-sandbox` lab launched the same way. `grep 'since start' /var/log/lab-setup.log`
in a lab terminal separates image boot from setup work. Put both on
[DEV-1033](https://linear.app/diagrid/issue/DEV-1033) even when they are unremarkable: if the gap
is real, the answer is a second **image** (branch `install-tools.sh` and `prewarm.sh` at build
time, lab passes its own `image_ref`), not a second module.

---

## Maintenance procedures

### Toolchain bump

For a new .NET, JDK, Node, Dapr CLI, code-server, Dapr Dev Dashboard or prewarmed runtime version, and
for any change to `modules/dapr-sandbox/scripts/sandbox-setup.sh` or `prewarm.sh`: both are
installed in the image, so a change to either only reaches a lab after an image rebuild (steps 2
to 4) and a new module version (step 6).

1. Edit the pin in `modules/dapr-sandbox/versions.hcl` (`dotnet_sdk_channel`, `java_version`,
   `node_major`, `dapr_cli_version`, `code_server_version`, `dev_dashboard_version` or
   `prewarm_dapr_runtime_version`).
2. Render the image script: `modules/dapr-sandbox/scripts/render-image-script.sh` (writes
   `modules/dapr-sandbox/scripts/image.sh`), and commit the re-rendered file.
3. Rebuild the image as in section 2 (steps 2 to 9). How it publishes depends on where the build
   session started:
   - **From the system `ubuntu` 24.04 base** (recommended: the image is defined by `image.sh`
     alone): a base image cannot take a new version, so Publish asks for a **new image name**. An
     existing name is refused ("This team already has an image with this name"); use the next free
     one, e.g. `dapr-sandbox-3` with tag `v1` (the module 1.0.2 image is `diagrid/dapr-sandbox-2:v1`).
   - **From the previous image** (**New version** on the image's page, or Create image → Base image
     → **Team**): under **Publish as** pick **a new version of** that image and a new tag (e.g.
     `v2`). The new version is layered on the old one, including anything left over in it.
4. Set `image_ref` in `modules/dapr-sandbox/versions.hcl` to the new reference.
5. Open a PR. `lab-validate`, `dapr-secrets-result` and `dapr-pubsub-result` must pass; merge it.
6. Import/refresh the module and **Publish version** as the next number (for example `2.1.0`;
   section 7). The published versions keep their old image.
7. In `dapr-secrets/versions.hcl` and `dapr-pubsub/versions.hcl`, bump `version` in the
   `module "sandbox"` block to that number and merge by PR (one PR for both labs, or one per lab).
   Only after step 6: the merge syncs each lab whose folder it changes, and a sync that pins a
   version that is not published yet fails with `failed to read hcl files: module "sandbox":
   version X of diagrid/dapr-sandbox is not published: not found`. Publishing afterwards does not
   clear that error; a lab only re-reads its HCL on the next push to `main` that changes a file
   under its own folder.
8. If you bumped `prewarm_dapr_runtime_version`, `dapr_runtime_version` in both
   `dapr-secrets/versions.hcl` and `dapr-pubsub/versions.hcl` must equal it in the same change. The
   harness unit test `test_prewarm_runtime_pin_matches_lab_runtime_pin`
   (`tools/track-tester/ci/tests/test_read_pin.py`, run by `lab-validate`, one case per lab) fails
   the PR when they differ. See "Dapr runtime bump".
9. Preview each lab on the branch (section 10) before merging step 7.

### Demo repo bump

Each lab and its CI use the same commit of `diagrid-labs/university-labs`. The two labs
pin it separately (`dapr-secrets` uses `secrets/`, `dapr-pubsub` uses `pubsub/`), so a bump can
move one lab or both.

1. Pick the new commit and copy its **full 40 character SHA**.
2. In `dapr-secrets/versions.hcl` and/or `dapr-pubsub/versions.hcl` set `tracks_src_ref` to it, in a
   PR.
3. CI tests that exact SHA (`setup-dapr-secrets.sh` and `setup-dapr-pubsub.sh` read the pin). Merge
   when the result check of every lab you bumped is green: `dapr-secrets-result` and/or
   `dapr-pubsub-result`.
4. If the new commit changes a demo's dependencies, rebuild the image so the caches match
   (Toolchain bump, steps 2 to 7): `prewarm.sh` clones the demo repo's default branch, not the
   pinned SHA.

### Dapr runtime bump

1. Set all three pins to the new version: `dapr_runtime_version` in `dapr-secrets/versions.hcl`
   and in `dapr-pubsub/versions.hcl`, and `prewarm_dapr_runtime_version` in
   `modules/dapr-sandbox/versions.hcl`. They must be equal (`test_read_pin.py` checks each lab).
2. Rebuild the image so the new `daprio/dapr` tag is pre-pulled (Toolchain bump, steps 2 to 7).
3. Note how CI treats the runtime: `tools/track-tester/ci/setup-dapr-secrets.sh` and
   `setup-dapr-pubsub.sh` run an unpinned `dapr init` (what a learner gets today) and fail when the
   running runtime's MAJOR.MINOR differs from `dapr_runtime_version`. So a new Dapr minor turns
   both labs' language jobs red (`dapr-secrets-result` and `dapr-pubsub-result`) until you bump the
   pins, which is the intended signal.
4. Re-verify the runtime-dependent output of both labs against the new runtime:
   - `dapr-secrets` challenge 3's denial wording (403 `ERR_PERMISSION_DENIED`, 500
     `ERR_SECRET_GET`); `tools/track-tester/variables/dapr_secrets.py` holds the expected constants.
   - `dapr-pubsub`: the subscription types in the sidecar metadata (`DECLARATIVE`, `PROGRAMMATIC`,
     `STREAMING`, used by the page 1 and 2 checks) and the streaming subscription API, which is
     alpha in Dapr 1.19 (page 2). The `dapr-pubsub-result` suites cover both.
