*** Settings ***
Name              Ch2 Loading Frenzy
Documentation     Drift test for dapr-actors page 2: demo 2 adds `POST /holds/{holdId}/frenzy`, which
...               makes 100 concurrent one-crate loads into `hold-a`, through the actor (`mode=actor`)
...               or as read-wait-write against the State API (`mode=direct`). The suite runs the
...               page's clean start (after seeding a stray direct-mode key), both frenzies with the
...               page's curl commands, and checks the numbers the page promises: actor mode always
...               100, direct mode far below 100, an integer `durationMs`. On the Dapr Dev Dashboard it
...               checks the actor page of `hold-a` (`crates` = 100) and the State page's
...               `frenzy-hold-a` (the direct result).
...
...               The page says direct mode lands on 1, now and then 2. The suite only requires < 100,
...               so a slow runner doesn't flake, and logs the value it saw.
Resource          ../../../tools/track-tester/resources/actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}    ${TEMPDIR}/dapr-actors-ch2.log

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Loading Frenzy
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Loading Frenzy    dotnet

Python Loading Frenzy
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Loading Frenzy    python

Java Loading Frenzy
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Loading Frenzy    java    timeout=300s

TypeScript Loading Frenzy
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Loading Frenzy    typescript

*** Keywords ***
Run Frenzy
    # Run a frenzy curl from the page and return its JSON answer as a dictionary.
    [Arguments]    ${command}
    ${out}=    Capture Command Output    ${command}
    ${result}=    Evaluate    json.loads($out)    modules=json
    RETURN    ${result}

Walk Through Loading Frenzy
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${ACTORS_BASE}/${DEMO2}[${lang}]
    Build Step For    ${lang}    ${demo_dir}

    # Before you start: a direct-mode key from an earlier attempt, then the page's clean start.
    Seed A Stray Key    operations||frenzy-hold-a    42
    Run The Clean Start

    # 3. Run the demo.
    Start The Demo    ${demo_dir}    ${LOG}    CargoHold    ${timeout}

    # 4. Both frenzies, as the page runs them.
    ${actor}=    Run Frenzy    curl -s -X POST 'http://localhost:5401/holds/hold-a/frenzy?mode=actor' | jq
    Should Be Equal    ${actor}[mode]    actor
    Should Be Equal As Integers    ${actor}[expected]    100
    Should Be Equal As Integers    ${actor}[actual]    100
    Should Be True    isinstance($actor['durationMs'], int) and $actor['durationMs'] >= 0
    ${direct}=    Run Frenzy    curl -s -X POST 'http://localhost:5401/holds/hold-a/frenzy?mode=direct' | jq
    Should Be Equal    ${direct}[mode]    direct
    Should Be Equal As Integers    ${direct}[expected]    100
    Should Be True    0 < $direct['actual'] < 100    msg=direct mode landed ${direct}[actual] of 100
    Should Be True    isinstance($direct['durationMs'], int) and $direct['durationMs'] >= 0
    Log    ${lang}: direct mode actual=${direct}[actual], actor durationMs=${actor}[durationMs], direct durationMs=${direct}[durationMs]    console=True

    # 5. The Dapr Dev Dashboard: the actor page of hold-a and the State page's frenzy-hold-a.
    ${crates}=    Actor State Value    CargoHold    hold-a    crates
    Should Be Equal As Integers    ${crates}    100
    ${frenzy}=    State Value    frenzy-hold-a
    Should Be Equal As Integers    ${frenzy}    ${direct}[actual]

# doc-sync coverage (the commands are run above through keywords that build them from the
# language and the folder, or from dapr_actors.py):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/LifeSupport
#   cd /root/university-labs/actors
#   cd dotnet/Demo2-LoadingFrenzy
#   cd python/demo2-loading-frenzy
#   cd java/demo2-loading-frenzy
#   cd typescript/demo2-loading-frenzy
#   dapr run -f .
