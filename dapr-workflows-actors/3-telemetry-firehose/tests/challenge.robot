*** Settings ***
Name              Ch3 Telemetry Firehose
Documentation     Drift test for dapr-workflows-actors page 3 (The telemetry firehose). Placeholder: the page text
...               and its walk-through are added in a later task. Until then the suite only checks that
...               the ports of both apps are free, so a leaked process from a previous run fails loudly
...               here rather than inside the next suite.
Resource          ../../../tools/track-tester/resources/workflows_actors.resource

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free
