*** Settings ***
Name              Ch2 Durable Agent HTTP
Documentation     Drift test for dapr-agents page 2: demo 2 runs `durable-agent`, a DurableAgent served
...               over HTTP by AgentRunner on port 5501. The suite runs the page's clean start, starts
...               the demo as the learner does (`dapr run -f .` in the demo folder), starts a task with
...               `curl` and checks that an instance ID comes back, that the instance reaches COMPLETED
...               (status endpoint and Dev Dashboard), that the log shows the `slow_weather_func` call
...               and that the Dashboard history has the activities the page names.
...
...               The same flow runs twice in a row (the second attempt must still read right: the
...               Workflows page then lists more than one instance and the page tells the learner to
...               use the ID that `curl` returned). A third test is the page's durability step: stop the
...               app right after the tool-call log line, start it again and check that the SAME
...               instance completes without repeating the first LLM call.
...
...               The words of the LLM answer are never asserted, only structure: IDs, statuses, log
...               markers and activity names.
Resource          ../../../tools/track-tester/resources/agents.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${APP_LOG}            ${TEMPDIR}/dapr-agents-ch2.log
${APP_LOG_RESTART}    ${TEMPDIR}/dapr-agents-ch2-restart.log
${DEMO_APP}             durable-agent
@{DEMO_APPS}          durable-agent
${WORKFLOW_NAME}      WeatherAgent.workflow
# The page's commands, exactly as shown (the doc-sync check reads them from this file).
${START_TASK}         curl -s -X POST localhost:5501/agent/run -H "Content-Type: application/json" -d '{"task": "What is the weather in London?"}' | jq -r '.instance_id'
${READ_STATUS}        curl -s localhost:5501/agent/instances/$INSTANCE_ID | jq
${FIRST_ID}           ${EMPTY}

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Agent Ports Should Be Free

Durable Agent Completes A Task First Attempt
    [Tags]    python
    [Setup]    Wait For The Agent Ports To Be Free
    [Teardown]    Stop Agent Demo
    ${id}=    The Page Flow Completes One Task
    Set Suite Variable    ${FIRST_ID}    ${id}

Durable Agent Completes A Task Second Attempt
    [Documentation]    A second attempt after a stop and a clean start: a new instance, listed next to
    ...    the first one, and the same activities.
    [Tags]    python
    [Setup]    Wait For The Agent Ports To Be Free
    [Teardown]    Stop Agent Demo
    ${id}=    The Page Flow Completes One Task
    Should Not Be Equal    ${id}    ${FIRST_ID}
    # The Workflows page lists every instance of the earlier attempt too; the newest is this one.
    ${items}=    Dashboard Workflow Instances    ${DEMO_APP}    ${WORKFLOW_NAME}
    Should Be Equal    ${items}[0][instanceId]    ${id}
    ${ids}=    Evaluate    [i['instanceId'] for i in $items]
    Should Contain    ${ids}    ${FIRST_ID}

Durable Agent Resumes After A Restart
    [Tags]    python
    [Setup]    Wait For The Agent Ports To Be Free
    [Teardown]    Stop Agent Demo
    Run The Agents Clean Start
    Start Agent Demo    ${DEMO2}    app_ids=${DEMO_APPS}    log=${APP_LOG}
    ${id}=    Start Agent Task
    # Press Ctrl+C while the log shows the tool call.
    Wait Until Log Contains    ${APP_LOG}    Function name: slow_weather_func    120s
    Stop Agent Demo
    # Run `dapr run -f .` again: the same instance completes without a new request.
    Start Agent Demo    ${DEMO2}    app_ids=${DEMO_APPS}    log=${APP_LOG_RESTART}
    Wait Until Agent Instance Completed    ${id}
    Wait Until Dashboard Workflow Completed    ${id}    ${DEMO_APP}
    # The first LLM call is not repeated: the restarted log has no new tool-call request, only the
    # tool result, and the history has the two call_llm steps of one run.
    Wait Until Log Contains    ${APP_LOG_RESTART}    slow_weather_func(tool)    60s
    ${restarted}=    Get File    ${APP_LOG_RESTART}
    Should Not Contain    ${restarted}    Function name: slow_weather_func
    ${activities}=    Dashboard Workflow Activities    ${id}    ${DEMO_APP}
    ${llm_calls}=    Evaluate    $activities.count('call_llm')
    Should Be Equal As Integers    ${llm_calls}    2

*** Keywords ***
The Page Flow Completes One Task
    [Documentation]    Before you start (clean start), run the demo, start a task, read its status and
    ...    check the Dashboard. Returns the instance ID.
    Run The Agents Clean Start
    Start Agent Demo    ${DEMO2}    app_ids=${DEMO_APPS}    log=${APP_LOG}
    ${id}=    Start Agent Task
    Should Match Regexp    ${id}    ^[0-9a-f]{32}$
    Wait Until Agent Instance Completed    ${id}
    # The status endpoint (the page's curl with jq), checked on its structure.
    ${status}=    Capture Command Output    curl -s localhost:5501/agent/instances/${id} | jq -r '.name + " " + .runtime_status'
    Should Be Equal    ${status}    dapr.agents.WeatherAgent.workflow COMPLETED
    # The log shows the tool call and its result.
    Wait Until Log Contains    ${APP_LOG}    Function name: slow_weather_func    30s
    Wait Until Log Contains    ${APP_LOG}    slow_weather_func(tool)    30s
    # Dashboard: Workflows page status and the activity history in Events.
    Wait Until Dashboard Workflow Completed    ${id}    ${DEMO_APP}
    ${activities}=    Dashboard Workflow Activities    ${id}    ${DEMO_APP}
    ${expected}=    Create List    record_initial_entry    load_tools    call_llm    run_tool
    ...    save_tool_results    call_llm    summarize    finalize_workflow
    Should Be Equal    ${activities}    ${expected}
    RETURN    ${id}

# doc-sync coverage (the commands are run above through keywords that build them from the
# demo folder, the clean-start variable and ${START_TASK} / ${READ_STATUS}):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'agents:*' | xargs -r redis-cli DEL"
#   cd /root/university-labs/agents/python/demo2-durable-agent-http
#   dapr run -f .
#   INSTANCE_ID=$(curl -s -X POST localhost:5501/agent/run -H "Content-Type: application/json" -d '{"task": "What is the weather in London?"}' | jq -r '.instance_id')
#   echo $INSTANCE_ID
#   curl -s localhost:5501/agent/instances/$INSTANCE_ID | jq
