*** Settings ***
Name              Ch4 Life Support
Documentation     Drift test for dapr-actors page 4: demo 4 runs a `LifeSupport` actor per deck with an
...               `AirCheck` timer and a `ScrubberCycle` reminder. The suite first leaves a `deck-7`
...               reminder behind (as an earlier attempt would) and checks that the page's clean start
...               removes it. Then it follows the page: start deck 7 (202), both counters rise, the Dev
...               Dashboard and the sidecar list the timer and the reminder, the Scheduler lists the
...               reminder; a restart WITHOUT the clean start leaves only the reminder, which keeps
...               counting while the air checks stop; stop deck 7 (204) and nothing is listed.
Resource          ../../../tools/track-tester/resources/actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}              ${TEMPDIR}/dapr-actors-ch4.log
${RESTART_LOG}      ${TEMPDIR}/dapr-actors-ch4-restart.log
${STRAY_LOG}        ${TEMPDIR}/dapr-actors-ch4-stray.log
${SCHEDULER_JOB}    actor/LifeSupport/deck-7/ScrubberCycle
# The page's sidecar reads, as jq prints them (name and period are the same in every SDK).
${TIMERS_JSON}      [{"name":"AirCheck","period":"@every 5s"}]
${REMINDERS_JSON}   [{"name":"ScrubberCycle","period":"@every 10s"}]

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Life Support
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop And Unregister
    Walk Through Life Support    dotnet

Python Life Support
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop And Unregister
    Walk Through Life Support    python

Java Life Support
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop And Unregister
    Walk Through Life Support    java    timeout=300s

TypeScript Life Support
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop And Unregister
    Walk Through Life Support    typescript

*** Keywords ***
Stop And Unregister
    # A test that failed before the page's stop leaves a reminder that keeps firing in the shared
    # Scheduler; remove it so the next test starts clean. Results are ignored on purpose.
    Stop The Demo
    Run Process    dapr scheduler delete-all actor/LifeSupport    shell=True

Deck Status
    ${out}=    Capture Command Output    curl -s http://localhost:5401/life-support/deck-7 | jq
    ${status}=    Evaluate    json.loads($out)    modules=json
    Should Be Equal    ${status}[deckId]    deck-7
    RETURN    ${status}

Scrubber Cycles Should Pass
    [Arguments]    ${floor}
    ${status}=    Deck Status
    Should Be True    $status['scrubberCycles'] > ${floor}

Dashboard Scrubber Cycles Should Pass
    # Reads the counter from the actor page's State section, which reads the state store and does
    # not call (or activate) the actor.
    [Arguments]    ${floor}
    ${cycles}=    Actor State Value    LifeSupport    deck-7    scrubberCycles
    Should Be True    ${cycles} > ${floor}

Walk Through Life Support
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${ACTORS_BASE}/${DEMO4}[${lang}]
    Build Step For    ${lang}    ${demo_dir}

    # Before you start: an earlier attempt left deck 7 running, with its reminder in the
    # Scheduler. The page's clean start removes the state and the reminder.
    Start The Demo    ${demo_dir}    ${STRAY_LOG}    LifeSupport    ${timeout}
    Run And Expect RC Zero    curl -s -o /dev/null -X POST http://localhost:5401/life-support/deck-7/start
    Stop The Demo
    Assert Command Output Contains    dapr scheduler list    ${SCHEDULER_JOB}
    Run The Clean Start
    ${jobs}=    Run And Expect RC Zero    dapr scheduler list
    Should Not Contain    ${jobs.stdout}    ${SCHEDULER_JOB}

    # 2. Run the demo.
    Start The Demo    ${demo_dir}    ${LOG}    LifeSupport    ${timeout}

    # 3. The Actors page lists LifeSupport with 0 active before the start. Then start deck 7: both
    # counters rise without any further call, and the Active count goes to 1 and stays there,
    # because every air check counts as activity.
    Wait Until Actor Type Count    LifeSupport    0    timeout=15s
    ${code}=    Capture Command Output
    ...    curl -s -o /dev/null -w '\%{http_code}\\n' -X POST http://localhost:5401/life-support/deck-7/start
    Should Be Equal    ${code}    202
    Wait Until Actor Type Count    LifeSupport    1    timeout=15s
    Wait Until Keyword Succeeds    30s    2s    Scrubber Cycles Should Pass    1
    ${before}=    Deck Status
    Should Be True    $before['airChecks'] >= 2
    Wait Until Actor Type Count    LifeSupport    1    timeout=15s

    # 4. The Dapr Dev Dashboard: both counters in State, and the timer and the reminder with their
    # periods. Then the sidecar and the Scheduler list the same.
    ${air}=    Actor State Value    LifeSupport    deck-7    airChecks
    Should Be True    ${air} >= 2
    ${cycles}=    Actor State Value    LifeSupport    deck-7    scrubberCycles
    Should Be True    ${cycles} >= 1
    ${timers}=    Actor Timers    LifeSupport    deck-7
    Should Be Equal    ${timers}    ${{ [{'name': 'AirCheck', 'period': '@every 5s'}] }}
    ${reminders}=    Actor Reminders    LifeSupport    deck-7
    Should Be Equal    ${reminders}    ${{ [{'name': 'ScrubberCycle', 'period': '@every 10s'}] }}
    Assert Pretty JSON Output
    ...    curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/timers | jq '.timers | map({name, period})'
    ...    ${TIMERS_JSON}
    Assert Pretty JSON Output
    ...    curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/reminders | jq '.reminders | map({name, period})'
    ...    ${REMINDERS_JSON}
    Assert Command Output Contains    dapr scheduler list | grep LifeSupport    ${SCHEDULER_JOB}

    # 5. Restart WITHOUT the clean start: only the reminder comes back, and it keeps counting.
    Stop The Demo
    ${stopped}=    Deck Status Is Unreachable
    Start The Demo    ${demo_dir}    ${RESTART_LOG}    LifeSupport    ${timeout}
    # The page: "don't call deck 7 yet". The Dashboard reads the counters from the state store (it
    # can't while the app is down, and it doesn't call the actor), and the reminder alone activates
    # the deck and counts on before the suite sends any request to the deck.
    ${air_stopped}=    Actor State Value    LifeSupport    deck-7    airChecks
    ${cycles_stopped}=    Actor State Value    LifeSupport    deck-7    scrubberCycles
    Wait Until Keyword Succeeds    45s    2s    Dashboard Scrubber Cycles Should Pass    ${cycles_stopped}
    ${after}=    Deck Status
    Should Be Equal As Integers    ${after}[airChecks]    ${air_stopped}
    ...    msg=An air check ran after the restart: the timer should be gone.
    Wait Until Keyword Succeeds    45s    2s    Scrubber Cycles Should Pass    ${after}[scrubberCycles]
    ${air}=    Actor State Value    LifeSupport    deck-7    airChecks
    Should Be Equal As Integers    ${air}    ${air_stopped}
    ${timers}=    Actor Timer Names    LifeSupport    deck-7
    Should Be Empty    ${timers}
    ${reminders}=    Actor Reminders    LifeSupport    deck-7
    Should Be Equal    ${reminders}    ${{ [{'name': 'ScrubberCycle', 'period': '@every 10s'}] }}
    Assert Pretty JSON Output
    ...    curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/timers | jq '.timers | map({name, period})'
    ...    []
    Assert Pretty JSON Output
    ...    curl -s http://localhost:3540/v1.0/actors/LifeSupport/deck-7/reminders | jq '.reminders | map({name, period})'
    ...    ${REMINDERS_JSON}

    # 6. Stop deck 7: nothing is listed and the Scheduler job is gone.
    ${code}=    Capture Command Output
    ...    curl -s -o /dev/null -w '\%{http_code}\\n' -X POST http://localhost:5401/life-support/deck-7/stop
    Should Be Equal    ${code}    204
    ${timers}=    Actor Timer Names    LifeSupport    deck-7
    Should Be Empty    ${timers}
    ${reminders}=    Actor Reminder Names    LifeSupport    deck-7
    Should Be Empty    ${reminders}
    ${jobs}=    Run And Expect RC Zero    dapr scheduler list
    Should Not Contain    ${jobs.stdout}    ${SCHEDULER_JOB}

Deck Status Is Unreachable
    # With the demo stopped, the status endpoint must not answer (the restart is real).
    ${result}=    Run Process    curl -s -o /dev/null --max-time 2 http://localhost:5401/life-support/deck-7    shell=True
    Should Be Equal As Integers    ${result.rc}    7
    RETURN    ${True}

# doc-sync coverage (the commands are run above through keywords that build them from the
# language and the folder, or from dapr_actors.py):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/LifeSupport
#   cd /root/university-labs/actors
#   cd dotnet/Demo4-LifeSupport
#   cd python/demo4-life-support
#   cd java/demo4-life-support
#   cd typescript/demo4-life-support
#   dapr run -f .
# The start and stop commands above are written with Robot's escapes (\% and \\n); as the page
# shows them:
#   curl -s -o /dev/null -w '%{http_code}\n' -X POST http://localhost:5401/life-support/deck-7/start
#   curl -s -o /dev/null -w '%{http_code}\n' -X POST http://localhost:5401/life-support/deck-7/stop
