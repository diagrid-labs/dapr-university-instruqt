*** Settings ***
Name              Ch2 Run The Agent On Diagrid
Documentation     Drift test for durable-agents page 2, the demo 1 page. The suite does what the
...               page does, per framework: go to the demo folder, start the app with
...               `diagrid dev run -f dev-damage-control.yaml --approve`, wait for the readiness
...               line, post the deck 7 fault report with the page's `curl`, and read the run's
...               status back with the page's second `curl`.
...
...               Four things are asserted, and they are the four the page's text rests on:
...               the `READY:` line appears; the app log carries `TOOL 1`, `TOOL 2` and `TOOL 3`
...               in that order; TOOL 3 names the fault and the repair order the page prints
...               (`deck7-plating`, `RO-6812`, derived rather than generated); and the status
...               endpoint reports `WorkflowStatus.COMPLETED` -- the stringified Dapr enum the
...               page quotes, not a bare `COMPLETED`.
...
...               **Nothing here asserts on the POST's HTTP status, on purpose.** `POST /agent/run`
...               answers 200 for a failed run as well as a completed one (the body says which, in
...               `type`), so a 200 proves only that the app answered. The status endpoint is what
...               tells the two apart, and that is what this suite checks.
...
...               **The readiness line is `READY: damage-control accepts runs` and nothing else.**
...               Not `Uvicorn running`: the port is open 2 to 6 seconds before the workflow
...               backend accepts work, and a run posted into that gap came back HTTP 500
...               `context canceled` on 9 of 9 attempts when this was measured. ${READY_LINE} in
...               the shared variables file carries the line; waiting for anything earlier makes
...               this suite flaky in a way that looks like a product bug.
...
...               One test per framework, tagged with that framework alone, so CI's `--include
...               <leg>` selection runs the leg's own test. Each test starts and stops its own app:
...               all three frameworks share the app ID `damage-control` and port 5601, so they
...               cannot overlap. Run the page 1 suite first -- it is what registers the agent
...               these apps connect as.
Resource          ../../../tools/track-tester/resources/dapr.resource
# The track-wide literals (APP_ID, APP_URL, DA_BASE, READY_LINE, the per-framework demo folders
# and the fault and repair-order IDs). Keyed by framework, not by language.
Variables         ../../../tools/track-tester/variables/durable_agents.py
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${ALIAS}            damagecontrol
# `exec` makes the shell Robot starts become `diagrid dev run` itself, so the SIGINT from
# Stop Process With SIGINT reaches the CLI as the page's Ctrl+C would. Without it, dash forks the
# command on Linux CI and the signal never arrives. The page's command is still a substring of
# this one, so the doc-sync check holds.
# The run file is spelled out rather than taken from ${RUN_FILE_DEMO1}, because the doc-sync check
# looks for the page's command as a literal substring of this file. Start The App asserts that the
# two still agree.
${DEV_RUN}          exec diagrid dev run -f dev-damage-control.yaml --approve
# The page's two curl commands, character for character (the doc-sync check reads them from here).
# `tee` is the page's: it keeps the answer so the status command can read the instance ID out of
# it instead of starting a second run.
${RUN_RESPONSE}     /tmp/deck7-run.json
${POST_RUN}         curl -s -X POST localhost:5601/agent/run -H "Content-Type: application/json" -d '{"task": "Hull plating alarm on deck 7"}' | tee /tmp/deck7-run.json | jq
${GET_RUN}          curl -s localhost:5601/agent/run/$(jq -r '.instance_id' /tmp/deck7-run.json) | jq
# A cold start installs the app's dependencies (`uv sync` of an agent framework) before the app
# runs at all, which is the slow part; the readiness probe itself adds 2 to 6 seconds.
${START_TIMEOUT}    600s
# A clean run is 15 to 20 seconds, most of it the ten-second routing check.
${RUN_TIMEOUT}      180s

*** Test Cases ***
CrewAI Runs The Fault Report End To End
    [Tags]    crewai
    [Setup]    Wait Until The App Port Is Free
    [Teardown]    Stop The App
    The Page Flow Completes One Run    crewai

LangGraph Runs The Fault Report End To End
    [Tags]    langgraph
    [Setup]    Wait Until The App Port Is Free
    [Teardown]    Stop The App
    The Page Flow Completes One Run    langgraph

Strands Runs The Fault Report End To End
    [Tags]    strands
    [Setup]    Wait Until The App Port Is Free
    [Teardown]    Stop The App
    The Page Flow Completes One Run    strands

*** Keywords ***
The Page Flow Completes One Run
    [Documentation]    Section 3 (start the app), section 4 (report the fault and read the status)
    ...    of the page, for one framework.
    [Arguments]    ${framework}
    ${log}=    Set Variable    ${TEMPDIR}/durable-agents-ch2-${framework}.log
    # A stale answer from an earlier framework would make the status command below read a run that
    # is not this one's.
    Remove File    ${RUN_RESPONSE}
    Start The App    ${framework}    ${log}
    The Answer Carries An Instance ID
    The Three Tools Ran Once Each In Order    ${log}
    The Run Reports Completed

Start The App
    [Documentation]    The page's `cd <framework>/demo1-damage-control` (as cwd) and
    ...    `diagrid dev run -f dev-damage-control.yaml --approve`, then the wait for the readiness
    ...    line the page tells the learner to wait for.
    [Arguments]    ${framework}    ${log}
    ${cwd}=    Set Variable    ${DA_BASE}/${DEMO1}[${framework}]
    Directory Should Exist    ${cwd}
    # The page names the run file; ${DEV_RUN} spells it out for doc-sync. If the shared variables
    # file ever says another name, the page is wrong and this is where it shows.
    Should Be Equal    ${RUN_FILE_DEMO1}    dev-damage-control.yaml
    File Should Exist    ${cwd}/${RUN_FILE_DEMO1}
    Start Background Process    ${DEV_RUN}    ${log}    ${ALIAS}    cwd=${cwd}
    Wait Until Log Contains    ${log}    ${READY_LINE}    ${START_TIMEOUT}

The Answer Carries An Instance ID
    [Documentation]    The page's POST. The HTTP status is deliberately not asserted: this endpoint
    ...    answers 200 for a failed run too. What is checked is that an answer came back with an
    ...    instance ID in it, which is what the status command needs.
    ${answer}=    Run And Expect RC Zero    ${POST_RUN}
    Should Contain    ${answer.stdout}    instance_id
    ${id}=    Capture Command Output    jq -r '.instance_id' ${RUN_RESPONSE}
    Should Not Be Empty    ${id}
    Should Not Be Equal    ${id}    null    msg=POST /agent/run returned no instance_id

The Three Tools Ran Once Each In Order
    [Documentation]    The three `TOOL` lines the page prints, in the page's order. The lines are
    ...    waited for first (the run takes 15 to 20 seconds) and only then located, so the index
    ...    lookups below cannot raise on a line that simply had not been logged yet.
    ...
    ...    TOOL 3 is asserted with its fault and repair-order IDs: `RO-6812` is derived from
    ...    `deck7-plating` rather than generated, which is what makes a replayed `order_repair`
    ...    harmless and is the fact page 3's lesson rests on.
    ...
    ...    TOOL 2 is asserted with its `(10s)` as well, because the ten seconds are not decoration
    ...    either: the page states them twice, and page 3 kills the app four seconds into that
    ...    tool. If `SLOW_TOOL_SECONDS` in the demo's tools.py ever dropped below that, two pages
    ...    would be wrong and nothing else here would notice.
    [Arguments]    ${log}
    Wait Until Log Contains    ${log}    TOOL 1 read_sensor_log fault_id=${FAULT_ID}    ${RUN_TIMEOUT}
    Wait Until Log Contains    ${log}    TOOL 2 check_power_routing fault_id=${FAULT_ID} (10s)    ${RUN_TIMEOUT}
    Wait Until Log Contains    ${log}    TOOL 3 order_repair fault_id=${FAULT_ID} order_id=${ORDER_ID}    ${RUN_TIMEOUT}
    ${content}=    Get File    ${log}
    ${first}=    Evaluate    $content.index("TOOL 1 read_sensor_log")
    ${second}=    Evaluate    $content.index("TOOL 2 check_power_routing")
    ${third}=    Evaluate    $content.index("TOOL 3 order_repair")
    Should Be True    ${first} < ${second} < ${third}
    ...    msg=The TOOL lines are not in the page's order in ${log}
    # Once each. A second TOOL 1 would mean the model called a tool twice, which the page says it
    # does not -- and would make page 3's crash arithmetic read false.
    ${count}=    Evaluate    $content.count("TOOL 1 read_sensor_log")
    Should Be Equal As Integers    ${count}    1
    ...    msg=read_sensor_log ran ${count} times in one run; the page says once

The Run Reports Completed
    [Documentation]    The page's status command, and the enum it quotes. `WorkflowStatus.COMPLETED`
    ...    is asserted in full: the endpoint returns the stringified Dapr enum, and a bare
    ...    `COMPLETED` would also match a page that printed the wrong thing.
    ${status}=    Run And Expect RC Zero    ${GET_RUN}
    Should Contain    ${status.stdout}    WorkflowStatus.COMPLETED

Stop The App
    [Documentation]    Section 6 of the page: Ctrl+C in the Diagrid CLI window, then wait for the
    ...    port, because the next framework's test starts another app on 5601 under the same
    ...    app ID.
    Stop Process With SIGINT If Running    ${ALIAS}    30s
    Wait Until The App Port Is Free
    Remove File    ${RUN_RESPONSE}

Wait Until The App Port Is Free
    [Documentation]    curl exits 7 (connection refused) only when nothing listens on 5601. A leaked
    ...    app from an earlier test squats the port and makes the next `diagrid dev run` fail with a
    ...    bind error that looks nothing like its cause.
    Wait Until Keyword Succeeds    60s    2s    The App Port Should Be Free

The App Port Should Be Free
    ${result}=    Run Process    curl -s -o /dev/null --max-time 2 ${APP_URL}/    shell=True
    Should Be Equal As Integers    ${result.rc}    7
    ...    msg=Something is still listening on ${APP_URL}. Stop the leaked app before running this suite.

# doc-sync coverage. The commands below are the page's; each is either performed by a keyword above
# in a way that does not spell it out, or deliberately not run at all.
#
# Performed with cwd= rather than as a literal `cd` (Start Background Process takes the folder):
#   cd /root/university-labs/durable-agents
#   cd crewai/demo1-damage-control
#   cd langgraph/demo1-damage-control
#   cd strands/demo1-damage-control
#
# NOT run by this suite, and nothing here pretends otherwise. These two are the page's
# framework-switch block in section 6, for a learner who wants to run the lab again with another
# framework. Running them in CI would delete the agent that the page 3 and 4 suites connect as --
# and, with it, the workflow runs of the leg that just passed. The page 1 suite is where
# `diagrid agent create damage-control --wait` is exercised for real.
#   diagrid agent delete damage-control --wait --yes
#   diagrid agent create damage-control --wait
