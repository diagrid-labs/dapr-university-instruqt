# Console tab spike

This lab is not a lesson. It exists to settle how the Diagrid Console can live inside an Instruqt 2.0 lab, before the Durable Agents track is built on the assumption that it can. Delete the lab once the questions are answered.

The whole track depends on this. From page 2 onward the Console is where every lesson lands — the agent registry, the executions, and the step graph that proves a crashed run resumed.

## Already answered: an iframe will not work

The first attempt used an `external_website` tab. It failed, and the reason is worth recording because it rules out a whole class of fix.

`https://catalyst.diagrid.io` redirects (301) to `https://catalyst.r1.diagrid.io`, whose response carries:

```
Content-Security-Policy: ... ; frame-ancestors 'self'
```

That refuses every origin except the Console's own, which is the **"catalyst.r1.diagrid.io refused to connect"** in the tab. There is no `X-Frame-Options` header — the CSP directive is doing it, and the learner's own browser enforces it, so no Instruqt-side setting changes the outcome.

This tab now uses **`virtual_browser`** instead, which runs a real browser rather than embedding a frame. The questions below are about that.

## Question 1 — does the Console render in the Web Browser tab?

Open the **Diagrid Console** tab.

- **It renders:** the approach works. The Console can sit beside the instructions for the whole track, which is what pages 2 and 3 want.
- **It does not:** stop and say so on the issue. That is a spec problem rather than a lab problem, and the track does not work as designed.

## Question 2 — does a login complete there?

Log in, or create a free account, exactly as a learner would on page 1.

Two things to watch, both of which have bitten embedded consoles before:

- **A third-party identity provider** that behaves differently from the Console itself.
- **An OAuth redirect** that leaves the browser somewhere unexpected.

Then switch to the **Editor** tab and back, and confirm the session is still there.

## Question 3 — does copy and paste work?

This one is not optional, because page 1 of the real track depends on it.

The learner runs `diagrid login --no-browser` in the terminal, which prints a device code they must get into the Console. The docs claim the Web Browser tab supports "interactions an iframe can't, such as copy and paste" — confirm it.

In the **Terminal** tab, run:

```bash
echo "SPIKE-TEST-CODE-4471"
```

Select it, copy it, and paste it into any text field in the Console tab. Record whether a plain select-copy-paste works, and whether you needed a keyboard shortcut that differs from the host's.

**If copy and paste does not work between the terminal and the Console, page 1 needs rewriting** — the device-code flow stops being a thirty-second step and becomes a transcription exercise.

## Question 4 — does the idle timer count this as activity?

The Instruqt docs do not define what counts as learner activity, so this has to be measured rather than looked up.

This lab's idle timeout is deliberately **5 minutes** rather than the usual 10.

Work only inside the Console tab — scroll, click, read — and touch nothing else. Then watch for the idle warning.

- **The warning appears:** a learner reading a step graph can be idled out mid-lesson. The real lab needs a longer `idle` timeout, or the page needs to tell them to click elsewhere now and then. Note how long it took.
- **No warning:** nothing to change.

## What to do with the answers

Put them on [DEV-1031](https://linear.app/diagrid/issue/DEV-1031). Answers 1 and 4 decide `layouts.hcl` and possibly the `idle` block; answer 3 decides whether page 1's login section survives as written.

## One thing this spike already found

Look at `versions.hcl`. It passes `dapr_runtime_version` even though this lab runs no Dapr, because `dapr-sandbox` 3.3.1 fails when that value is empty.

The real Durable Agents lab must not pass it — it runs no local Dapr at all. That is one of the changes Part C ([DEV-1033](https://linear.app/diagrid/issue/DEV-1033)) has to make to the module, and it is now confirmed rather than assumed.
