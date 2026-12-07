*** Settings ***
Name              Ch1 Durable Agents Setup
Documentation     Drift test for durable-agents page 1, the account-and-setup page. The page has four
...               Run blocks: `diagrid login --no-browser`, `diagrid whoami`,
...               `diagrid project create meridian-repair --wait --use` and
...               `diagrid agent create damage-control --wait`. This suite runs the two that CI can
...               run, and checks the state the other two are supposed to leave behind.
...
...               **This suite cannot test the sign-up flow, and nothing here pretends it does.** The
...               page's first two steps are a human creating a Diagrid account in a browser and
...               confirming a device code in a second browser tab. CI authenticates with an API key
...               (`diagrid login --api-key`, in ci/setup-durable-agents.sh), which is a different code
...               path from `diagrid login --no-browser` and skips the account creation entirely. So
...               `diagrid login --no-browser` appears only in the doc-sync coverage block at the
...               bottom: it is listed, not exercised. Review Focus 1 (the account-failure fallback on
...               the page) is for the same reason untestable and is a human review item.
...
...               `diagrid project create meridian-repair --wait --use` is also listed rather than run.
...               CI creates its own project per matrix leg (`ci-durable-agents-<run id>-<framework>`,
...               see the track design spec section 8.2) in an org shared with colleagues, so a suite
...               that ran the page's literal create would leave a stray `meridian-repair` behind that
...               the teardown is forbidden to delete. What the suite checks instead is the property
...               the page's command exists to produce: a project is selected, and it holds the agent.
...
...               Framework-independent: page 1 is the same in CrewAI, LangGraph and Strands, so every
...               test carries all three tags and runs in whichever leg CI selects. It is also the
...               suite that creates `damage-control` for the leg, so run it before the page 2 to 4
...               suites.
Resource          ../../../tools/track-tester/resources/dapr.resource
# The track-wide literals (APP_ID, DA_BASE, the per-framework demo folders). Keyed by framework,
# not by language, unlike every other variables file in that directory.
Variables         ../../../tools/track-tester/variables/durable_agents.py

*** Test Cases ***
The CLI Is Logged In
    [Documentation]    The page's `diagrid whoami`, run exactly as the page prints it. The page
    ...    quotes its output, so the `Organization:` line is asserted as well as the exit code.
    ...    `User:` is not: CI authenticates with an API key, which has no user behind it.
    [Tags]    crewai    langgraph    strands
    Assert Command Output Contains    diagrid whoami    Organization:

A Project Is Selected
    [Documentation]    The property `diagrid project create meridian-repair --wait --use` exists to
    ...    produce. `--use` makes the new project the default, and a `diagrid` command that takes no
    ...    `--project` flag fails without one -- the CLI answers "Set the default project using:
    ...    diagrid project list / diagrid project use <project>" and exits non-zero. So an
    ...    unqualified `diagrid agent list` that exits 0 is the check: a project is selected and it
    ...    exists. Asserting the name `meridian-repair` would be wrong here, because CI's project is
    ...    named for its run (spec section 8.2).
    ...
    ...    Under CI that inference is tightened into a name check. setup-durable-agents.sh exports
    ...    DURABLE_AGENTS_CI_PROJECT, and `diagrid workflow list` names the project it resolved in
    ...    its own output -- `No workflow executions found in project "<name>" that match the
    ...    selection filters`, which page 4 quotes and which exits 0 on an empty list. So the
    ...    selected project is read back from the CLI rather than assumed. Locally the variable is
    ...    unset and the rc-0 inference is all there is, which is why both are here.
    ...
    ...    **Without `--id`, deliberately**, where pages 3 and 4 pass `--id damage-control`. `--id`
    ...    is an optional filter, and this test runs BEFORE `The Agent Exists` (Robot runs tests in
    ...    file order), so `damage-control` is not registered yet. Whether an unknown `--id` takes
    ...    the empty-list path or errors is not established, and this test does not need to find
    ...    out: the plain form prints the same line with the same project name in it. The `--id`
    ...    form is covered where the agent does exist, on pages 3 and 4.
    [Tags]    crewai    langgraph    strands
    Run And Expect RC Zero    diagrid project list
    Run And Expect RC Zero    diagrid agent list
    ${expected}=    Get Environment Variable    DURABLE_AGENTS_CI_PROJECT    ${EMPTY}
    IF    '${expected}' != '${EMPTY}'
        ${listing}=    Run Process    diagrid workflow list    shell=True
        ...    stderr=STDOUT
        Should Contain    ${listing.stdout}    ${expected}
        ...    msg=The selected project is not ${expected}. A command with no --project flag would run against the wrong project, so every later page would act somewhere this run does not own.
    ELSE
        Log    DURABLE_AGENTS_CI_PROJECT is unset, so selection is inferred from rc 0 only. Under CI the name is checked.    INFO
    END

The Agent Exists
    [Documentation]    The page's `diagrid agent create damage-control --wait`, and then the agent
    ...    in `diagrid agent list`. Pages 2 to 4 all connect as this app ID.
    [Tags]    crewai    langgraph    strands
    Create The Agent If It Is Missing
    Assert Command Output Contains    diagrid agent list    ${APP_ID}

The Three Framework Folders The Page Names Are There
    [Documentation]    Section 6 of the page sends the learner to the Editor to pick between the
    ...    top-level `crewai`, `langgraph` and `strands` folders of the demo repo, and those are
    ...    exactly what this test checks. The demo folders inside them (`demo1-damage-control` and
    ...    the rest) are page 2's and page 3's to name, and their suites' to check.
    ...
    ...    Each framework name is also its folder name, so the loop below doubles as a check that
    ...    the shared variables file still knows all three: a framework renamed upstream would
    ...    break the page's folder list and the DEMO1 lookup together.
    [Tags]    crewai    langgraph    strands
    FOR    ${framework}    IN    crewai    langgraph    strands
        Directory Should Exist    ${DA_BASE}/${framework}
        Dictionary Should Contain Key    ${DEMO1}    ${framework}
    END

*** Keywords ***
Create The Agent If It Is Missing
    # The page's command, run literally -- but only when the agent is not already registered.
    # `agent create` on an existing agent fails, and this suite has to be re-runnable against a
    # project that a previous leg (or a previous local run) already set up. The usual case in CI is
    # a fresh per-run project, where the branch below runs the page's command as written.
    #
    # Which branch ran is logged, because the two are worth very different amounts. Taking the
    # second branch means `The Agent Exists` passed without the page's command having been run at
    # all, and a green that proved nothing should be visible in log.html rather than inferred.
    ${list}=    Run Process    diagrid agent list    shell=True    stderr=STDOUT
    ${exists}=    Run Keyword And Return Status    Should Contain    ${list.stdout}    ${APP_ID}
    IF    not ${exists}
        Log    ${APP_ID} is not registered, so the page's `diagrid agent create damage-control --wait` runs here for real. This is the CI case (a fresh per-run project) and the only pass on which that command is tested.    INFO
        Run And Expect RC Zero    diagrid agent create damage-control --wait
    ELSE
        Log    ${APP_ID} was ALREADY registered, so the page's `diagrid agent create damage-control --wait` was NOT run on this pass and is NOT covered by this result. Only the assertions that follow are.    WARN
    END

# doc-sync coverage. The two commands below are the page's; neither is run by this suite, for the
# reasons in the suite documentation above.
#   diagrid login --no-browser
#   diagrid project create meridian-repair --wait --use
