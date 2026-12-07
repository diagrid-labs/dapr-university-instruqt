*** Settings ***
Name              Ch1 Cargo Holds
Documentation     Drift test for dapr-actors page 1: demo 1 runs `operations`, whose `CargoHold`
...               actors keep a crate count per hold ID. The suite clears earlier runs' state (the
...               page has no clean start, it is the first lab), loads `hold-a` and `hold-b` with the
...               page's curl commands, and checks on the Dapr Dev Dashboard what the page tells the learner
...               to look at: the active `CargoHold` count going 0, 1, 2 while the holds load and back
...               to 0 after the 15 s idle timeout, both IDs and `crates` = 8 after deactivation, the
...               State page record under its full key, and the count going back to 1 when the page's
...               read activates `hold-a`.
Resource          ../../../tools/track-tester/resources/actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}           ${TEMPDIR}/dapr-actors-ch1.log
# The page's expected outputs, as compact JSON; jq prints them formatted.
${HOLD_A_5}      {"holdId":"hold-a","crates":5}
${HOLD_A_8}      {"holdId":"hold-a","crates":8}
${HOLD_B_2}      {"holdId":"hold-b","crates":2}
# The key of hold-a's crates on the State page (page section 5), without the app prefix
# `operations||` that State Value adds.
&{CRATES_KEY}    dotnet=actors-next:CargoHold:hold-a:crates
...              python=CargoHold||hold-a||crates
...              java=CargoHold||hold-a||crates
...              typescript=CargoHold||hold-a||crates

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Cargo Holds
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Cargo Holds    dotnet

Python Cargo Holds
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Cargo Holds    python

Java Cargo Holds
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Cargo Holds    java    timeout=300s

TypeScript Cargo Holds
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Cargo Holds    typescript

*** Keywords ***
Walk Through Cargo Holds
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${ACTORS_BASE}/${DEMO1}[${lang}]
    Build Step For    ${lang}    ${demo_dir}

    # Not a page step: the page is the track's first lab and has no clean start, but the
    # suite clears what an earlier language or suite left behind.
    Run The Clean Start

    # 3. Run the demo.
    Start The Demo    ${demo_dir}    ${LOG}    CargoHold    ${timeout}

    # 4. Load two holds, with the Actors page open: 0 active before the first call, 1 after it.
    Wait Until Actor Type Count    CargoHold    0    timeout=15s
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 5}' | jq
    ...    ${HOLD_A_5}
    Wait Until Actor Type Count    CargoHold    1    timeout=15s
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 3}' | jq
    ...    ${HOLD_A_8}
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5401/holds/hold-b/crates -H 'Content-Type: application/json' -d '{"count": 2}' | jq
    ...    ${HOLD_B_2}

    # 4. 2 active holds after the last load, then 0 after the 15 s idle timeout.
    Wait Until Actor Type Count    CargoHold    2    timeout=15s
    Wait Until Actor Type Count    CargoHold    0    timeout=45s

    # 5. The hold details after deactivation: both IDs still listed, crates = 8, and the
    # State page lists the record under the stored key (State Value fails when it doesn't).
    ${ids}=    Actor Ids    CargoHold
    Should Be Equal    ${ids}    ${{ ['hold-a', 'hold-b'] }}
    ${crates}=    Actor State Value    CargoHold    hold-a    crates
    Should Be Equal As Integers    ${crates}    8
    ${stored}=    State Value    ${CRATES_KEY}[${lang}]
    Should Be Equal As Integers    ${stored}    8

    # 6. Activate a hold again: the page's read activates hold-a, the count goes back to 1.
    Assert Pretty JSON Output    curl -s http://localhost:5401/holds/hold-a | jq    ${HOLD_A_8}
    Wait Until Actor Type Count    CargoHold    1    timeout=15s

# doc-sync coverage (the commands are run above through keywords that build them from the
# language and the folder, or from dapr_actors.py):
#   cd /root/university-labs/actors
#   cd dotnet/Demo1-CargoHolds
#   cd python/demo1-cargo-holds
#   cd java/demo1-cargo-holds
#   cd typescript/demo1-cargo-holds
#   dapr run -f .
