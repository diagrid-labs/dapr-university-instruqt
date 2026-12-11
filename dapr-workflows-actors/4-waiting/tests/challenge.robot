*** Settings ***
Name              Ch4 Waiting
Documentation     Drift test for dapr-workflows-actors page 4: demo 4 runs the same hull repair two ways. The
...               `HullRepair` actor in `sensor-grid` is a state machine written by hand: a `stage` in its
...               state, a `CureComplete` reminder, an `InspectionTimeout` reminder and a cancel. The
...               `HullRepairWorkflow` in `engineering` is straight-line code: two activities, a durable
...               timer of 10 s, a wait for the external event `InspectionPassed` with a timeout, and a
...               restore step. The page's steps never wait for the timeout (300 s by default).
...
...               Before the page's opening, the suite leaves what an earlier, unfinished attempt leaves:
...               it runs the demo, starts actor repair `repair-001` and workflow repair `repair-002`, lets
...               both reach AWAITING_INSPECTION and stops the apps. That leaves the actor's state, its
...               `InspectionTimeout` reminder in the Scheduler, and a `repair-002` that is still waiting.
...               The page's clean start removes the first two. The waiting `repair-002` survives it (the
...               clean start doesn't touch workflows), so the page's first workflow start answers
...               WORKFLOW_ERROR and the suite follows the page's fallback (terminate, purge, start again).
...               After that every value is the README's.
...
...               On the Dapr Dev Dashboard (spec section B2, row 4, with the fallback from the workflows-actors
...               notes that every language uses): the `repair-001` actor page shows `stage` "CURING" with
...               the reminder `CureComplete`, then "AWAITING_INSPECTION" with `InspectionTimeout`, then
...               "COMPLETED" with `result` "RESTORED" and no reminders. The `repair-002` workflow page's
...               Waiting on (derived from the history, as the page does) shows one timer of about 10 s
...               during the cure, then one countdown of about 300 s, the inspection timeout. The event's
...               name is not asserted there: TypeScript records the event wait as a plain timer. After the
...               inspection the Event history has `EventRaised` `InspectionPassed` and Waiting on is empty.
...               For the early inspection (`repair-003`), the `EventRaised` sits before the cure timer's
...               `TimerFired`.
...
...               The timeout path is a separate test per language, with INSPECTION_TIMEOUT_SECONDS=5: both
...               repairs end ESCALATED and the restore step still runs.
...
...               Log lines are read from the `dapr run` output, which adds `== APP - <app> ==` and, in
...               .NET, Python and Java, a logger prefix, so only the message is matched.
Resource          ../../../tools/track-tester/resources/workflows_actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}              ${TEMPDIR}/dapr-workflows-actors-ch4.log
${SEED_LOG}         ${TEMPDIR}/dapr-workflows-actors-ch4-seed.log
${TIMEOUT_LOG}      ${TEMPDIR}/dapr-workflows-actors-ch4-timeout.log
# The page's commands, run as written. `\%` keeps Robot from reading curl's %{http_code} as an
# environment variable, and `\\n` gives curl the two characters \n; the doc-sync coverage block
# at the end has them as the page shows them. jq prints the body, then the status as a second
# JSON value.
${ACTOR_START}      curl -s -w ' \%{http_code}\\n' -X POST http://localhost:5601/actor-repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-001", "sensorId": "node-a2"}' | jq
${ACTOR_GET}        curl -s http://localhost:5601/actor-repairs/repair-001 | jq
${ACTOR_INSPECT}    curl -s -w ' \%{http_code}\\n' -X POST http://localhost:5601/actor-repairs/repair-001/inspection | jq
${WF_START}         curl -s -w ' \%{http_code}\\n' -X POST http://localhost:5301/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-002", "sensorId": "node-a2"}' | jq
${WF_GET}           curl -s http://localhost:5301/repairs/repair-002 | jq
${WF_INSPECT}       curl -s -w ' \%{http_code}\\n' -X POST http://localhost:5301/repairs/repair-002/inspection | jq
${EARLY_START}      curl -s -w ' \%{http_code}\\n' -X POST http://localhost:5301/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-003", "sensorId": "node-a2"}' | jq
${EARLY_INSPECT}    curl -s -w ' \%{http_code}\\n' -X POST http://localhost:5301/repairs/repair-003/inspection | jq
${EARLY_GET}        curl -s http://localhost:5301/repairs/repair-003 | jq
# The README's Demo 4 answers, as compact JSON (jq prints them formatted).
${ACTOR_STARTED}    {"repairId":"repair-001"}
${ACTOR_CURING}     {"repairId":"repair-001","sensorId":"node-a2","stage":"CURING","result":null}
${ACTOR_AWAITING}    {"repairId":"repair-001","sensorId":"node-a2","stage":"AWAITING_INSPECTION","result":null}
${ACTOR_DONE}       {"repairId":"repair-001","sensorId":"node-a2","stage":"COMPLETED","result":"RESTORED"}
${NOT_AWAITING}     {"error":"NOT_AWAITING_INSPECTION"}
${WORKFLOW_ERROR}    {"error":"WORKFLOW_ERROR"}
${WF_STARTED}       {"repairId":"repair-002"}
${WF_CURING}        {"repairId":"repair-002","status":"RUNNING","customStatus":"CURING","output":null}
${WF_AWAITING}      {"repairId":"repair-002","status":"RUNNING","customStatus":"AWAITING_INSPECTION","output":null}
${WF_DONE}          {"repairId":"repair-002","status":"COMPLETED","customStatus":"AWAITING_INSPECTION","output":{"repairId":"repair-002","sensorId":"node-a2","result":"RESTORED"}}
${EARLY_STARTED}    {"repairId":"repair-003"}
${EARLY_DONE}       {"repairId":"repair-003","status":"COMPLETED","customStatus":"AWAITING_INSPECTION","output":{"repairId":"repair-003","sensorId":"node-a2","result":"RESTORED"}}
# The reminder's Period column on the actor page: .NET (Dapr.Actors.Next) registers a long period
# plus a TTL for a one-shot reminder, the other SDKs register no period (README, one-shot reminders).
&{ONE_SHOT_PERIOD}    dotnet=@every 24h0m0s    python=${EMPTY}    java=${EMPTY}    typescript=${EMPTY}
${CURE_DUE}         10s
${TIMEOUT_DUE}      5m
@{REPAIR_STEPS}     drone dispatched to node-a2    patch applied    sealant cured    inspection passed    node-a2 restored

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Waiting
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Waiting    dotnet

DotNet Waiting Timeout
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    dotnet

Python Waiting
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Waiting    python

Python Waiting Timeout
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    python

Java Waiting
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Waiting    java    timeout=300s

Java Waiting Timeout
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    java    timeout=300s

TypeScript Waiting
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Waiting    typescript

TypeScript Waiting Timeout
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    typescript

*** Keywords ***
Clean Up And Stop
    # The page's clean-up, repeated for a test that failed before it: terminate this track's
    # workflows that still run, purge the repairs, stop the apps. Results are ignored. Only
    # repair- IDs are touched, never `purge --all`.
    Purge Track Workflows    repair-002    repair-003    repair-005
    Stop The Demo
    Remove Environment Variable    INSPECTION_TIMEOUT_SECONDS

Block Output Should Be
    # Runs a page Run block that holds one or more `| jq` commands as one script (so they run as
    # close together as the Run button runs them) and checks the whole output: each value in jq's
    # formatting, one after the other. A status line (202, 409) is a JSON value too.
    [Arguments]    ${script}    @{values}
    ${result}=    Run And Expect RC Zero    ${script}
    ${expected}=    Evaluate    "\\n".join(json.dumps(json.loads(v), indent=2) for v in $values)    modules=json
    Should Be Equal    ${result.stdout.strip()}    ${expected}

App Field Should Be
    # One field of an app's GET answer (not a page command): the suite polls it where the page
    # says "about 10 seconds later".
    [Arguments]    ${url}    ${field}    ${expected}
    ${value}=    Capture Command Output    curl -s ${url} | jq -r '.${field}'
    Should Be Equal    ${value}    ${expected}

Repair Actor Page Should Show
    # The repair-001 actor page: `stage` (and `result`, when given) in State, the reminder names
    # in Reminders.
    [Arguments]    ${stage}    ${result}    @{reminders}
    ${shown}=    Actor State Value    HullRepair    repair-001    stage    app_id=${SENSOR_APP}
    Should Be Equal    ${shown}    ${stage}
    IF    $result
        ${shown}=    Actor State Value    HullRepair    repair-001    result    app_id=${SENSOR_APP}
        Should Be Equal    ${shown}    ${result}
    END
    ${names}=    Actor Reminder Names    HullRepair    repair-001    app_id=${SENSOR_APP}
    Should Be Equal    ${names}    ${reminders}

Reminder Period Should Be
    # The Period column of every reminder on the repair-001 actor page.
    [Arguments]    ${expected}
    ${rows}=    Actor Reminders    HullRepair    repair-001    app_id=${SENSOR_APP}
    FOR    ${row}    IN    @{rows}
        Should Be Equal    ${row}[period]    ${expected}
    END

Reminder Due Should Be
    # The Due column of one reminder of the repair-001 actor page: the page says `10s` and `5m`.
    [Arguments]    ${name}    ${expected}
    ${due}=    Actor Reminder Due Times    HullRepair    repair-001    app_id=${SENSOR_APP}
    Should Be Equal    ${due}[${name}]    ${expected}

Custom Status Should Be
    # The Custom status panel of the workflow page, which the page reads during the cure and after
    # it, in place of the app's own endpoint.
    [Arguments]    ${instance}    ${expected}
    ${value}=    Workflow Custom Status    ${ENG_APP}    ${instance}
    Should Be Equal    ${value}    ${expected}

Waiting On Should Be One Timer
    # Waiting on of a workflow page (derived from the history as the page does it): exactly one
    # open timer with a fireAt, whose offset from its own TimerCreated is in range. Python also
    # has its event wait open without a fireAt; it is not counted.
    [Arguments]    ${instance}    ${low}    ${high}
    ${items}=    Workflow Waiting On    ${ENG_APP}    ${instance}
    ${timed}=    Evaluate    [i for i in $items if i['fireAt']]
    Length Should Be    ${timed}    1    msg=Waiting on: ${items}
    ${offset}=    Set Variable    ${timed}[0][offsetSeconds]
    Should Be True    ${low} <= ${offset} <= ${high}    msg=Timer offset ${offset}s not in ${low} to ${high}: ${items}
    RETURN    ${items}

History Should Have Inspection Event
    [Arguments]    ${instance}
    ${raised}=    Dashboard Workflow Field    ${instance}    [.history[] | select(.type == "EventRaised") | .name]
    Should Be Equal    ${raised}    ["InspectionPassed"]

Seed An Unfinished Attempt
    # What an earlier attempt leaves when the learner moved on halfway: the demo ran, both repairs
    # reached AWAITING_INSPECTION, and the apps were stopped. The actor keeps its state and its
    # InspectionTimeout reminder; the workflow repair-002 keeps waiting in the store.
    [Arguments]    ${demo_dir}    ${timeout}
    Run The Clean Start
    Start The Demo    ${demo_dir}    ${SEED_LOG}    ${timeout}    actor_type=HullRepair
    Purge Track Workflows    repair-002    repair-003    repair-005
    Run And Expect RC Zero    curl -sf -X POST ${SENSOR_URL}/actor-repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-001", "sensorId": "node-a2"}'
    Run And Expect RC Zero    curl -sf -X POST ${ENG_URL}/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-002", "sensorId": "node-a2"}'
    Wait Until Keyword Succeeds    30s    1s    App Field Should Be    ${SENSOR_URL}/actor-repairs/repair-001    stage    AWAITING_INSPECTION
    Wait Until Keyword Succeeds    30s    1s    App Field Should Be    ${ENG_URL}/repairs/repair-002    customStatus    AWAITING_INSPECTION
    Stop The Demo
    Scheduler Should Have A HullRepair Reminder
    ${keys}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
    Should Not Be Equal    ${keys}    0

Walk Through Waiting
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${WA_BASE}/${DEMO4}[${lang}]
    Build Step For    ${lang}    ${demo_dir}
    Seed An Unfinished Attempt    ${demo_dir}    ${timeout}

    # Before you start: the clean start removes the actor's state and its reminder (Run The Clean
    # Start fails while any sensor-grid key is left).
    Run The Clean Start
    Scheduler Should Have No HullRepair Reminders

    # 2. Run the demo, and wait until both apps are Healthy on the Applications page.
    Start The Demo    ${demo_dir}    ${LOG}    ${timeout}    actor_type=HullRepair
    Wait Until Keyword Succeeds    30s    1s    Both Apps Should Be Healthy On The Dashboard

    # 3. The actor repair: one Run block with the start (202 after about 2 s), the read (CURING)
    # and the early inspection (409).
    Block Output Should Be    ${ACTOR_START}\n${ACTOR_GET}\n${ACTOR_INSPECT}
    ...    ${ACTOR_STARTED}    202    ${ACTOR_CURING}    ${NOT_AWAITING}    409
    # 3. The actor page during the cure: stage "CURING", reminder CureComplete. Right after the
    # block, well inside the 10 s cure.
    Wait Until Keyword Succeeds    5s    0.5s    Repair Actor Page Should Show    CURING    ${EMPTY}    CureComplete
    Reminder Period Should Be    ${ONE_SHOT_PERIOD}[${lang}]
    Reminder Due Should Be    CureComplete    ${CURE_DUE}
    # 3. About 10 s later CureComplete has fired: the page's read shows AWAITING_INSPECTION, and the
    # actor page the stage and the reminder InspectionTimeout.
    Wait Until Keyword Succeeds    20s    1s    Assert Pretty JSON Output    ${ACTOR_GET}    ${ACTOR_AWAITING}
    Wait Until Keyword Succeeds    5s    0.5s    Repair Actor Page Should Show    AWAITING_INSPECTION    ${EMPTY}    InspectionTimeout
    Reminder Period Should Be    ${ONE_SHOT_PERIOD}[${lang}]
    Reminder Due Should Be    InspectionTimeout    ${TIMEOUT_DUE}
    # 3. Pass the inspection and read it, one Run block: COMPLETED, RESTORED, no reminders left.
    Block Output Should Be    ${ACTOR_INSPECT}\n${ACTOR_GET}    ${ACTOR_STARTED}    202    ${ACTOR_DONE}
    Wait Until Keyword Succeeds    5s    0.5s    Repair Actor Page Should Show    COMPLETED    RESTORED
    FOR    ${line}    IN    @{REPAIR_STEPS}
        Wait Until Log Contains    ${LOG}    sensor-grid repair-001 ${line}    10s
    END

    # 4. The workflow repair. The repair-002 of the earlier attempt still waits, so the page's start
    # answers WORKFLOW_ERROR, and the page's fallback terminates and purges it (the purge is
    # retried: terminate is asynchronous), then starts again.
    Block Output Should Be    ${WF_START}    ${WORKFLOW_ERROR}    500
    Run And Expect RC Zero    dapr workflow terminate repair-002 -a engineering
    Wait Until Keyword Succeeds    15s    1s    Run And Expect RC Zero    dapr workflow purge repair-002 -a engineering
    Block Output Should Be    ${WF_START}    ${WF_STARTED}    202
    # 4. During the cure the workflow page shows Running with Custom status CURING (the page says
    # it can be empty in the first moment). The app's own answer is checked too, though the page no
    # longer reads it, so drift in the endpoint still shows up.
    Wait Until Keyword Succeeds    10s    0.5s    Custom Status Should Be    repair-002    CURING
    Wait Until Keyword Succeeds    10s    0.5s    Assert Pretty JSON Output    ${WF_GET}    ${WF_CURING}
    # 4. Waiting on during the cure: one timer that fires about 10 s after it was created.
    Wait Until Keyword Succeeds    10s    0.5s    Waiting On Should Be One Timer    repair-002    8    12
    # 4. About 10 s later: Custom status AWAITING_INSPECTION, and Waiting on is one countdown of
    # about 5 minutes. Again with the app's answer behind it, which the page doesn't read.
    Wait Until Keyword Succeeds    20s    1s    Custom Status Should Be    repair-002    AWAITING_INSPECTION
    Wait Until Keyword Succeeds    20s    1s    Assert Pretty JSON Output    ${WF_GET}    ${WF_AWAITING}
    ${items}=    Wait Until Keyword Succeeds    10s    0.5s    Waiting On Should Be One Timer    repair-002    290    310
    Log    ${lang} Waiting on while awaiting the inspection: ${items}
    ${custom}=    Workflow Custom Status    ${ENG_APP}    repair-002
    Should Be Equal    ${custom}    AWAITING_INSPECTION
    # 4. Pass the inspection; read it until it is COMPLETED (the page: run it again if RUNNING).
    Block Output Should Be    ${WF_INSPECT}    ${WF_STARTED}    202
    Wait Until Keyword Succeeds    15s    1s    App Field Should Be    ${ENG_URL}/repairs/repair-002    status    COMPLETED
    Assert Pretty JSON Output    ${WF_GET}    ${WF_DONE}
    # 4. On the workflow page: COMPLETED, nothing in Waiting on, EventRaised InspectionPassed in
    # the Event history.
    Wait Until Workflow Status    ${ENG_APP}    repair-002    Completed    timeout=30s
    Wait Until Keyword Succeeds    30s    1s    History Should Have Inspection Event    repair-002
    ${items}=    Workflow Waiting On    ${ENG_APP}    repair-002
    Should Be Empty    ${items}
    FOR    ${line}    IN    @{REPAIR_STEPS}
        Wait Until Log Contains    ${LOG}    engineering repair-002 ${line}    10s
    END

    # 5. An early inspection: ONE Run block with the start and the inspection, so the inspection
    # arrives right after the start, during the cure (no waiting for CURING). Both answer 202.
    Block Output Should Be    ${EARLY_START}\n${EARLY_INSPECT}
    ...    ${EARLY_STARTED}    202    ${EARLY_STARTED}    202
    # 5. About 12 s later the workflow page has it Completed, with RESTORED in Output and the
    # Custom status still AWAITING_INSPECTION. The app's answer says the same, unread by the page.
    Wait Until Workflow Status    ${ENG_APP}    repair-003    Completed    timeout=30s
    Custom Status Should Be    repair-003    AWAITING_INSPECTION
    ${early_output}=    Dashboard Workflow Field    repair-003    .output
    Should Contain    ${early_output}    RESTORED
    Wait Until Keyword Succeeds    25s    1s    App Field Should Be    ${ENG_URL}/repairs/repair-003    status    COMPLETED
    Assert Pretty JSON Output    ${EARLY_GET}    ${EARLY_DONE}
    # 5. In its Event history, EventRaised InspectionPassed comes before the cure timer fired.
    Wait Until Keyword Succeeds    30s    1s    History Should Have Inspection Event    repair-003
    ${before}=    Dashboard Workflow Field    repair-003
    ...    .history | (map(.type == "EventRaised") | index(true)) < (map(.type == "TimerFired") | index(true))
    Should Be Equal    ${before}    true
    Wait Until Log Contains    ${LOG}    engineering repair-003 inspection passed    10s
    ${content}=    Get File    ${LOG}
    ${cured}=    Evaluate    $content.index('engineering repair-003 sealant cured')
    ${passed}=    Evaluate    $content.index('engineering repair-003 inspection passed')
    Should Be True    ${cured} < ${passed}

    # 7. Clean up, while the apps still run: both repairs have finished, so the Workflows page
    # purges them together with Purge via Dapr API.
    Purge Workflow Via Dashboard    ${ENG_APP}    repair-002
    Purge Workflow Via Dashboard    ${ENG_APP}    repair-003
    ${gone}=    Capture Command Output    curl -s -o /dev/null -w '\%{http_code}' ${ENG_URL}/repairs/repair-002
    Should Be Equal    ${gone}    404

Check The Timeout Path
    # Not a page step (the page describes it): with INSPECTION_TIMEOUT_SECONDS=5 both repairs end
    # ESCALATED, the restore step still runs, no inspection is logged, and an inspection after the
    # timeout is refused.
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${WA_BASE}/${DEMO4}[${lang}]
    Build Step For    ${lang}    ${demo_dir}
    Run The Clean Start
    # `dapr run -f .` passes its environment on to both apps.
    Set Environment Variable    INSPECTION_TIMEOUT_SECONDS    5
    Start The Demo    ${demo_dir}    ${TIMEOUT_LOG}    ${timeout}    actor_type=HullRepair
    Remove Environment Variable    INSPECTION_TIMEOUT_SECONDS
    Purge Track Workflows    repair-005
    Run And Expect RC Zero    curl -sf -X POST ${SENSOR_URL}/actor-repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-004", "sensorId": "node-a2"}'
    Run And Expect RC Zero    curl -sf -X POST ${ENG_URL}/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-005", "sensorId": "node-a2"}'
    # About 2 s of drone and patch, 10 s of cure and 5 s of timeout.
    Wait Until Keyword Succeeds    40s    1s    App Field Should Be    ${SENSOR_URL}/actor-repairs/repair-004    stage    COMPLETED
    ${actor}=    Capture Command Output    curl -s ${SENSOR_URL}/actor-repairs/repair-004 | jq -c .
    Should Be Equal    ${actor}    {"repairId":"repair-004","sensorId":"node-a2","stage":"COMPLETED","result":"ESCALATED"}
    Wait Until Keyword Succeeds    40s    1s    App Field Should Be    ${ENG_URL}/repairs/repair-005    status    COMPLETED
    ${output}=    Capture Command Output    curl -s ${ENG_URL}/repairs/repair-005 | jq -c .output
    Should Be Equal    ${output}    {"repairId":"repair-005","sensorId":"node-a2","result":"ESCALATED"}
    Wait Until Log Contains    ${TIMEOUT_LOG}    sensor-grid repair-004 node-a2 restored    10s
    Wait Until Log Contains    ${TIMEOUT_LOG}    engineering repair-005 node-a2 restored    10s
    Count In File Should Be    ${TIMEOUT_LOG}    sensor-grid repair-004 inspection passed    0
    Count In File Should Be    ${TIMEOUT_LOG}    engineering repair-005 inspection passed    0
    ${refused}=    Capture Command Output    curl -s -X POST ${SENSOR_URL}/actor-repairs/repair-004/inspection
    Should Be Equal    ${refused}    ${NOT_AWAITING}
    ${refused}=    Capture Command Output    curl -s -X POST ${ENG_URL}/repairs/repair-005/inspection
    Should Be Equal    ${refused}    ${NOT_AWAITING}
    Run And Expect RC Zero    dapr workflow purge repair-005 -a engineering

# doc-sync coverage (the commands are run above through the variables, Block Output Should Be and
# keywords that build them from the language and the folder, or from dapr_workflows_actors.py):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/HullRepair   (both lines are ONE Run block: Run The Clean Start)
#   curl -s -w ' %{http_code}\n' -X POST http://localhost:5601/actor-repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-001", "sensorId": "node-a2"}' | jq
#   curl -s http://localhost:5601/actor-repairs/repair-001 | jq
#   curl -s -w ' %{http_code}\n' -X POST http://localhost:5601/actor-repairs/repair-001/inspection | jq
#   curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-002", "sensorId": "node-a2"}' | jq
#   curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs/repair-002/inspection | jq
#   curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-003", "sensorId": "node-a2"}' | jq
#   curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs/repair-003/inspection | jq   (these two are ONE Run block)
#   dapr workflow terminate repair-002 -a engineering
#   cd /root/university-labs/workflows-actors
#   cd dotnet/Demo4-Waiting
#   cd python/demo4-waiting
#   cd java/demo4-waiting
#   cd typescript/demo4-waiting
#   dapr run -f .
