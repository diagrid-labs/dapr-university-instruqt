*** Settings ***
Name              Ch5 Better Together
Documentation     Drift test for dapr-workflows-actors page 5: demo 5 puts the two tools in one design. The
...               `HullSensor` actor in `sensor-grid` takes every reading. A reading over 80.0, with the sensor
...               `active`, makes the actor start `HullRepairWorkflow` in `engineering` itself (service
...               invocation, before its own state change) and switch to `maintenance`. A second hot reading
...               is recorded and starts no second repair: the actor's state is the guard. After the
...               inspection, the workflow's `RestoreSensorActivity` calls the actor back, and the sensor is
...               `active` again with `repairs` 1.
...
...               Before the page's opening, the suite leaves what an earlier, unfinished attempt leaves: it
...               runs the demo, sends a hot reading so `node-a2` starts `repair-node-a2-1`, lets the repair
...               reach AWAITING_INSPECTION and stops the apps. That leaves the sensor's `mode`
...               "maintenance" (which the page's clean start removes) and a `repair-node-a2-1` that is still
...               waiting (which survives it, because the clean start doesn't touch workflows). The page's
...               check after Run the demo lists it as RUNNING, and the suite follows the page: it terminates
...               and purges every RUNNING `repair-` workflow the list shows and lists again.
...
...               On the Dapr Dev Dashboard (spec section B2, row 5): `repair-node-a2-1` is on the Workflows page,
...               Running, right after the hot reading, and it is the only repair there after the second hot
...               reading too. `node-a2`'s actor page shows `mode` "maintenance" and `repairs` 1 after the hot
...               reading, then `mode` "active", `repairs` 1 and `lastRepairResult` "RESTORED" after the
...               inspection. Nothing is asserted about a `mode` row before the hot reading: .NET saves
...               "active" on the first reading, the other languages only when it changes.
...
...               Two claims the page describes but doesn't run are checked too. After the page's clean-up,
...               a repair ID that already runs counts as started (409 REPAIR_ALREADY_EXISTS, no second
...               workflow). A separate test per language runs with INSPECTION_TIMEOUT_SECONDS=5: the repair
...               ends ESCALATED and the sensor is still handed back.
...
...               Log lines are read from the `dapr run` output, which adds `== APP - <app> ==` and, in
...               .NET, Python and Java, a logger prefix, so only the message is matched.
Resource          ../../../tools/track-tester/resources/workflows_actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}              ${TEMPDIR}/dapr-workflows-actors-ch5.log
${SEED_LOG}         ${TEMPDIR}/dapr-workflows-actors-ch5-seed.log
${TIMEOUT_LOG}      ${TEMPDIR}/dapr-workflows-actors-ch5-timeout.log
# The page's commands, run as written. `\%` keeps Robot from reading curl's %{http_code} as an
# environment variable, and `\\n` gives curl the two characters \n; the doc-sync coverage block
# at the end has them as the page shows them.
${SENSOR_GET}       curl -s http://localhost:5601/sensors/node-a2 | jq
${READ_41}          curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 41.5}' | jq
${READ_80}          curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 80.0}' | jq
${READ_95}          curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 95.0}' | jq
${READ_96}          curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 96.0}' | jq
${REPAIR_GET}       curl -s http://localhost:5301/repairs/repair-node-a2-1 | jq
${INSPECT}          curl -s -w ' \%{http_code}\\n' -X POST http://localhost:5301/repairs/repair-node-a2-1/inspection | jq
${WF_LIST}          dapr workflow list -a engineering
${REPAIR_ID}        repair-node-a2-1
# The page's expected output of the leftover check when no workflow of app engineering is left,
# compared with `Should Contain` like the dapr-workflow-101 suites do. The CLI prints the line with
# an emoji and two spaces (the page shows it the same way); a Robot variable can't hold the two
# spaces as written, because two or more spaces separate cells.
${WF_LIST_EMPTY}    No workflow found in namespace "default" for app ID "engineering"
# The answers, as compact JSON (jq prints them formatted). .NET and TypeScript write 80, 95 and
# 96, Python and Java 80.0, 95.0 and 96.0 (JSON numbers per language, as on page 1).
${SENSOR_NEW}       {"sensorId":"node-a2","lastReading":null,"readings":0,"mode":"active","repairs":0}
${AFTER_41}         {"sensorId":"node-a2","lastReading":41.5,"readings":1,"mode":"active","repairs":0}
&{AFTER_80}         dotnet={"sensorId":"node-a2","lastReading":80,"readings":2,"mode":"active","repairs":0}
...                 python={"sensorId":"node-a2","lastReading":80.0,"readings":2,"mode":"active","repairs":0}
...                 java={"sensorId":"node-a2","lastReading":80.0,"readings":2,"mode":"active","repairs":0}
...                 typescript={"sensorId":"node-a2","lastReading":80,"readings":2,"mode":"active","repairs":0}
&{AFTER_95}         dotnet={"sensorId":"node-a2","lastReading":95,"readings":3,"mode":"maintenance","repairs":1,"repairId":"repair-node-a2-1"}
...                 python={"sensorId":"node-a2","lastReading":95.0,"readings":3,"mode":"maintenance","repairs":1,"repairId":"repair-node-a2-1"}
...                 java={"sensorId":"node-a2","lastReading":95.0,"readings":3,"mode":"maintenance","repairs":1,"repairId":"repair-node-a2-1"}
...                 typescript={"sensorId":"node-a2","lastReading":95,"readings":3,"mode":"maintenance","repairs":1,"repairId":"repair-node-a2-1"}
&{AFTER_96}         dotnet={"sensorId":"node-a2","lastReading":96,"readings":4,"mode":"maintenance","repairs":1}
...                 python={"sensorId":"node-a2","lastReading":96.0,"readings":4,"mode":"maintenance","repairs":1}
...                 java={"sensorId":"node-a2","lastReading":96.0,"readings":4,"mode":"maintenance","repairs":1}
...                 typescript={"sensorId":"node-a2","lastReading":96,"readings":4,"mode":"maintenance","repairs":1}
&{SENSOR_BACK}      dotnet={"sensorId":"node-a2","lastReading":96,"readings":4,"mode":"active","repairs":1}
...                 python={"sensorId":"node-a2","lastReading":96.0,"readings":4,"mode":"active","repairs":1}
...                 java={"sensorId":"node-a2","lastReading":96.0,"readings":4,"mode":"active","repairs":1}
...                 typescript={"sensorId":"node-a2","lastReading":96,"readings":4,"mode":"active","repairs":1}
${REPAIR_CURING}    {"repairId":"repair-node-a2-1","status":"RUNNING","customStatus":"CURING","output":null}
# The page: "customStatus can still be null in the first moment".
${REPAIR_FIRST}     {"repairId":"repair-node-a2-1","status":"RUNNING","customStatus":null,"output":null}
${REPAIR_AWAITING}    {"repairId":"repair-node-a2-1","status":"RUNNING","customStatus":"AWAITING_INSPECTION","output":null}
${REPAIR_STARTED}    {"repairId":"repair-node-a2-1"}
${REPAIR_DONE}      {"repairId":"repair-node-a2-1","status":"COMPLETED","customStatus":"AWAITING_INSPECTION","output":{"repairId":"repair-node-a2-1","sensorId":"node-a2","result":"RESTORED"}}
${ALREADY_EXISTS}    {"error":"REPAIR_ALREADY_EXISTS"}
# The CUSTOM STATUS column of `dapr workflow list`: .NET, Java and TypeScript store the custom
# status as a JSON string and the CLI prints it with its quotes ("CURING"); Python prints CURING.
&{LIST_QUOTE}       dotnet="    python=${EMPTY}    java="    typescript="
@{REPAIR_STEPS}     drone dispatched to node-a2    patch applied    sealant cured    inspection passed    node-a2 restored

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Better Together
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Better Together    dotnet

DotNet Better Together Timeout
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    dotnet

Python Better Together
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Better Together    python

Python Better Together Timeout
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    python

Java Better Together
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Better Together    java    timeout=300s

Java Better Together Timeout
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    java    timeout=300s

TypeScript Better Together
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Better Together    typescript

TypeScript Better Together Timeout
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Check The Timeout Path    typescript

*** Keywords ***
Clean Up And Stop
    # The page's clean-up, repeated for a test that failed before it: terminate this track's
    # workflows that still run, purge this page's repairs, stop the apps. Results are ignored.
    # Only repair- IDs are touched, never `purge --all`. Then remove the Scheduler jobs of this
    # page's repair IDs, so a test that failed right after a terminate or a purge (the seeded
    # repair of Walk Through Better Together) leaves no timer behind for the next test.
    Purge Track Workflows    repair-node-a2-1    repair-node-a2-2
    Stop The Demo
    Remove The Repair Jobs
    Remove Environment Variable    INSPECTION_TIMEOUT_SECONDS

Remove The Repair Jobs
    # The Scheduler jobs (durable timers) of this page's workflow repairs, with the apps stopped.
    # Only these two instance IDs, never `delete-all workflow`.
    FOR    ${id}    IN    repair-node-a2-1    repair-node-a2-2
        Run And Expect RC Zero    dapr scheduler delete-all workflow/${ENG_APP}/${id}
    END

Pretty Values
    # The values as jq prints them, one after the other: each one formatted, a status line (202)
    # as a JSON value too.
    [Arguments]    @{values}
    ${text}=    Evaluate    "\\n".join(json.dumps(json.loads(v), indent=2) for v in $values)    modules=json
    RETURN    ${text}

Block Output Should Be
    # Runs a page Run block that holds one or more `| jq` commands as one script (so they run as
    # close together as the Run button runs them) and checks the whole output.
    [Arguments]    ${script}    @{values}
    ${result}=    Run And Expect RC Zero    ${script}
    ${expected}=    Pretty Values    @{values}
    Should Be Equal    ${result.stdout.strip()}    ${expected}

Repair Instances Should Be
    # The repair- rows of the Workflows page (`GET /api/workflows?appId=engineering`), as
    # {instanceId: status}. Other workflows of app engineering (another track's) are left out.
    [Arguments]    &{expected}
    ${rows}=    Workflow Instances    ${ENG_APP}
    ${repairs}=    Evaluate    {r['instanceId']: r['status'] for r in $rows if r['instanceId'].startswith('repair-')}
    ${wanted}=    Evaluate    dict($expected)
    Should Be Equal    ${repairs}    ${wanted}

Sensor Actor Page Should Show
    # node-a2's actor page: `mode` and `repairs` in State (and `lastRepairResult`, when given).
    [Arguments]    ${mode}    ${repairs}    ${result}=${EMPTY}
    ${shown}=    Actor State Value    HullSensor    node-a2    mode    app_id=${SENSOR_APP}
    Should Be Equal    ${shown}    ${mode}
    ${shown}=    Actor State Value    HullSensor    node-a2    repairs    app_id=${SENSOR_APP}
    Should Be Equal As Integers    ${shown}    ${repairs}
    IF    $result
        ${shown}=    Actor State Value    HullSensor    node-a2    lastRepairResult    app_id=${SENSOR_APP}
        Should Be Equal    ${shown}    ${result}
    END

App Field Should Be
    # One field of an app's GET answer (not a page command), for polling.
    [Arguments]    ${url}    ${field}    ${expected}
    ${value}=    Capture Command Output    curl -s ${url} | jq -r '.${field}'
    Should Be Equal    ${value}    ${expected}

Hot Reading Block Should Show
    # Section 4's Run block: the hot reading's answer with the repairId, then the repair, RUNNING,
    # with customStatus CURING (or null in the first moment, as the page says).
    [Arguments]    ${lang}
    ${result}=    Run And Expect RC Zero    ${READ_95}\n${REPAIR_GET}
    ${curing}=    Pretty Values    ${AFTER_95}[${lang}]    ${REPAIR_CURING}
    ${first}=    Pretty Values    ${AFTER_95}[${lang}]    ${REPAIR_FIRST}
    ${out}=    Set Variable    ${result.stdout.strip()}
    Should Be True    $out in ($curing, $first)    msg=Unexpected output:\n${out}

Second Hot Reading Block Should Show
    # Section 5's Run block: the reading's answer (no repairId), then the `dapr workflow list`
    # table, whose repair- rows are exactly one: HullRepairWorkflow repair-node-a2-1 RUNNING, with
    # the custom status CURING or AWAITING_INSPECTION (the page: it depends on the time), in quotes
    # except in Python.
    [Arguments]    ${lang}
    ${result}=    Run And Expect RC Zero    ${READ_96}\n${WF_LIST}
    ${out}=    Set Variable    ${result.stdout.strip()}
    Log    ${out}
    ${at}=    Evaluate    $out.find('\\nNAME ')
    Should Be True    ${at} > 0    msg=No workflow list table in:\n${out}
    ${head}=    Evaluate    $out[:${at}]
    ${expected}=    Pretty Values    ${AFTER_96}[${lang}]
    Should Be Equal    ${head}    ${expected}
    ${lines}=    Evaluate    $out[${at} + 1:].splitlines()
    Should Match Regexp    ${lines}[0]    ^NAME +ID +STATUS +CUSTOM STATUS +AGE *$
    ${rows}=    Evaluate    [l.split() for l in $lines[1:] if len(l.split()) > 1 and l.split()[1].startswith('repair-')]
    Length Should Be    ${rows}    1    msg=Expected one repair in the list: ${lines}
    Should Be Equal    ${rows}[0][0]    HullRepairWorkflow
    Should Be Equal    ${rows}[0][1]    ${REPAIR_ID}
    Should Be Equal    ${rows}[0][2]    RUNNING
    ${q}=    Set Variable    ${LIST_QUOTE}[${lang}]
    Should Be True    $rows[0][3] in ($q + 'CURING' + $q, $q + 'AWAITING_INSPECTION' + $q)    msg=Custom status: ${rows}[0]

Repair Rows Of The List
    # The `repair-` rows of a `dapr workflow list` table, as {instanceId: status}. Other rows
    # (another track's workflows on this machine) are left out. A list without a table (the
    # page's "No workflow found" line) has none.
    [Arguments]    ${out}
    ${rows}=    Evaluate    {l.split()[1]: l.split()[2] for l in $out.splitlines() if len(l.split()) > 2 and l.split()[1].startswith('repair-')}
    RETURN    ${rows}

Seed An Unfinished Attempt
    # What an earlier attempt leaves when the learner moved on halfway: the demo ran, the hot
    # reading made node-a2 start repair-node-a2-1, the repair reached AWAITING_INSPECTION, and the
    # apps were stopped. The sensor keeps `mode` "maintenance"; the repair keeps waiting in the store.
    [Arguments]    ${demo_dir}    ${timeout}
    Run The Clean Start
    Start The Demo    ${demo_dir}    ${SEED_LOG}    ${timeout}
    Purge Track Workflows    repair-node-a2-1    repair-node-a2-2
    ${answer}=    Capture Command Output    curl -s -X POST ${SENSOR_URL}/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 95.0}' | jq -c '{mode, repairId}'
    Should Be Equal    ${answer}    {"mode":"maintenance","repairId":"repair-node-a2-1"}
    Wait Until Keyword Succeeds    30s    1s    App Field Should Be    ${ENG_URL}/repairs/${REPAIR_ID}    customStatus    AWAITING_INSPECTION
    Stop The Demo
    ${keys}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
    Should Not Be Equal As Integers    ${keys}    0

Follow The Leftover Repair Check
    # Section 2's check, as the page has it: list the engineering workflows; terminate and purge
    # every `repair-` workflow that is RUNNING (the purge retried: terminate is asynchronous); list
    # again. The seeded repair-node-a2-1 must be in the first list, so the page's steps are what
    # remove it. The second list has no RUNNING repair, and with nothing else of app engineering in
    # the store (CI) it is exactly the page's expected line.
    ${result}=    Run And Expect RC Zero    ${WF_LIST}
    Log    ${result.stdout}
    ${rows}=    Repair Rows Of The List    ${result.stdout}
    Should Be Equal    ${rows}    ${{{'repair-node-a2-1': 'RUNNING'}}}    msg=First list:\n${result.stdout}
    FOR    ${id}    ${status}    IN    &{rows}
        IF    $status == 'RUNNING'
            Run And Expect RC Zero    dapr workflow terminate ${id} -a engineering
            Wait Until Keyword Succeeds    15s    1s    Run And Expect RC Zero    dapr workflow purge ${id} -a engineering
        END
    END
    ${result}=    Run And Expect RC Zero    ${WF_LIST}
    Log    ${result.stdout}
    ${rows}=    Repair Rows Of The List    ${result.stdout}
    Should Be Empty    ${rows}    msg=Second list:\n${result.stdout}
    ${out}=    Set Variable    ${result.stdout.strip()}
    IF    not $out.startswith('NAME')
        Should Contain    ${out}    ${WF_LIST_EMPTY}
    END

Walk Through Better Together
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${WA_BASE}/${DEMO5}[${lang}]
    Build Step For    ${lang}    ${demo_dir}
    Seed An Unfinished Attempt    ${demo_dir}    ${timeout}

    # Before you start: the clean start removes the sensor's state (Run The Clean Start fails while
    # any sensor-grid key is left). The waiting repair-node-a2-1 survives it.
    Run The Clean Start
    Scheduler Should Have No HullRepair Reminders

    # 2. Run the demo, and wait until both apps are Healthy on the Applications page.
    Start The Demo    ${demo_dir}    ${LOG}    ${timeout}
    Wait Until Keyword Succeeds    30s    1s    Both Apps Should Be Healthy On The Dashboard
    # 2. The page's check for a leftover repair: it finds the seeded one and removes it.
    Follow The Leftover Repair Check
    Repair Instances Should Be

    # 3. Normal readings, one Run block: the new sensor, 41.5 and exactly 80.0. Nothing starts.
    Block Output Should Be    ${SENSOR_GET}\n${READ_41}\n${READ_80}
    ...    ${SENSOR_NEW}    ${AFTER_41}    ${AFTER_80}[${lang}]
    Wait Until Log Contains    ${LOG}    sensor-grid HullSensor node-a2 reading 41.5, readings 1    10s
    Wait Until Log Contains    ${LOG}    sensor-grid HullSensor node-a2 reading 80.0, readings 2    10s
    Repair Instances Should Be

    # 4. The hot reading, one Run block: the sensor started repair-node-a2-1 itself and is in
    # maintenance; the repair runs.
    Hot Reading Block Should Show    ${lang}
    Wait Until Log Contains    ${LOG}    sensor-grid HullSensor node-a2 reading 95.0 over limit, repair ${REPAIR_ID} started    10s
    # 4. On the Workflows page right after the hot reading: repair-node-a2-1, Running. On node-a2's
    # actor page: mode "maintenance", repairs 1.
    Wait Until Workflow Status    ${ENG_APP}    ${REPAIR_ID}    Running    timeout=10s
    Repair Instances Should Be    repair-node-a2-1=Running
    Wait Until Keyword Succeeds    10s    0.5s    Sensor Actor Page Should Show    maintenance    1
    # The repair's customStatus is CURING once the workflow's first line has run.
    Wait Until Keyword Succeeds    10s    0.5s    Assert Pretty JSON Output    ${REPAIR_GET}    ${REPAIR_CURING}

    # 5. Another hot reading while the repair runs, one Run block: recorded, no repairId, and the
    # list still has one repair.
    Second Hot Reading Block Should Show    ${lang}
    Wait Until Log Contains    ${LOG}    sensor-grid HullSensor node-a2 reading 96.0 over limit, repair already under way    10s
    Repair Instances Should Be    repair-node-a2-1=Running
    Sensor Actor Page Should Show    maintenance    1

    # 6. About 12 s after the hot reading the repair waits for the inspection. Read it and pass
    # the inspection, one Run block.
    Wait Until Keyword Succeeds    25s    1s    App Field Should Be    ${ENG_URL}/repairs/${REPAIR_ID}    customStatus    AWAITING_INSPECTION
    Block Output Should Be    ${REPAIR_GET}\n${INSPECT}    ${REPAIR_AWAITING}    ${REPAIR_STARTED}    202
    # 6. Read the repair and the sensor, one Run block, again until the status is COMPLETED (the
    # page: run it again if it says RUNNING): COMPLETED, RESTORED, and the sensor active again.
    Wait Until Keyword Succeeds    15s    1s    App Field Should Be    ${ENG_URL}/repairs/${REPAIR_ID}    status    COMPLETED
    Block Output Should Be    ${REPAIR_GET}\n${SENSOR_GET}    ${REPAIR_DONE}    ${SENSOR_BACK}[${lang}]
    # 6. node-a2's actor page: mode "active", repairs 1, lastRepairResult "RESTORED"; the Workflows
    # page: repair-node-a2-1 Completed.
    Wait Until Keyword Succeeds    10s    0.5s    Sensor Actor Page Should Show    active    1    RESTORED
    Wait Until Workflow Status    ${ENG_APP}    ${REPAIR_ID}    Completed    timeout=30s
    Repair Instances Should Be    repair-node-a2-1=Completed
    # The logs: one repair, one drone, and the sensor handed back.
    FOR    ${line}    IN    @{REPAIR_STEPS}
        Wait Until Log Contains    ${LOG}    engineering ${REPAIR_ID} ${line}    10s
    END
    Wait Until Log Contains    ${LOG}    sensor-grid HullSensor node-a2 repair finished with RESTORED, mode active    10s
    Count In File Should Be    ${LOG}    over limit, repair repair-node-a2-    1
    Count In File Should Be    ${LOG}    drone dispatched to node-a2    1

    # 8. Clean up, while the apps still run: the repair has finished, purge it.
    Run And Expect RC Zero    dapr workflow purge repair-node-a2-1 -a engineering
    ${gone}=    Capture Command Output    curl -s -o /dev/null -w '\%{http_code}' ${ENG_URL}/repairs/${REPAIR_ID}
    Should Be Equal    ${gone}    404

    # Not a page step (section 7 describes it): a repair ID that already runs counts as started.
    # The sensor is active with repairs 1, so its next hot reading asks for repair-node-a2-2.
    # Start that one by hand first, as if the actor's turn had failed after engineering started it.
    Run And Expect RC Zero    curl -sf -X POST ${ENG_URL}/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-node-a2-2", "sensorId": "node-a2"}'
    ${again}=    Capture Command Output    curl -s -w ' \%{http_code}' -X POST ${ENG_URL}/repairs -H 'Content-Type: application/json' -d '{"repairId": "repair-node-a2-2", "sensorId": "node-a2"}'
    Should Be Equal    ${again}    ${ALREADY_EXISTS} 409
    ${answer}=    Capture Command Output    curl -s -X POST ${SENSOR_URL}/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 97.0}' | jq -c '{mode, repairs, repairId}'
    Should Be Equal    ${answer}    {"mode":"maintenance","repairs":2,"repairId":"repair-node-a2-2"}
    Wait Until Log Contains    ${LOG}    sensor-grid HullSensor node-a2 reading 97.0 over limit, repair repair-node-a2-2 started    10s
    Repair Instances Should Be    repair-node-a2-2=Running
    Wait Until Log Contains    ${LOG}    engineering repair-node-a2-2 drone dispatched to node-a2    10s
    Count In File Should Be    ${LOG}    engineering repair-node-a2-2 drone dispatched to node-a2    1
    # repair-node-a2-2 still waits for its inspection: the teardown terminates and purges it.

Check The Timeout Path
    # Not a page step (the page describes it): with INSPECTION_TIMEOUT_SECONDS=5 the repair the
    # sensor started ends ESCALATED, and the restore step still hands the sensor back.
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${WA_BASE}/${DEMO5}[${lang}]
    Build Step For    ${lang}    ${demo_dir}
    Run The Clean Start
    # Not a page step: start from the same state whatever the previous test left.
    Remove The Repair Jobs
    # `dapr run -f .` passes its environment on to both apps.
    Set Environment Variable    INSPECTION_TIMEOUT_SECONDS    5
    Start The Demo    ${demo_dir}    ${TIMEOUT_LOG}    ${timeout}
    Remove Environment Variable    INSPECTION_TIMEOUT_SECONDS
    Purge Track Workflows    repair-node-a2-1    repair-node-a2-2
    ${answer}=    Capture Command Output    curl -s -X POST ${SENSOR_URL}/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 95.0}' | jq -c '{mode, repairs, repairId}'
    Should Be Equal    ${answer}    {"mode":"maintenance","repairs":1,"repairId":"repair-node-a2-1"}
    # About 2 s of drone and patch, 10 s of cure and 5 s of timeout.
    Wait Until Keyword Succeeds    40s    1s    App Field Should Be    ${ENG_URL}/repairs/${REPAIR_ID}    status    COMPLETED
    ${output}=    Capture Command Output    curl -s ${ENG_URL}/repairs/${REPAIR_ID} | jq -c .output
    Should Be Equal    ${output}    {"repairId":"repair-node-a2-1","sensorId":"node-a2","result":"ESCALATED"}
    Wait Until Log Contains    ${TIMEOUT_LOG}    sensor-grid HullSensor node-a2 repair finished with ESCALATED, mode active    10s
    Count In File Should Be    ${TIMEOUT_LOG}    engineering repair-node-a2-1 inspection passed    0
    ${sensor}=    Capture Command Output    curl -s ${SENSOR_URL}/sensors/node-a2 | jq -c '{mode, repairs}'
    Should Be Equal    ${sensor}    {"mode":"active","repairs":1}
    Run And Expect RC Zero    dapr workflow purge repair-node-a2-1 -a engineering

# doc-sync coverage (the commands are run above through the variables, Block Output Should Be and
# keywords that build them from the language and the folder, or from dapr_workflows_actors.py):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/HullRepair   (both lines are ONE Run block: Run The Clean Start)
#   curl -s http://localhost:5601/sensors/node-a2 | jq
#   curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 41.5}' | jq
#   curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 80.0}' | jq   (these three are ONE Run block)
#   curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 95.0}' | jq
#   curl -s http://localhost:5301/repairs/repair-node-a2-1 | jq
#   curl -s -X POST http://localhost:5601/sensors/node-a2/readings -H 'Content-Type: application/json' -d '{"hullTempC": 96.0}' | jq
#   dapr workflow list -a engineering
#   curl -s -w ' %{http_code}\n' -X POST http://localhost:5301/repairs/repair-node-a2-1/inspection | jq
#   dapr workflow purge repair-node-a2-1 -a engineering
#   cd /root/university-labs/workflows-actors
#   cd dotnet/Demo5-BetterTogether
#   cd python/demo5-better-together
#   cd java/demo5-better-together
#   cd typescript/demo5-better-together
#   dapr run -f .
