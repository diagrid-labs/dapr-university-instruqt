*** Settings ***
Name              Ch1 LLM Client
Documentation     Drift test for dapr-agents page 1: demo 1 runs `llm-client`, a script that sends one
...               prompt to the `llm-provider` conversation component through the Dapr Conversation
...               API and prints the answer after `Response:`. The suite runs the page's key-marker
...               check, starts the demo as the learner does (`dapr run -f .` in the demo folder),
...               waits for the `Response:` line and checks that the Dev Dashboard lists the two
...               components the page names for `llm-client`.
...
...               The words of the LLM answer are never asserted, only the `Response:` prefix and
...               that the answer is not empty. The sidecar keeps running after the script exits (until
...               Ctrl+C), which is what lets the Dashboard list the app.
Resource          ../../../tools/track-tester/resources/agents.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${APP_LOG}                ${TEMPDIR}/dapr-agents-ch1.log
# The page's "Before you start" check: the sandbox setup leaves this file when no OpenAI key was
# provisioned. Neither the sandbox nor CI has it when the key is there.
${KEY_CHECK}          test -f /var/lib/lab-setup/openai-key-missing && echo "The OpenAI API key was not provisioned for this sandbox." || echo "The OpenAI API key is ready."
${KEY_READY}          The OpenAI API key is ready.

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Agent Ports Should Be Free

LLM Client Answers Through The Conversation API
    [Tags]    python
    [Setup]    Wait For The Agent Ports To Be Free
    [Teardown]    Stop Agent Demo
    # Before you start: the page's key check (the file only exists when the key was not provisioned).
    ${ready}=    Capture Command Output    ${KEY_CHECK}
    Should Be Equal    ${ready}    ${KEY_READY}

    # Run the demo as the page shows it. The script exits after its answer; the sidecar stays up.
    Start Agent Demo    ${DEMO1}    log=${APP_LOG}
    Wait Until Log Contains    ${APP_LOG}    Response:    120s
    ${output}=    Get File    ${APP_LOG}
    Should Match Regexp    ${output}    Response:\\s+\\S
    Should Not Contain    ${output}    status code: 401
    Wait Until Log Contains    ${APP_LOG}    Exited App successfully    60s

    # The Dashboard's Applications and Components pages list the app and its two components.
    Wait Until Dashboard App Is Healthy    llm-client    60s
    ${components}=    Dashboard App Components    llm-client
    Should Contain    ${components}    llm-provider
    Should Contain    ${components}    local-secret-store

# doc-sync coverage (the commands are run above through keywords that build them from the
# demo folder):
#   cd /root/university-labs/agents/python/demo1-llm-client
#   dapr run -f .
