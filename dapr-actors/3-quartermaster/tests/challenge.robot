*** Settings ***
Name              Ch3 Quartermaster
Documentation     Drift test for dapr-actors page 3: demo 3 adds the `Quartermaster` actor (`meridian`),
...               which moves crates between `CargoHold` actors by calling them through proxies. The
...               suite runs the page's clean start (after seeding a stray hold), then the page's
...               sequence: load 10 into `hold-a`, transfer 10 to `hold-b`, read both holds and the
...               quartermaster, the same transfer again (refused, 409), the Dapr Dev Dashboard's view of
...               both actor types and their state, the Dashboard's Invoke of the get-crates method on
...               `hold-b` with each SDK's method name, and ten one-crate transfers at once.
Resource          ../../../tools/track-tester/resources/actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${LOG}            ${TEMPDIR}/dapr-actors-ch3.log
# The page's expected outputs, as compact JSON; jq prints them formatted.
${HOLD_A_10}      {"holdId":"hold-a","crates":10}
${MOVED_10}       {"transfers":1,"from":{"holdId":"hold-a","crates":0},"to":{"holdId":"hold-b","crates":10}}
${HOLD_A_0}       {"holdId":"hold-a","crates":0}
${HOLD_B_10}      {"holdId":"hold-b","crates":10}
${HOLD_B_20}      {"holdId":"hold-b","crates":20}
${QM_1}           {"transfers":1}
${QM_11}          {"transfers":11}
${REFUSED}        {"error":"INSUFFICIENT_CRATES"}

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free

DotNet Quartermaster
    [Tags]    dotnet
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Quartermaster    dotnet

Python Quartermaster
    [Tags]    python
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Quartermaster    python

Java Quartermaster
    [Tags]    java
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Quartermaster    java    timeout=300s

TypeScript Quartermaster
    [Tags]    typescript
    [Setup]    Wait For The Ports To Be Free
    [Teardown]    Stop The Demo
    Walk Through Quartermaster    typescript

*** Keywords ***
Read The Holds And The Quartermaster
    [Arguments]    ${hold_a}    ${hold_b}    ${quartermaster}
    Assert Pretty JSON Output    curl -s http://localhost:5401/holds/hold-a | jq    ${hold_a}
    Assert Pretty JSON Output    curl -s http://localhost:5401/holds/hold-b | jq    ${hold_b}
    Assert Pretty JSON Output    curl -s http://localhost:5401/quartermaster | jq    ${quartermaster}

Walk Through Quartermaster
    [Arguments]    ${lang}    ${timeout}=180s
    ${demo_dir}=    Set Variable    ${ACTORS_BASE}/${DEMO3}[${lang}]
    Build Step For    ${lang}    ${demo_dir}

    # Before you start: page 2 leaves hold-a at 100 crates; the page's clean start removes it.
    Seed A Stray Key    operations||CargoHold||hold-a||crates    100
    Run The Clean Start

    # 3. Run the demo.
    Start The Demo    ${demo_dir}    ${LOG}    Quartermaster    ${timeout}

    # 4. Move 10 crates, read the holds and the quartermaster, then the refused transfer.
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 10}' | jq
    ...    ${HOLD_A_10}
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5401/transfers -H 'Content-Type: application/json' -d '{"from": "hold-a", "to": "hold-b", "count": 10}' | jq
    ...    ${MOVED_10}
    Read The Holds And The Quartermaster    ${HOLD_A_0}    ${HOLD_B_10}    ${QM_1}
    ${answer}=    Run And Expect RC Zero
    ...    curl -s -w '\%{http_code}\\n' -X POST http://localhost:5401/transfers -H 'Content-Type: application/json' -d '{"from": "hold-a", "to": "hold-b", "count": 10}'
    Should Be Equal    ${answer.stdout.strip()}    ${REFUSED}409
    Assert Pretty JSON Output    curl -s http://localhost:5401/quartermaster | jq    ${QM_1}

    # 5. The Dapr Dev Dashboard: both actor types, the holds' crates and the quartermaster's count.
    Wait Until Actor Type Count    CargoHold    2    timeout=15s
    Wait Until Actor Type Count    Quartermaster    1    timeout=15s
    ${a}=    Actor State Value    CargoHold    hold-a    crates
    Should Be Equal As Integers    ${a}    0
    ${b}=    Actor State Value    CargoHold    hold-b    crates
    Should Be Equal As Integers    ${b}    10
    ${t}=    Actor State Value    Quartermaster    meridian    transfers
    Should Be Equal As Integers    ${t}    1

    # 6. Invoke from the Dapr Dev Dashboard: the get-crates method on hold-b, by its SDK's name.
    ${status}    ${body}=    Invoke Actor Via Dashboard    CargoHold    hold-b    ${GET_CRATES_METHOD}[${lang}]
    Should Be Equal As Integers    ${status}    200
    Should Be Equal As Integers    ${body}    10

    # 7. Ten one-crate transfers at once: the totals still add up.
    Assert Pretty JSON Output
    ...    curl -s -X POST http://localhost:5401/holds/hold-a/crates -H 'Content-Type: application/json' -d '{"count": 10}' | jq
    ...    ${HOLD_A_10}
    Run And Expect RC Zero
    ...    for i in $(seq 1 10); do curl -s -o /dev/null -X POST http://localhost:5401/transfers -H 'Content-Type: application/json' -d '{"from": "hold-a", "to": "hold-b", "count": 1}' & done; wait
    Read The Holds And The Quartermaster    ${HOLD_A_0}    ${HOLD_B_20}    ${QM_11}

# doc-sync coverage (the commands are run above through keywords that build them from the
# language and the folder, or from dapr_actors.py; the refused transfer is run with -w to also
# check its 409, which the page shows as text):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL"
#   dapr scheduler delete-all actor/LifeSupport
#   cd /root/university-labs/actors
#   cd dotnet/Demo3-Quartermaster
#   cd python/demo3-quartermaster
#   cd java/demo3-quartermaster
#   cd typescript/demo3-quartermaster
#   dapr run -f .
#   curl -s -X POST http://localhost:5401/transfers -H 'Content-Type: application/json' -d '{"from": "hold-a", "to": "hold-b", "count": 10}' | jq
