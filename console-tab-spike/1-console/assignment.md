# Console tab spike

This lab is not a lesson. It exists to answer three questions about putting the Diagrid Console in an Instruqt 2.0 tab, before the Durable Agents track is built on the assumption that it works. Delete the lab once the questions are answered.

The whole track depends on this. From page 2 onward, the Console is where every lesson lands — the agent registry, the executions, the step graph that proves a crashed run resumed. If it cannot be reached from inside a lab, the spec needs revisiting rather than patching.

## Question 1 — does it render inside the tab?

Open the **Diagrid Console** tab in the top-right panel.

- **It renders:** `external_website` works as a normal tab. Nothing else to change.
- **It is blank, or shows a refused-to-connect error:** `X-Frame-Options` or a `frame-ancestors` CSP is blocking the embed, and the tab needs `open_in_new_window = true`. Say which of the two you saw — a blank frame and an explicit browser error are different failures.

Record the answer, then open your browser's devtools console and note any frame-related error text verbatim.

## Question 2 — does a login complete inside the tab?

Log in, or create a free account, exactly as a learner would on page 1 of the real track.

Watch for the two places this usually breaks:

- **A third-party identity provider** that refuses to render in a frame even when the Console itself does.
- **An OAuth redirect** that lands outside the frame, leaving the tab on a dead page while the real session exists somewhere you cannot see.

If the login completes, note whether the session is still there when you switch to the **Editor** tab and back.

## Question 3 — does the idle timer keep counting?

Only if question 1 or 2 forced a detached window.

This lab's idle timeout is deliberately **5 minutes** rather than the usual 10, so you do not have to wait around.

Leave the lab open, work only inside the detached Console window — scroll, click, read — and do nothing in the Instruqt tab itself. Then watch for the idle warning.

- **The warning appears anyway:** a learner reading a step graph can be idled out of their sandbox mid-lesson. The real lab needs a longer `idle` timeout, or the page needs to tell them to click back into the lab now and then. Note how long it took.
- **No warning:** activity in the detached window counts. Nothing to change.

## What to do with the answers

Put them on [DEV-1031](https://linear.app/diagrid/issue/DEV-1031), then:

- Questions 1 and 3 decide `layouts.hcl` and possibly the `idle` block in the real lab.
- **If the Console cannot be reached at all,** stop and say so on the issue. That is a spec problem, not a lab problem, and the track does not work as designed.

## One thing this spike already found

Look at `versions.hcl`. It passes `dapr_runtime_version` even though this lab runs no Dapr, because `dapr-sandbox` 3.3.1 fails when that value is empty.

The real Durable Agents lab must not pass it — it runs no local Dapr at all. That is one of the changes Part C ([DEV-1033](https://linear.app/diagrid/issue/DEV-1033)) has to make to the module, and it is confirmed here rather than assumed.
