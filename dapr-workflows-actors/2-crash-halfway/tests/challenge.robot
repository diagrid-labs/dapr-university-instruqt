*** Settings ***
Name              Ch2 Crash Halfway
Documentation     Drift test for dapr-workflows-actors page 2: demo 2 rolls firmware 2.4 out to the hull
...               sensors `node-a1`, `node-a2` and `node-a3` two ways and crashes the apps halfway through
...               each. The suite seeds stray firmware state, runs the page's clean start, starts both apps
...               and follows the page: all three nodes on 2.3; the `SensorHub` actor rollout stopped with
...               the learner's Ctrl+C (SIGINT to the `dapr run` tree) right after
...               `node-a1 firmware 2.4 installed`; a restart WITHOUT the clean start, after which nothing
...               installs for 15 s and `GET /hubs/hub-a` answers 2.4, 2.3, 2.3; then the
...               `FirmwareRolloutWorkflow` rollout `rollout-001` stopped at the same line, which after a
...               second restart and no new request completes, with all three nodes on 2.4. Then the
...               page's purge.
...
...               On the Dapr Dev Dashboard it checks what the page tells the learner to look at (spec section
...               B2, row 2, with the fallback of the workflows-actors notes): the mixed fleet comes from
...               the app (the actor pages can't show the default 2.3, which is never saved); after the
...               workflow rollout the `HullSensor` type page lists the three nodes and each actor page
...               shows `firmware` "2.4"; `rollout-001` is Completed, and its Event history goes on after
...               the restart with `InstallFirmwareActivity` for `node-a2` (the interrupted step, run
...               again) and `node-a3`, and ends with `ExecutionCompleted`. It never relies on the
...               history's `TaskFailed` or the retry timer, which depend on timing.
...
...               Log lines are read from the `dapr run` output, which adds `== APP - <app> ==` and, in
...               .NET, Python and Java, a logger prefix, so only the message is matched. Each run of the
...               demo gets its own log file, so a count in one file is a count for that run.
Resource          ../../../tools/track-tester/resources/workflows_actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}              ${TEMPDIR}/dapr-workflows-actors-ch2.log
${RESTART_LOG}      ${TEMPDIR}/dapr-workflows-actors-ch2-restart.log
${RESUME_LOG}       ${TEMPDIR}/dapr-workflows-actors-ch2-resume.log
${CURL_OUT}         ${TEMPDIR}/dapr-workflows-actors-ch2-rollout-curl.out
# The page's commands that the suite runs in the background or more than once.
${HUB_GET}          curl -s http://localhost:5601/hubs/hub-a | jq
${HUB_ROLLOUT}      curl -s -X POST http://localhost:5601/hubs/hub-a/rollout -H 'Content-Type: application/json' -d '{"version": "2.4"}' | jq
# The page's expected outputs, as compact JSON; jq prints them formatted (README, Demo 2).
${ALL_23}           {"hubId":"hub-a","sensors":[{"sensorId":"node-a1","firmware":"2.3"},{"sensorId":"node-a2","firmware":"2.3"},{"sensorId":"node-a3","firmware":"2.3"}]}
${MIXED}            {"hubId":"hub-a","sensors":[{"sensorId":"node-a1","firmware":"2.4"},{"sensorId":"node-a2","firmware":"2.3"},{"sensorId":"node-a3","firmware":"2.3"}]}
${ALL_24}           {"hubId":"hub-a","sensors":[{"sensorId":"node-a1","firmware":"2.4"},{"sensorId":"node-a2","firmware":"2.4"},{"sensorId":"node-a3","firmware":"2.4"}]}
${ACTOR_CALL_FAILED}    {"error":"ACTOR_CALL_FAILED"}
${ROLLOUT_STARTED}  {"rolloutId":"rollout-001"}
${ROLLOUT_DONE}     {"rolloutId":"rollout-001","status":"COMPLETED","output":{"version":"2.4","sensors":["node-a1","node-a2","node-a3"]}}
# The actor's log line per node (README, Demo 2), and what the dapr CLI prints on the SIGINT,
# i.e. the learner's Ctrl+C path.
${INSTALLED}        firmware 2.4 installed
${INSTALLED_A1}     sensor-grid HullSensor node-a1 firmware 2.4 installed
${INSTALLED_A2}     sensor-grid HullSensor node-a2 firmware 2.4 installed
${INSTALLED_A3}     sensor-grid HullSensor node-a3 firmware 2.4 installed
${STOPPING}         Received signal to stop Dapr and app processes
# Stray firmware of an earlier run, in the language's own key format (classic, or .NET's
# Actors.Next). Without the clean start node-a2 would read 2.4 and the first check fails.
&{STRAY_FIRMWARE}   dotnet=sensor-grid||actors-next:HullSensor:node-a2:firmware
...                 python=sensor-grid||HullSensor||node-a2||firmware
...                 java=sensor-grid||HullSensor||node-a2||firmware
...                 typescript=sensor-grid||HullSensor||node-a2||firmware

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Crash Halfway
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Crash Halfway    dotnet

Python Crash Halfway
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Crash Halfway    python

Java Crash Halfway
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Crash Halfway    java    timeout=300s

TypeScript Crash Halfway
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Clean Up And Stop
    Walk Through Crash Halfway    typescript

*** Keywords ***
Clean Up And Stop
    # The page's purge, run while the apps still run. The test body already ran it and checked it;
    # this repeat only matters when the test failed before that point, so its result is ignored. A
    # test that failed between a crash and a restart has no app to talk to: then the next test's
    # leftover purge (after its start) removes rollout-001.
    Purge Track Workflows    rollout-001
    Run Keyword And Ignore Error    Terminate Process    rollout-curl    kill=True
    Stop The Demo

Crash On The Install Line
    # The page's crash: the learner presses Ctrl+C in the Dapr CLI window when
    # `node-a1 firmware 2.4 installed` appears. The log is polled quickly; the 1 s pause stands for
    # the learner's reaction time and still lands inside node-a2's 3 s install. Then the dapr CLI
    # must have stopped the apps itself, as on a Ctrl+C (not the keyword's tree-kill fallback).
    [Arguments]    ${log}
    Wait Until Keyword Succeeds    60s    0.2s    File Should Contain    ${log}    ${INSTALLED_A1}
    Sleep    1s
    Stop Process With SIGINT    app
    File Should Contain    ${log}    ${STOPPING}
    # The crash landed while node-a2 was installing: neither node-a2 nor node-a3 was saved.
    Count In File Should Be    ${log}    ${INSTALLED_A2}    0
    Count In File Should Be    ${log}    ${INSTALLED_A3}    0
    Wait For The Ports To Be Free

Dashboard History
    # The Event history of a workflow page (`GET /api/workflows/engineering/<id>`), as a list of
    # events in stored order (oldest first). The Dashboard reads it from the state store, so it
    # also answers while the apps are stopped.
    [Arguments]    ${instance_id}
    ${raw}=    Capture Command Output    curl -s ${DEV_DASHBOARD_URL}/api/workflows/${ENG_APP}/${instance_id}
    ${history}=    Evaluate    json.loads($raw).get('history') or []    modules=json
    RETURN    ${history}

Completed Installs
    # The sensor IDs of the completed InstallFirmwareActivity calls among ${events}: each
    # TaskCompleted points with its scheduledId at the TaskScheduled whose input names the sensor.
    [Arguments]    ${history}    ${events}
    ${scheduled}=    Evaluate
    ...    {e['sequenceId']: e for e in $history if e['type'] == 'TaskScheduled' and e.get('name') == 'InstallFirmwareActivity'}
    ${sensors}=    Evaluate
    ...    [json.loads($scheduled[e['scheduledId']]['input'])['sensorId'] for e in $events if e['type'] == 'TaskCompleted' and e.get('scheduledId') in $scheduled]
    ...    modules=json
    RETURN    ${sensors}

Walk Through Crash Halfway
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${WA_BASE}/${DEMO2}[${lang}]
    Build Step For    ${lang}    ${demo_dir}

    # Before you start: stray firmware of another page or language, which the clean start removes
    # (Run The Clean Start fails while any sensor-grid key is left).
    Seed A Stray Key    ${STRAY_FIRMWARE}[${lang}]    "2.4"
    Run The Clean Start

    # 2. Run the demo, and wait until both apps are Healthy on the Applications page.
    Start The Demo    ${demo_dir}    ${LOG}    ${timeout}
    Wait Until Keyword Succeeds    30s    1s    Both Apps Should Be Healthy On The Dashboard
    # Not a page step: a rollout-001 that an earlier, failed run left in the store would make the
    # start below fail. A clean store has none, and then the purge fails quietly.
    Purge Track Workflows    rollout-001

    # 3. The fleet before the rollout: every node runs 2.3.
    Assert Pretty JSON Output    ${HUB_GET}    ${ALL_23}

    # 4. The old rollout tool: the SensorHub rollout, crashed halfway. Its curl answers only after
    # all three installs (about 9 s), so it runs in the background, as in the learner's curl window.
    Start Process    ${HUB_ROLLOUT}    shell=True    alias=rollout-curl    stdout=${CURL_OUT}    stderr=STDOUT
    Crash On The Install Line    ${LOG}
    # The curl fails: the app's error body, or an empty reply that gives jq no input (README).
    ${curl}=    Wait For Process    rollout-curl    timeout=30s    on_timeout=kill
    ${answer}=    Strip String    ${curl.stdout}
    IF    $answer
        Output Should Be Pretty JSON    ${answer}    ${ACTOR_CALL_FAILED}
    END
    Log    ${lang} rollout curl after the crash: '${answer}'

    # 4. Start again WITHOUT the clean start (the page says so), and wait: nothing resumes the
    # rollout. 15 s after both apps are up there is still no install line, and the fleet is mixed.
    Start The Demo    ${demo_dir}    ${RESTART_LOG}    ${timeout}
    Sleep    15s
    Count In File Should Be    ${RESTART_LOG}    ${INSTALLED}    0
    Assert Pretty JSON Output    ${HUB_GET}    ${MIXED}

    # 5. Engineering's workflow: the same rollout, crashed at the same line.
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5301/rollouts -H 'Content-Type: application/json' -d '{"rolloutId": "rollout-001", "version": "2.4"}' | jq
    ...    ${ROLLOUT_STARTED}
    Crash On The Install Line    ${RESTART_LOG}
    # The history so far, read from the store with the apps stopped: the rollout had not ended.
    ${before}=    Dashboard History    rollout-001
    ${types_before}=    Evaluate    [e['type'] for e in $before]
    List Should Not Contain Value    ${types_before}    ExecutionCompleted
    Log    ${lang} history before the restart: ${types_before}

    # 5. Start again, again without the clean start, and send no request: the workflow carries on
    # by itself, installs node-a2 (the interrupted step, run again) and node-a3, and completes.
    Start The Demo    ${demo_dir}    ${RESUME_LOG}    ${timeout}
    Wait Until Workflow Status    ${ENG_APP}    rollout-001    COMPLETED    timeout=90s
    Wait Until Log Contains    ${RESUME_LOG}    ${INSTALLED_A2}    10s
    Wait Until Log Contains    ${RESUME_LOG}    ${INSTALLED_A3}    10s
    # Not a page step since the page reads the rollout on the Workflows page: the app's own answer
    # is checked here too, so drift in the endpoint still shows up.
    Assert Pretty JSON Output    curl -s http://localhost:5301/rollouts/rollout-001 | jq    ${ROLLOUT_DONE}
    Assert Pretty JSON Output    ${HUB_GET}    ${ALL_24}

    # 5. On the Workflows page: rollout-001 Completed. Its Event history goes on after the restart
    # (the events the store didn't have before it) with the installs of node-a2 and node-a3, and
    # ends with ExecutionCompleted.
    ${instances}=    Workflow Instances    ${ENG_APP}
    ${rollout}=    Evaluate    [i for i in $instances if i['instanceId'] == 'rollout-001']
    Should Be Equal    ${rollout}    ${{ [{'instanceId': 'rollout-001', 'name': 'FirmwareRolloutWorkflow', 'status': 'Completed'}] }}
    # The Output panel, which the page now reads instead of the app's endpoint: the version and
    # the three sensors, whatever the language's JSON shape around them.
    ${output}=    Dashboard Workflow Field    rollout-001    .output
    Should Contain    ${output}    2.4
    Should Contain    ${output}    node-a1
    Should Contain    ${output}    node-a2
    Should Contain    ${output}    node-a3
    ${history}=    Dashboard History    rollout-001
    ${types_after}=    Evaluate    [e['type'] for e in $history]
    Log    ${lang} history after the restart: ${types_after}
    ${count_before}=    Get Length    ${before}
    ${after}=    Evaluate    $history[${count_before}:]
    ${resumed}=    Completed Installs    ${history}    ${after}
    List Should Contain Value    ${resumed}    node-a2
    List Should Contain Value    ${resumed}    node-a3
    ${last}=    Evaluate    $history[-1]['type']
    Should Be Equal    ${last}    ExecutionCompleted
    # 5. On the Actors page: the HullSensor type page lists the three nodes, and each actor page
    # shows firmware "2.4" (the preview is a JSON string in every language).
    ${ids}=    Actor Ids    HullSensor    app_id=${SENSOR_APP}
    ${ids}=    Evaluate    sorted($ids)
    Should Be Equal    ${ids}    ${{ ['node-a1', 'node-a2', 'node-a3'] }}
    FOR    ${node}    IN    node-a1    node-a2    node-a3
        ${firmware}=    Actor State Value    HullSensor    ${node}    firmware    app_id=${SENSOR_APP}
        Should Be Equal    ${firmware}    2.4
    END

    # 6. Clean up, while the apps still run: the Workflows page's Purge via Dapr API, after which
    # the app answers 404.
    Purge Workflow Via Dashboard    ${ENG_APP}    rollout-001
    ${gone}=    Capture Command Output    curl -s -o /dev/null -w '\%{http_code}' http://localhost:5301/rollouts/rollout-001
    Should Be Equal    ${gone}    404

# doc-sync coverage (the commands are run above through keywords that build them from the
# language and the folder, or from dapr_workflows_actors.py and the variables above):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/HullRepair   (both lines are ONE Run block: Run The Clean Start)
#   curl -s http://localhost:5601/hubs/hub-a | jq
#   curl -s -X POST http://localhost:5601/hubs/hub-a/rollout -H 'Content-Type: application/json' -d '{"version": "2.4"}' | jq
#   cd /root/university-labs/workflows-actors
#   cd dotnet/Demo2-CrashHalfway
#   cd python/demo2-crash-halfway
#   cd java/demo2-crash-halfway
#   cd typescript/demo2-crash-halfway
#   dapr run -f .   (Start The Demo, three times: the clean run and the two restarts)
