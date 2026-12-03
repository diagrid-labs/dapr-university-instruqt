*** Settings ***
Name              Ch3 Durable Agent Pubsub
Documentation     Drift test for dapr-agents page 3: demo 3 runs `durable-agent-subscriber`, the same
...               DurableAgent as page 2 but subscribed to the topic `weather.requests` (no HTTP
...               endpoint, no app port). The suite runs the page's clean start, starts the demo as the
...               learner does (`dapr run -f .` in the demo folder), waits until the Dashboard's
...               Subscriptions page lists `weather.requests` for the app, publishes a message with the page's
...               `dapr publish` command and checks that the log shows the `slow_weather_func` call and
...               a final `WeatherAgent(assistant)` message after the tool result, and that the Dev
...               Dashboard lists a new COMPLETED instance for `durable-agent-subscriber`.
...
...               The words of the LLM answer are never asserted, only structure: log markers, the
...               instance status and the activity names.
Resource          ../../../tools/track-tester/resources/agents.resource
Suite Teardown    Terminate All Processes    kill=True

*** Variables ***
${APP_LOG}          ${TEMPDIR}/dapr-agents-ch3.log
${DEMO_APP}         durable-agent-subscriber
${TOPIC}            weather.requests
@{DEMO_APPS}        durable-agent-subscriber
${WORKFLOW_NAME}    WeatherAgent.workflow
# The page's publish command, exactly as shown (the doc-sync check reads it from this file).
${PUBLISH}          dapr publish --publish-app-id durable-agent-subscriber --pubsub agent-pubsub --topic weather.requests --data '{"task": "What is the weather in London?"}'

*** Test Cases ***
Ports Are Free Before The App Starts
    [Documentation]    A process leaked by a previous run squats a port and makes the next
    ...    `dapr run` fail with a bind error. Fail loudly here instead of inside the next test.
    The Agent Ports Should Be Free

Durable Agent Runs A Task From A Published Message
    [Tags]    python
    [Setup]    Wait For The Agent Ports To Be Free
    [Teardown]    Stop Agent Demo
    Run The Agents Clean Start
    Start Agent Demo    ${DEMO3}    app_ids=${DEMO_APPS}    log=${APP_LOG}
    # Ready signal: the Dashboard's Subscriptions page lists the topic (the app has subscribed).
    Wait Until The Agent Subscribes    ${DEMO_APP}    ${TOPIC}
    ${before}=    Known Instance IDs
    ${out}=    Capture Command Output    ${PUBLISH}
    Should Contain    ${out}    Event published successfully
    # The log: the message became a user turn, the agent asked for the tool, the tool ran and
    # the agent answered after the tool result.
    Wait Until Log Contains    ${APP_LOG}    Function name: slow_weather_func    120s
    Wait Until Log Contains    ${APP_LOG}    slow_weather_func(tool)    60s
    Wait Until Keyword Succeeds    60s    2s    Log Has A Final Agent Message After The Tool Result
    # The Dashboard lists a new instance and it completes.
    ${id}=    Wait Until Keyword Succeeds    60s    2s    New Instance Appears    ${before}
    Wait Until Dashboard Workflow Completed    ${id}    ${DEMO_APP}
    ${activities}=    Dashboard Workflow Activities    ${id}    ${DEMO_APP}
    Should Contain    ${activities}    run_tool
    Should Contain    ${activities}    finalize_workflow

*** Keywords ***
Known Instance IDs
    ${items}=    Dashboard Workflow Instances    ${DEMO_APP}    ${WORKFLOW_NAME}
    ${ids}=    Evaluate    [i['instanceId'] for i in $items]
    RETURN    ${ids}

New Instance Appears
    [Arguments]    ${before}
    ${now}=    Known Instance IDs
    ${new}=    Evaluate    [i for i in $now if i not in $before]
    Should Not Be Empty    ${new}
    RETURN    ${new}[0]

Log Has A Final Agent Message After The Tool Result
    ${log}=    Get File    ${APP_LOG}
    Should Match Regexp    ${log}    (?s)slow_weather_func\\(tool\\).*WeatherAgent\\(assistant\\):\\s*\\n\\s*\\S

# doc-sync coverage (the commands are run above through keywords that build them from the
# demo folder, the clean-start variable and ${PUBLISH}):
#   docker exec dapr_redis sh -c "redis-cli --scan --pattern 'agents:*' | xargs -r redis-cli DEL"
#   cd /root/university-labs/agents/python/demo3-durable-agent-pubsub
#   dapr run -f .
#   dapr publish --publish-app-id durable-agent-subscriber --pubsub agent-pubsub --topic weather.requests --data '{"task": "What is the weather in London?"}'
