*** Settings ***
Name              Ch4 Life Support
Documentation     Drift test for dapr-actors page 4.
Resource          ../../../tools/track-tester/resources/actors.resource
Suite Teardown    Terminate All Processes    kill=True

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Demo Ports Should Be Free
