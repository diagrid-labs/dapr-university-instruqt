*** Settings ***
Name              Ch3 Telemetry Firehose
Documentation     Drift test for dapr-workflows-actors page 3: demo 3 sends the hull sensor `node-a1` 100
...               readings, one after the other, two ways: as `HullSensor` actor calls and as one
...               `RecordReadingWorkflow` per reading. The page is about storage, not speed. The suite
...               seeds stray sensor state, runs the page's clean start, starts both apps and follows the
...               page: the actor burst answers 100 readings, `node-a1` holds 100 readings with 40 as the
...               last, and `sensor-grid` keeps 2 keys; the workflow burst answers 100 readings and leaves
...               800 keys under `engineering||*||reading-*` (8 per workflow: metadata, customStatus and
...               history-000000 to history-000005); after the purge there are 0, and the State API key
...               `engineering||last-reading-node-a1` is still there. `durationMs` is only checked to be
...               a whole number: the page makes no speed claim, so the suite makes no timing assertion.
...
...               The page's learner purge is `dapr workflow purge --all -a engineering` (one track per
...               sandbox). The suite never runs it: on a shared machine `--all` would remove other
...               terminals' and tracks' finished `engineering` workflows. It purges only the
...               `reading-` instance IDs it finds in the store, then runs the page's count.
...
...               On the Dapr Dev Dashboard (spec section B2, row 3, optional claim, see the workflows-actors
...               notes) it checks the Workflows page's count: with the search `reading-` the
...               Completed tab counts 100. The list itself pages (99 rows plus Next with the search), so
...               the page and the suite use the count, not the rows.
...
...               Log lines are read from the `dapr run` output, which adds `== APP - <app> ==` and, in
...               .NET, Python and Java, a logger prefix, so only the message is matched.
Resource          ../../../tools/track-tester/resources/workflows_actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}              ${TEMPDIR}/dapr-workflows-actors-ch3.log
# The page's commands, run as written.
${ACTOR_BURST}      curl -s -X POST 'http://localhost:5301/sensors/node-a1/burst?mode=actor' | jq
${WORKFLOW_BURST}    curl -s -X POST 'http://localhost:5301/sensors/node-a1/burst?mode=workflow' | jq
${SENSOR_GET}       curl -s http://localhost:5601/sensors/node-a1 | jq
${SENSOR_KEYS}      docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
${READING_KEYS}     docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*' | wc -l
${ONE_READING}      docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*-100||*' | sort
# The numbers the page states before the learner runs anything (README, Demo 3).
${READINGS}         100
${ACTOR_KEYS}       2
${WORKFLOW_KEYS}    800
# The sensor after the burst: reading i is 40 + (i % 5) * 0.5, so the 100th is 40. .NET and
# TypeScript write 40, Python and Java 40.0 (JSON numbers per language, as on page 1).
&{SENSOR_AFTER}     dotnet={"sensorId":"node-a1","lastReading":40,"readings":100}
...                 python={"sensorId":"node-a1","lastReading":40.0,"readings":100}
...                 java={"sensorId":"node-a1","lastReading":40.0,"readings":100}
...                 typescript={"sensorId":"node-a1","lastReading":40,"readings":100}
# The keys of one workflow, after the instance ID (the page's sorted listing of reading 100).
@{ONE_WORKFLOW_KEYS}    customStatus    history-000000    history-000001    history-000002
...                 history-000003    history-000004    history-000005    metadata
${WF_ACTOR_PREFIX}    engineering||dapr.internal.default.engineering.workflow||
${LAST_READING_KEY}    engineering||last-reading-node-a1
# The Workflows page's count with the search `reading-` (`GET /api/workflows/stats`).
${STATS_100}        {"counts":{"Completed":100},"total":100}
# Stray state of an earlier run, in the language's own key format (classic, or .NET's
# Actors.Next). Without the clean start the sensor would answer 105 readings.
&{STRAY_READINGS}   dotnet=sensor-grid||actors-next:HullSensor:node-a1:readings
...                 python=sensor-grid||HullSensor||node-a1||readings
...                 java=sensor-grid||HullSensor||node-a1||readings
...                 typescript=sensor-grid||HullSensor||node-a1||readings

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Telemetry Firehose
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Telemetry Firehose    dotnet

Python Telemetry Firehose
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Telemetry Firehose    python

Java Telemetry Firehose
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Telemetry Firehose    java    timeout=300s

TypeScript Telemetry Firehose
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Telemetry Firehose    typescript

*** Keywords ***
Clean Up And Stop
    # The test body already purged the reading- workflows and checked it; this repeat only matters
    # when the test failed before that point, so its result is ignored. Only this track's
    # workflows are touched, never `purge --all`.
    Terminate Running Track Workflows
    Run Keyword And Ignore Error    Purge The Reading Workflows
    Stop The Demo

Purge The Reading Workflows
    # The suite's stand-in for the page's `dapr workflow purge --all -a engineering`: purge only the
    # workflows whose instance ID starts with `reading-`, found by their metadata key, through the
    # engineering sidecar's workflow API. Needs the apps running. Returns how many it purged.
    ${raw}=    Capture Command Output
    ...    docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*||metadata'
    ${ids}=    Evaluate    sorted({key.split('||')[2] for key in $raw.split()})
    FOR    ${id}    IN    @{ids}
        Run And Expect RC Zero
        ...    curl -sf -X POST http://localhost:${ENG_DAPR_HTTP_PORT}/v1.0/workflows/dapr/${id}/purge
    END
    ${count}=    Get Length    ${ids}
    RETURN    ${count}

Burst Output Should Be
    # A burst answer through jq: exactly `{"mode": <mode>, "readings": 100, "durationMs": <n>}` in
    # that key order and jq's formatting. durationMs is only checked to be a whole number, never
    # compared: the page makes no speed claim.
    [Arguments]    ${command}    ${mode}
    ${result}=    Run And Expect RC Zero    ${command}
    ${value}=    Evaluate    json.loads($result.stdout)    modules=json
    ${duration}=    Evaluate    $value.get('durationMs')
    Should Be True    isinstance($duration, int) and not isinstance($duration, bool) and $duration >= 0
    ...    msg=durationMs is not a whole number of milliseconds: ${result.stdout}
    Output Should Be Pretty JSON    ${result.stdout}
    ...    {"mode":"${mode}","readings":${READINGS},"durationMs":${duration}}
    Log    ${mode} burst durationMs=${duration} (shown on the page, never compared)
    RETURN    ${duration}

Reading Workflow Stats Should Be
    # The Workflows page's status-tab counts with the search `reading-`, as compact JSON.
    [Arguments]    ${expected}
    ${stats}=    Capture Command Output
    ...    curl -s '${DEV_DASHBOARD_URL}/api/workflows/stats?appId=${ENG_APP}&search=reading-' | jq -c .
    Should Be Equal    ${stats}    ${expected}

Walk Through Telemetry Firehose
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${WA_BASE}/${DEMO3}[${lang}]
    Build Step For    ${lang}    ${demo_dir}

    # Before you start: a stray readings count of another page or language, which the clean start
    # removes (Run The Clean Start fails while any sensor-grid key is left).
    Seed A Stray Key    ${STRAY_READINGS}[${lang}]    5
    Run The Clean Start

    # 2. Run the demo, and wait until both apps are Healthy on the Applications page.
    Start The Demo    ${demo_dir}    ${LOG}    ${timeout}
    Wait Until Keyword Succeeds    30s    1s    Both Apps Should Be Healthy On The Dashboard
    # Not a page step: reading- workflows that an earlier, failed run left in the store would
    # change the count below. A clean store has none.
    Purge The Reading Workflows
    ${before}=    Capture Command Output    ${READING_KEYS}
    Should Be Equal    ${before}    0

    # 3. The actor way: 100 HullSensor calls. The sensor holds 100 readings, the last one 40, in
    # 2 keys: each call overwrote the same two values.
    ${actor_ms}=    Burst Output Should Be    ${ACTOR_BURST}    actor
    Wait Until Log Contains    ${LOG}    engineering burst node-a1 mode=actor readings=${READINGS} durationMs=${actor_ms}    10s
    ${sensor_keys}=    Capture Command Output    ${SENSOR_KEYS}
    Should Be Equal    ${sensor_keys}    ${ACTOR_KEYS}
    Assert Pretty JSON Output    ${SENSOR_GET}    ${SENSOR_AFTER}[${lang}]

    # 4. The workflow way: 100 RecordReadingWorkflows, 800 keys under the reading- instance IDs.
    ${workflow_ms}=    Burst Output Should Be    ${WORKFLOW_BURST}    workflow
    Wait Until Log Contains    ${LOG}    engineering burst node-a1 mode=workflow readings=${READINGS} durationMs=${workflow_ms}    10s
    ${workflow_keys}=    Capture Command Output    ${READING_KEYS}
    Should Be Equal    ${workflow_keys}    ${WORKFLOW_KEYS}
    # 4. The keys of reading 100's workflow: under the internal workflow actor, the instance ID
    # `reading-<burst ID>-100`, then metadata, customStatus and six history events, sorted.
    ${listing}=    Capture Command Output    ${ONE_READING}
    ${lines}=    Split To Lines    ${listing}
    ${instance}=    Evaluate    $lines[0][len($WF_ACTOR_PREFIX):].split('||')[0]
    Should Match Regexp    ${instance}    ^reading-[0-9a-f]{8}-100$
    ${expected}=    Evaluate    [$WF_ACTOR_PREFIX + $instance + '||' + suffix for suffix in $ONE_WORKFLOW_KEYS]
    Should Be Equal    ${lines}    ${expected}
    # 4. On the Workflows page: with the search `reading-`, the Completed tab counts 100. The
    # counts refresh at least every 10 s.
    Wait Until Keyword Succeeds    30s    2s    Reading Workflow Stats Should Be    ${STATS_100}
    Log    ${lang}: actor burst ${actor_ms} ms, workflow burst ${workflow_ms} ms (not compared)

    # 5. Purge the history (the suite's reading- purge in place of the page's `--all`), then the
    # page's count: 0. The activity's State API key is engineering's own and stays.
    ${purged}=    Purge The Reading Workflows
    Should Be Equal As Integers    ${purged}    ${READINGS}
    ${after}=    Capture Command Output    ${READING_KEYS}
    Should Be Equal    ${after}    0
    ${kept}=    Capture Command Output    docker exec dapr_redis redis-cli EXISTS '${LAST_READING_KEY}'
    Should Be Equal    ${kept}    1

# doc-sync coverage (the commands are run above through keywords that build them from the
# language and the folder, or from dapr_workflows_actors.py and the variables above):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/HullRepair   (both lines are ONE Run block: Run The Clean Start)
#   curl -s -X POST 'http://localhost:5301/sensors/node-a1/burst?mode=actor' | jq
#   curl -s -X POST 'http://localhost:5301/sensors/node-a1/burst?mode=workflow' | jq
#   curl -s http://localhost:5601/sensors/node-a1 | jq
#   docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*' | wc -l
#   docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*' | wc -l
#   docker exec dapr_redis redis-cli --scan --pattern 'engineering||*||reading-*-100||*' | sort
#   dapr workflow purge --all -a engineering   (NOT run: Purge The Reading Workflows purges only the
#       reading- IDs, because `--all` would also purge other tracks' and terminals' finished
#       engineering workflows on a shared machine; the sandbox runs one track)
#   cd /root/university-labs/workflows-actors
#   cd dotnet/Demo3-TelemetryFirehose
#   cd python/demo3-telemetry-firehose
#   cd java/demo3-telemetry-firehose
#   cd typescript/demo3-telemetry-firehose
#   dapr run -f .
