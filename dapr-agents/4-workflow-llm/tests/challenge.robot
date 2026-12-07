*** Settings ***
Name              Ch4 Workflow LLM
Documentation     Drift test for dapr-agents page 4: demo 4 runs `workflow-llms`, a plain Dapr workflow
...               (`analyze_topic`) with two LLM activities (`create_outline`, `write_blog`). The app has
...               no app port and starts the workflow itself, so the suite starts the demo as the learner
...               does (`dapr run -f .` in the demo folder), waits for the `Final Blog Post` log line and
...               checks that the Dapr Dev Dashboard lists the instance as COMPLETED with its two activities.
...
...               The words of the LLM answer are never asserted, only structure: log markers, the
...               instance status and the activity names.
Resource          ../../../tools/track-tester/resources/agents.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${APP_LOG}          ${TEMPDIR}/dapr-agents-ch4.log
${DEMO_APP}         workflow-llms
${WORKFLOW_NAME}    analyze_topic

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Agent Ports Should Be Free

LLM Workflow Runs Two Activities
    [Tags]    python
    [Setup]    Wait For The Agent Ports To Be Free
    [Teardown]    Stop Agent Demo
    Start Agent Demo    ${DEMO4}    log=${APP_LOG}
    # The workflow starts by itself and the app prints the result when it is done.
    Wait Until Log Contains    ${APP_LOG}    Workflow started:    120s
    Wait Until Log Contains    ${APP_LOG}    Final Blog Post    120s
    ${log}=    Get File    ${APP_LOG}
    ${id}=    Evaluate    re.search(r'Workflow started: *([0-9a-f-]+)', $log).group(1)    modules=re
    # Dashboard: the instance is COMPLETED and its history has the two activities, in order.
    Wait Until Dashboard Workflow Completed    ${id}    ${DEMO_APP}
    ${activities}=    Dashboard Workflow Activities    ${id}    ${DEMO_APP}
    ${expected}=    Create List    create_outline    write_blog
    Should Be Equal    ${activities}    ${expected}

*** Keywords ***
# doc-sync coverage (the commands are run above through keywords that build them from the
# demo folder):
#   cd /root/university-labs/agents/python/demo4-workflow-llm
#   dapr run -f .
