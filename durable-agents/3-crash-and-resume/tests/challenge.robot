*** Settings ***
Name              Ch3 Crash It And Watch It Resume
Documentation     Drift test for durable-agents page 3, the crash-and-resume page -- the one the
...               whole track exists for. The suite does what the page does, per framework: start
...               demo 2 with `diagrid dev run -f dev-crash-recovery.yaml --approve`, wait for the
...               readiness line, post the page's `/crash/run` with `kill_after_seconds` armed, let
...               the app kill itself four seconds into the ten-second tool, look the unfinished
...               run up from the CLI while nothing is running, start the app again, post nothing,
...               and collect the answer with the page's second `curl`.
...
...               **The assertions are the track's central claim, and they are arithmetic over two
...               logs:** the first process writes one log and dies, the second writes the other.
...
...               | TOOL 1 read_sensor_log | 1 in total | finished before the crash, replayed from history |
...               | TOOL 2 check_power_routing | 2 in total | in flight when the process died, so it ran again |
...               | TOOL 3 order_repair | 1 in total | had not started; ran for the first time after the restart |
...
...               Plus: the execution is findable as `fault-4471` while the app is down (the ID the
...               learner chose, not a generated one), the attach call reports
...               `WorkflowStatus.COMPLETED`, and the answer that survived the crash carries
...               `RO-6812` -- derived from the fault ID rather than generated, which is what makes
...               a replayed `order_repair` harmless and is what section 8 of the page teaches.
...
...               **`TOOL 1` == 1 must never be relaxed as flakiness.** The model is free to ask for
...               two tools in one turn; LangGraph then runs both inside one `tools` node, which is
...               one workflow activity, and a crash inside the second takes the first down with it
...               -- so `TOOL 1` would read twice here. If this fails, that is almost certainly why
...               (the page's section 6 has a LangGraph block saying so), and the fix is the system
...               prompt in the demo's app.py, never the number. CrewAI and Strands are
...               structurally immune: their runners issue one activity per tool call.
...
...               **Nothing here asserts an HTTP status code of the first POST.** An armed run kills
...               the process before it can answer, so the client sees a reset connection and a
...               non-zero exit -- and a connection that was never open looks the same, which is
...               why the closed port is checked separately as the "it really crashed" evidence.
...
...               One test per framework, tagged with that framework alone, so CI's `--include
...               <leg>` selection runs the leg's own test. Each test starts and stops its own app:
...               all three frameworks share the app ID `damage-control` and port 5601, so they
...               cannot overlap. Run the page 1 suite first -- it is what registers the agent
...               these apps connect as.
...
...               **This suite stops the app in its teardown, where the page's section 10 tells the
...               learner to leave it running.** The page is right: page 4 reuses the same app and a
...               restart costs the learner a minute. A suite cannot, because the next framework's
...               test starts another app on the same port under the same app ID. The page 4 suite
...               starts its own app for the same reason.
# The track's shared keywords (Start The Agent App, Stop The Agent App, the port checks) and,
# through it, dapr.resource's generic process and command keywords. ${ALIAS} and ${START_TIMEOUT}
# live there too.
Resource          ../../../tools/track-tester/resources/durable_agents.resource
# The track-wide literals (APP_URL, DA_BASE, READY_LINE, INSTANCE_ID, FAULT_ID, ORDER_ID, the
# per-framework demo folders). Keyed by framework, not by language.
Variables         ../../../tools/track-tester/variables/durable_agents.py
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
# `exec` makes the shell Robot starts become `diagrid dev run` itself, so the SIGINT from
# Stop The Agent App reaches the CLI as the page's Ctrl+C would. Without it, dash forks the
# command on Linux CI and the signal never arrives. The page's command is still a substring of
# this one, so the doc-sync check holds.
# The run file is spelled out rather than taken from ${RUN_FILE_DEMO2}, because the doc-sync check
# looks for the page's command as a literal substring of this file. The Run File Is The Page's
# asserts that the two still agree.
${DEV_RUN}          exec diagrid dev run -f dev-crash-recovery.yaml --approve
# The page's three commands, character for character (the doc-sync check reads them from here).
# The first one arms the crash: `kill_after_seconds` is counted from the moment
# check_power_routing starts, and that tool runs for ten seconds, so 4 lands inside it. Values of
# 10 or more are clamped to 9 by the demo, which is why the page gives the range as 1 to 9.
${POST_ARMED_RUN}    curl -s -X POST localhost:5601/crash/run -H "Content-Type: application/json" -d '{"id": "fault-4471", "prompt": "Hull plating alarm on deck 7", "kill_after_seconds": 4}'
# Run while the app is down: the workflow is in the project, not in the app.
${LIST_RUNS}        diagrid workflow list --id damage-control -o json | jq -rRs 'fromjson? // [] | .[] | .workflowId + "  " + .status + "  " + .startAt[11:19]'
# The second POST: same ID, nothing armed. It must attach to the finished run rather than start a
# second one, and hand back the answer that run recorded.
# Piped through jq, as the page prints it: `result` is a large nested object in every framework,
# and this is the command the learner reads ${ORDER_ID} out of.
${POST_ATTACH_RUN}    curl -s -X POST localhost:5601/crash/run -H "Content-Type: application/json" -d '{"id": "fault-4471", "prompt": "Hull plating alarm on deck 7"}' | jq
# The first call blocks through two model turns, the first tool and four seconds of the second
# before the connection dies with the process.
${CRASH_TIMEOUT}    180s
# The resumed run has to be noticed by the scheduler and then sleep the interrupted tool's full
# ten seconds again before it reaches TOOL 3.
${RESUME_TIMEOUT}    240s

*** Test Cases ***
CrewAI Resumes The Crashed Run
    [Tags]    crewai
    [Setup]    Wait Until The App Port Is Free
    [Teardown]    Stop The Agent App
    The Page Flow Survives A Crash    crewai

LangGraph Resumes The Crashed Run
    [Tags]    langgraph
    [Setup]    Wait Until The App Port Is Free
    [Teardown]    Stop The Agent App
    The Page Flow Survives A Crash    langgraph

Strands Resumes The Crashed Run
    [Tags]    strands
    [Setup]    Wait Until The App Port Is Free
    [Teardown]    Stop The Agent App
    The Page Flow Survives A Crash    strands

*** Keywords ***
The Page Flow Survives A Crash
    [Documentation]    Sections 3 to 9 of the page, for one framework: start, crash, look the
    ...    unfinished run up, restart, count, collect the answer.
    [Arguments]    ${framework}
    # Two logs, because the lesson is a crash. The first process writes one and dies; the second
    # writes the other. Every count below is a sum over both.
    ${before}=    Set Variable    ${TEMPDIR}/durable-agents-ch3-${framework}-before.log
    ${after}=    Set Variable    ${TEMPDIR}/durable-agents-ch3-${framework}-after.log
    ${cwd}=    The Demo Folder For    ${framework}
    Start The Agent App    ${cwd}    ${DEV_RUN}    ${before}
    The Armed Run Dies Mid Flight
    The First Log Stops At The Slow Tool    ${before}
    The Unfinished Run Is In The Project
    # The dev session ends with the app it was running, so the CLI has usually exited on its own
    # by now. Stop it if it has not, so the restart below starts from the same state the page's
    # learner is in: a prompt, and nothing on 5601.
    Stop The Agent App
    Start The Agent App    ${cwd}    ${DEV_RUN}    ${after}
    The Run Resumes And Reaches The Last Tool    ${after}
    The Arithmetic Holds Across Both Logs    ${before}    ${after}
    The Answer That Survived The Crash Is Served    ${framework}

The Demo Folder For
    [Documentation]    The page's `cd <framework>/demo2-crash-recovery`, as a folder rather than a
    ...    literal `cd` (Start The Agent App takes a cwd). The page names the run file; ${DEV_RUN}
    ...    spells it out for doc-sync, so the two are checked against each other here: if the
    ...    shared variables file ever says another name, the page is wrong and this is where it
    ...    shows.
    [Arguments]    ${framework}
    ${cwd}=    Set Variable    ${DA_BASE}/${DEMO2}[${framework}]
    Directory Should Exist    ${cwd}
    Should Be Equal    ${RUN_FILE_DEMO2}    dev-crash-recovery.yaml
    File Should Exist    ${cwd}/${RUN_FILE_DEMO2}
    RETURN    ${cwd}

The Armed Run Dies Mid Flight
    [Documentation]    The page's first POST, with the crash armed four seconds into the slow
    ...    tool. The page says the command prints nothing and exits non-zero (56, connection
    ...    reset), because the connection died with the process it was talking to.
    ...
    ...    The exit code is not asserted as 56 exactly: it is the client's word for "the other end
    ...    went away", and a client that reported a different flavour of the same thing would be a
    ...    page wording issue, not a broken lesson. What must hold is that the call did NOT
    ...    succeed -- an armed run that answers 200 did not crash -- and that nothing is listening
    ...    afterwards, which is the real evidence and is checked next. Both are needed: a dead
    ...    connection and a connection that was never open look identical from the client.
    ${result}=    Run Process    ${POST_ARMED_RUN}    shell=True    stderr=STDOUT
    ...    timeout=${CRASH_TIMEOUT}
    Should Not Be Equal As Integers    ${result.rc}    0
    ...    msg=POST /crash/run answered (rc=${result.rc}); an armed run must die before it can answer:\n${result.stdout}
    Wait Until The App Port Is Free

The First Log Stops At The Slow Tool
    [Documentation]    What the page's section 4 shows in the Diagrid CLI window: TOOL 1 finished,
    ...    TOOL 2 announced itself and never returned, TOOL 3 never ran. Asserted before the
    ...    restart, so a run that got further (or not as far) is caught here rather than muddling
    ...    the sums afterwards.
    [Arguments]    ${log}
    Count In Log Should Be    ${log}    TOOL 1 read_sensor_log    1
    Count In Log Should Be    ${log}    TOOL 2 check_power_routing    1
    Count In Log Should Be    ${log}    TOOL 3 order_repair    0
    # The page quotes this line, and it is the one that says the crash was the armed one rather
    # than the app falling over for some other reason.
    Assert Log Contains    ${log}    CRASH killing this process 4s into check_power_routing

The Unfinished Run Is In The Project
    [Documentation]    The page's section 5, and the claim it rests on: the run was never in the
    ...    app, so it is still there with the app dead and nothing listening. Also the "the
    ...    learner's chosen ID is the instance ID" assertion -- the execution is findable as
    ...    `fault-4471` because that is the name the POST asked for.
    ...
    ...    The status column is not asserted. The page quotes `running` for a run whose worker has
    ...    died, which is correct and is the interesting part, but it is a transient value: by the
    ...    time a slow CI runner gets here another worker could in principle have taken it. The ID
    ...    being listed at all, with no app up, is the durable fact.
    ${runs}=    Assert Command Output Contains    ${LIST_RUNS}    ${INSTANCE_ID}
    # The page's listing is `-o json` through jq, because the CLI's table is three times the width
    # of the lab's terminal. `APP ID` is the table's first column heading, so finding it here would
    # mean the pipeline fell back to the table and the page is quoting output nobody gets.
    Should Not Contain    ${runs.stdout}    APP ID

The Run Resumes And Reaches The Last Tool
    [Documentation]    The page's section 6: post nothing, and the scheduler hands the unfinished
    ...    run to the new worker. TOOL 3 is the proof -- it had not started before the crash, so
    ...    its line in the second log cannot be a leftover.
    ...
    ...    TOOL 3 is matched with its fault and repair-order IDs: `RO-6812` is derived from
    ...    `deck7-plating` rather than generated, which is the whole of the page's section 8.
    [Arguments]    ${log}
    Wait Until Log Contains    ${log}    TOOL 3 order_repair fault_id=${FAULT_ID} order_id=${ORDER_ID}
    ...    ${RESUME_TIMEOUT}

The Arithmetic Holds Across Both Logs
    [Documentation]    The page's table in section 6, as sums over the two logs. This is the
    ...    track's central claim and the only test in this repo that makes it.
    ...
    ...    TOOL 1 == 1 is the line to read the suite documentation about before touching: a
    ...    failure here is a batched model turn on LangGraph, not flakiness, and the fix is never
    ...    the number.
    [Arguments]    ${before}    ${after}
    Total In Logs Should Be    TOOL 1 read_sensor_log    1    ${before}    ${after}
    ...    TOOL 1 must run once in total: it finished before the crash and is replayed from history, not re-run. A 2 here is almost certainly a model turn that asked for two tools at once on LangGraph -- see this suite's documentation. Do not relax this assertion.
    Total In Logs Should Be    TOOL 2 check_power_routing    2    ${before}    ${after}
    ...    TOOL 2 must run twice in total: it was in flight when the process died, so the activity ran again. An activity runs at least once.
    Total In Logs Should Be    TOOL 3 order_repair    1    ${before}    ${after}
    ...    TOOL 3 must run once in total: it had not started before the crash and ran for the first time after the restart.

The Answer That Survived The Crash Is Served
    [Documentation]    The page's section 9. The second POST must attach to the finished run
    ...    rather than start a second one, say so, and hand back that run's recorded answer.
    ...
    ...    Three things are asserted, and the page prints all three: the message says the run
    ...    already exists (so a recorded answer can never be read as a fresh one), it carries
    ...    `WorkflowStatus.COMPLETED` -- the stringified Dapr enum, not a bare `COMPLETED` -- and
    ...    the answer names ${ORDER_ID}. The last one is the at-least-once lesson in a value: the
    ...    repair order is the same one an uncrashed run would have filed.
    ...
    ...    The agent's prose is never asserted on. It changes from run to run; the order ID does
    ...    not, because `order_id_for` derives it from the fault ID with a SHA-256 digest.
    ...
    ...    The rc proves very little on its own: `curl -s` exits 0 for a 500 as readily as for a
    ...    200, and the jq at the end of the pipe exits 0 for any valid JSON body, which this
    ...    endpoint returns for an error too. The three assertions below are what tell a recorded
    ...    answer from one, which is the same reason the page reads `message` rather than a status
    ...    code.
    [Arguments]    ${framework}
    ${answer}=    Run And Expect RC Zero    ${POST_ATTACH_RUN}
    Should Contain    ${answer.stdout}    already exists
    ...    msg=Re-posting /crash/run with an existing id did not say the run already exists; it may have started a second run:\n${answer.stdout}
    Should Contain    ${answer.stdout}    WorkflowStatus.COMPLETED
    ...    msg=Run ${INSTANCE_ID} does not report COMPLETED after the restart:\n${answer.stdout}
    Should Contain    ${answer.stdout}    ${ORDER_ID}
    ...    msg=The answer that survived the crash does not carry repair order ${ORDER_ID} (${framework}):\n${answer.stdout}

Count In Log Should Be
    [Arguments]    ${log}    ${text}    ${expected}    ${msg}=${EMPTY}
    ${count}=    Count In Log    ${log}    ${text}
    Should Be Equal As Integers    ${count}    ${expected}
    ...    msg=Expected "${text}" ${expected} time(s) in ${log}, found ${count}. ${msg}

Total In Logs Should Be
    [Arguments]    ${text}    ${expected}    ${before}    ${after}    ${msg}=${EMPTY}
    ${first}=    Count In Log    ${before}    ${text}
    ${second}=    Count In Log    ${after}    ${text}
    ${total}=    Evaluate    ${first} + ${second}
    Should Be Equal As Integers    ${total}    ${expected}
    ...    msg="${text}" ran ${first} time(s) before the crash and ${second} after, ${total} in total; the page says ${expected}. ${msg}

Count In Log
    [Arguments]    ${log}    ${text}
    ${content}=    Get File    ${log}    encoding_errors=replace
    ${count}=    Evaluate    $content.count($text)
    RETURN    ${count}

Assert Log Contains
    [Arguments]    ${log}    ${text}
    ${content}=    Get File    ${log}    encoding_errors=replace
    Should Contain    ${content}    ${text}

# doc-sync coverage. The commands below are the page's; each is performed by a keyword above in a
# way that does not spell it out.
#
# Performed with cwd= rather than as a literal `cd` (Start The Agent App takes the folder):
#   cd /root/university-labs/durable-agents
#   cd crewai/demo2-crash-recovery
#   cd langgraph/demo2-crash-recovery
#   cd strands/demo2-crash-recovery
