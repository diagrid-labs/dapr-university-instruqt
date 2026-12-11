*** Settings ***
Name              Ch1 Thing And Process
Documentation     Drift test for dapr-workflows-actors page 1: demo 1 runs `sensor-grid`, whose `HullSensor`
...               actor keeps the last reading and a count per sensor, and `engineering`, whose
...               `DiagnoseSensorWorkflow` runs three checks and ends. The page has no clean start, because
...               nothing has run before it; the suite runs one anyway, since CI plays the pages one after
...               another in the same sandbox. It then starts both apps and follows the page: three readings on
...               `node-a1`, the self-test `diag-001` from RUNNING to COMPLETED with its output, the sensor
...               answering with its state after Dapr deactivated it, the engineering sidecar's internal
...               actor types and the Redis key counts of both apps, then the purge from the workflow
...               page, after which the app answers 404 and only the sensor's keys are left.
...
...               On the Dapr Dev Dashboard it checks what the page tells the learner to look at (spec section
...               B2, row 1): both apps Healthy on Applications; `HullSensor` on Actors with `node-a1`
...               active, then 0 after the idle timeout, then 1 again; `lastReading` 42 and `readings` 3 on
...               the actor page; `diag-001` Completed on Workflows with 12 history events, the three
...               activities in order and 3 replays; and engineering's three internal actor types, which
...               the Actors page hides unless Show internal is ticked.
...
...               Log lines are read from the `dapr run` output, which adds `== APP - <app> ==` and, in
...               .NET, Python and Java, a logger prefix, so only the message is matched.
Resource          ../../../tools/track-tester/resources/workflows_actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}              ${TEMPDIR}/dapr-workflows-actors-ch1.log
# The page's expected outputs, as compact JSON; jq prints them formatted. The README's Demo 1
# output: .NET and TypeScript write 41 and 42, Python and Java 41.0 and 42.0 (JSON numbers per
# language, see the README's "Errors and logs").
${READING_1}        {"sensorId":"node-a1","lastReading":41.5,"readings":1}
&{READING_2}        dotnet={"sensorId":"node-a1","lastReading":41,"readings":2}
...                 python={"sensorId":"node-a1","lastReading":41.0,"readings":2}
...                 java={"sensorId":"node-a1","lastReading":41.0,"readings":2}
...                 typescript={"sensorId":"node-a1","lastReading":41,"readings":2}
&{READING_3}        dotnet={"sensorId":"node-a1","lastReading":42,"readings":3}
...                 python={"sensorId":"node-a1","lastReading":42.0,"readings":3}
...                 java={"sensorId":"node-a1","lastReading":42.0,"readings":3}
...                 typescript={"sensorId":"node-a1","lastReading":42,"readings":3}
${DIAG_STARTED}     {"runId":"diag-001"}
${DIAG_DONE}        {"runId":"diag-001","status":"COMPLETED","output":{"sensorId":"node-a1","power":"OK","signalDb":-42,"calibrationDrift":0.4,"verdict":"PASS"}}
# The apps' log lines (README, Demo 1).
${ACTIVATED}        sensor-grid HullSensor node-a1 activated
${DEACTIVATED}      sensor-grid HullSensor node-a1 deactivated
@{SENSOR_LINES}     sensor-grid HullSensor node-a1 reading 41.5, readings 1
...                 sensor-grid HullSensor node-a1 reading 41.0, readings 2
...                 sensor-grid HullSensor node-a1 reading 42.0, readings 3
@{DIAG_LINES}       engineering diag-001 power OK
...                 engineering diag-001 signal -42 dB
...                 engineering diag-001 calibration drift 0.4
...                 engineering diag-001 verdict PASS
# Stray state of an earlier run, in the language's own key format (classic, or .NET's Actors.Next).
&{STRAY_READINGS}   dotnet=sensor-grid||actors-next:HullSensor:node-a1:readings
...                 python=sensor-grid||HullSensor||node-a1||readings
...                 java=sensor-grid||HullSensor||node-a1||readings
...                 typescript=sensor-grid||HullSensor||node-a1||readings
${WF_TYPE}          dapr.internal.default.engineering.workflow
${ACTIVITY_TYPE}    dapr.internal.default.engineering.activity
${RETENTIONER_TYPE}    dapr.internal.default.engineering.retentioner

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Thing And Process
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Thing And Process    dotnet

Python Thing And Process
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Thing And Process    python

Java Thing And Process
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Thing And Process    java    timeout=300s

TypeScript Thing And Process
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Thing And Process    typescript

*** Keywords ***
Clean Up And Stop
    # The page's purge, run while the apps still run. The test body already ran it and checked it;
    # this repeat only matters when the test failed before that point, so its result is ignored.
    Purge Track Workflows    diag-001
    Stop The Demo

Walk Through Thing And Process
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${WA_BASE}/${DEMO1}[${lang}]
    Build Step For    ${lang}    ${demo_dir}

    # Not a page step: page 1 has no clean start, but in CI another page or language runs before it
    # in the same sandbox, and the assertions below need an empty store (Run The Clean Start itself
    # fails while any sensor-grid key is left).
    Seed A Stray Key    sensor-grid||HullSensor||node-a1||lastReading    99
    Seed A Stray Key    ${STRAY_READINGS}[${lang}]    5
    Seed A Stray Reminder
    Scheduler Should Have A HullRepair Reminder
    Run The Clean Start
    Scheduler Should Have No HullRepair Reminders

    # 2. Run the demo, and wait until both apps are Healthy on the Applications page.
    Start The Demo    ${demo_dir}    ${LOG}    ${timeout}
    Wait Until Keyword Succeeds    30s    1s    Both Apps Should Be Healthy On The Dashboard
    # Not a page step: a diag-001 that an earlier, failed run left in the store would make the
    # start below fail. A clean store has none, and then the purge fails quietly.
    Purge Track Workflows    diag-001

    # 3. The thing: three readings on node-a1, 0 active HullSensor actors before the first call.
    Wait Until Actor Type Count    HullSensor    0    timeout=15s    app_id=${SENSOR_APP}
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5601/sensors/node-a1/readings -H 'Content-Type: application/json' -d '{"hullTempC": 41.5}' | jq
    ...    ${READING_1}
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5601/sensors/node-a1/readings -H 'Content-Type: application/json' -d '{"hullTempC": 41.0}' | jq
    ...    ${READING_2}[${lang}]
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5601/sensors/node-a1/readings -H 'Content-Type: application/json' -d '{"hullTempC": 42.0}' | jq
    ...    ${READING_3}[${lang}]
    # Right after the third call, before the 15 s idle timeout can pass on a slow runner.
    Wait Until Actor Type Count    HullSensor    1    timeout=15s    app_id=${SENSOR_APP}
    Wait Until Log Contains    ${LOG}    ${ACTIVATED}    10s
    FOR    ${line}    IN    @{SENSOR_LINES}
        Wait Until Log Contains    ${LOG}    ${line}    10s
    END
    # 3. On the Actors page: node-a1 on the type page, its state on the actor page (Java shows
    # 42.0, the others 42: equal as numbers).
    ${ids}=    Actor Ids    HullSensor    app_id=${SENSOR_APP}
    Should Be Equal    ${ids}    ${{ ['node-a1'] }}
    ${last}=    Actor State Value    HullSensor    node-a1    lastReading    app_id=${SENSOR_APP}
    Should Be Equal As Numbers    ${last}    42
    ${count}=    Actor State Value    HullSensor    node-a1    readings    app_id=${SENSOR_APP}
    Should Be Equal As Integers    ${count}    3

    # 4. The process: start diag-001 and read it right away (RUNNING, or already COMPLETED on a
    # fast run: the page says so), then wait until it is COMPLETED and read it again.
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5301/diagnostics -H 'Content-Type: application/json' -d '{"runId": "diag-001", "sensorId": "node-a1"}' | jq
    ...    ${DIAG_STARTED}
    ${first}=    Run And Expect RC Zero    curl -s http://localhost:5301/diagnostics/diag-001 | jq
    ${first_status}=    Evaluate    json.loads($first.stdout)['status']    modules=json
    Should Be True    $first_status in ('RUNNING', 'COMPLETED')
    Wait Until Workflow Status    ${ENG_APP}    diag-001    COMPLETED    timeout=30s
    Assert Pretty JSON Output    curl -s http://localhost:5301/diagnostics/diag-001 | jq    ${DIAG_DONE}
    FOR    ${line}    IN    @{DIAG_LINES}
        Wait Until Log Contains    ${LOG}    ${line}    10s
    END
    # The verdict line is replay-safe: once, although Dapr replayed the workflow after each check.
    Count In File Should Be    ${LOG}    engineering diag-001 verdict PASS    1
    # 4. On the Workflows page: diag-001 Completed; its page has 12 events in Event history, the
    # three activities in order, and Replays 3.
    ${instances}=    Workflow Instances    ${ENG_APP}
    ${diag}=    Evaluate    [i for i in $instances if i['instanceId'] == 'diag-001']
    Should Be Equal    ${diag}    ${{ [{'instanceId': 'diag-001', 'name': 'DiagnoseSensorWorkflow', 'status': 'Completed'}] }}
    ${types}=    Workflow History Event Types    ${ENG_APP}    diag-001
    Length Should Be    ${types}    12
    ${counts}=    Evaluate    dict(collections.Counter($types))    modules=collections
    Should Be Equal    ${counts}
    ...    ${{ {'OrchestratorStarted': 4, 'ExecutionStarted': 1, 'TaskScheduled': 3, 'TaskCompleted': 3, 'ExecutionCompleted': 1} }}
    ${activities}=    Dashboard Workflow Field    diag-001    [.history[] | select(.type == "TaskScheduled") | .name]
    Should Be Equal    ${activities}    ["CheckPowerActivity","CheckSignalActivity","CheckCalibrationActivity"]
    ${replays}=    Dashboard Workflow Field    diag-001    .replayCount
    Should Be Equal    ${replays}    3

    # 5. The sensor comes back, the workflow stays finished: about 15 s after its last call
    # Dapr deactivates node-a1 (Active goes to 0, the log says so). Nothing calls node-a1
    # until then.
    Wait Until Actor Type Count    HullSensor    0    timeout=45s    app_id=${SENSOR_APP}
    Wait Until Log Contains    ${LOG}    ${DEACTIVATED}    15s
    # The type page still lists node-a1, with its state.
    ${ids}=    Actor Ids    HullSensor    app_id=${SENSOR_APP}
    Should Be Equal    ${ids}    ${{ ['node-a1'] }}
    ${last}=    Actor State Value    HullSensor    node-a1    lastReading    app_id=${SENSOR_APP}
    Should Be Equal As Numbers    ${last}    42
    # The read activates node-a1 again with its state, and the run still answers COMPLETED.
    Assert Pretty JSON Output    curl -s http://localhost:5601/sensors/node-a1 | jq    ${READING_3}[${lang}]
    Wait Until Actor Type Count    HullSensor    1    timeout=15s    app_id=${SENSOR_APP}
    Wait Until Keyword Succeeds    10s    1s    Count In File Should Be    ${LOG}    ${ACTIVATED}    2
    Assert Pretty JSON Output    curl -s http://localhost:5301/diagnostics/diag-001 | jq    ${DIAG_DONE}

    # 6. Workflows run on actors. Not a page step, which reads the three internal types off the
    # Actors page: the sidecar's own list is checked here too, so drift shows up even if the
    # Dashboard changes. The list includes the workflow and activity types, in any order.
    ${meta}=    Run And Expect RC Zero    curl -s http://localhost:3530/v1.0/metadata | jq .actorRuntime
    ${runtime}=    Evaluate    json.loads($meta.stdout)    modules=json
    Should Be Equal    ${runtime}[runtimeStatus]    RUNNING
    Should Be Equal    ${runtime}[placement]    placement: connected
    Should Be True    ${runtime}[hostReady]
    ${listed}=    Evaluate    [a['type'] for a in $runtime['activeActors']]
    List Should Contain Value    ${listed}    ${WF_TYPE}
    List Should Contain Value    ${listed}    ${ACTIVITY_TYPE}
    List Should Not Contain Value    ${listed}    HullSensor
    # 6. On the Actors page with Show internal: engineering's three rows, each tagged internal
    # (the page hides them without the checkbox); HullSensor is not internal.
    ${eng_rows}=    Dashboard Actor Rows    ${ENG_APP}
    Should Be Equal    ${eng_rows}[${WF_TYPE}]    ${True}
    Should Be Equal    ${eng_rows}[${ACTIVITY_TYPE}]    ${True}
    Should Be Equal    ${eng_rows}[${RETENTIONER_TYPE}]    ${True}
    ${sensor_rows}=    Dashboard Actor Rows    ${SENSOR_APP}
    Should Be Equal    ${sensor_rows}    ${{ {'HullSensor': False} }}
    # 6. The key counts: the sensor's two values, one key per value, against the workflow's one key
    # per history event (12) plus metadata and customStatus. The same in every language.
    ${sensor_keys}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
    Should Be Equal    ${sensor_keys}    2
    ${wf_keys}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||diag-001||*' | wc -l
    Should Be Equal    ${wf_keys}    14

    # 7. Remove the history with the workflow page's Purge via Dapr API button, which goes through
    # the sidecar and so needs the apps up. The app then answers 404 and the 14 keys are gone.
    Purge Workflow Via Dashboard    ${ENG_APP}    diag-001
    ${gone}=    Capture Command Output    curl -s -o /dev/null -w '\%{http_code}\\n' http://localhost:5301/diagnostics/diag-001
    Should Be Equal    ${gone}    404
    ${left}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||diag-001||*' | wc -l
    Should Be Equal    ${left}    0
    ${sensor_left}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
    Should Be Equal    ${sensor_left}    2

# doc-sync coverage (the commands are run above through keywords that build them from the
# language and the folder, or from dapr_workflows_actors.py):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/HullRepair   (both lines are ONE Run block: Run The Clean Start)
#   docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
#   docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||diag-001||*' | wc -l
#   curl -s -o /dev/null -w '%{http_code}\n' http://localhost:5301/diagnostics/diag-001
#   cd /root/university-labs/workflows-actors
#   cd dotnet/Demo1-ThingAndProcess
#   cd python/demo1-thing-and-process
#   cd java/demo1-thing-and-process
#   cd typescript/demo1-thing-and-process
#   dapr run -f .
