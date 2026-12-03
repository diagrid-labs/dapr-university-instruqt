*** Settings ***
Name              Ch5 Workflow Agents
Documentation     Drift test for dapr-agents page 5: demo 5 runs three apps, `triage-agent`,
...               `expert-agent` and `workflow`. The `workflow` app (no app port) starts
...               `support_workflow`, which calls the two agents as child workflows. The suite runs the
...               page's clean start, starts the demo as the learner does (`dapr run -f .` in the demo
...               folder), waits for the final log line and checks the log markers
...               (`get_customer_info`, `Triage result`, `Recommendation`), that the Dev Dashboard
...               lists the parent as COMPLETED and exactly two agent child workflows, and that the
...               parent's activity history is the two child workflow calls.
...
...               The words of the LLM answers are never asserted, only structure.
Resource          ../../../tools/track-tester/resources/agents.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${APP_LOG}          ${TEMPDIR}/dapr-agents-ch5.log
${PARENT_APP}       workflow
@{AGENT_APPS}       triage-agent    expert-agent

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Agent Ports Should Be Free

Workflow Calls Two Agents As Child Workflows
    [Tags]    python
    [Setup]    Wait For The Agent Ports To Be Free
    [Teardown]    Stop Agent Demo
    Run The Agents Clean Start
    # The `workflow` app has no app port: its health dot is green before it runs anything, so the
    # suite waits for the log, not for that app.
    Start Agent Demo    ${DEMO5}    app_ids=${AGENT_APPS}    log=${APP_LOG}
    Wait Until Log Contains    ${APP_LOG}    Workflow started:    120s
    Wait Until Log Contains    ${APP_LOG}    Final Recommendation    180s
    ${log}=    Get File    ${APP_LOG}
    Should Contain    ${log}    get_customer_info
    Should Contain    ${log}    Triage result:
    Should Contain    ${log}    Recommendation:
    ${id}=    Evaluate    re.search(r'Workflow started: *([0-9a-f-]+)', $log).group(1)    modules=re
    # Dashboard: the parent completes and has exactly two agent child workflows.
    Wait Until Dashboard Workflow Completed    ${id}    ${PARENT_APP}
    ${children}=    Dashboard Child Workflows    ${id}
    Length Should Be    ${children}    2
    ${names}=    Evaluate    sorted(c['name'] for c in $children)
    ${expected}=    Create List    dapr.agents.expert_agent.workflow    dapr.agents.triage_agent.workflow
    Should Be Equal    ${names}    ${expected}
    FOR    ${child}    IN    @{children}
        Wait Until Dashboard Workflow Completed    ${child}[instanceId]    ${child}[appId]
    END

*** Keywords ***
# doc-sync coverage (the commands are run above through keywords that build them from the
# demo folder and the clean-start variable):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'agents:*' | xargs -r redis-cli DEL"
#   cd /root/university-labs/agents/python/demo5-workflow-agents
#   dapr run -f .
