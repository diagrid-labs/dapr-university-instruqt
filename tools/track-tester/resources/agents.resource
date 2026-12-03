# Reusable keywords for the dapr-agents suites. Imports the generic Dapr process and assertion
# keywords from dapr.resource and the Dev Dashboard keywords from libraries/dev_dashboard.py, and
# adds what the agent pages share: starting and stopping a demo the way the learner does (`dapr run
# -f .` from the demo folder), the agent's HTTP endpoints, and the registry clean start.
#
# The suites never assert on LLM wording, only on structure: log markers, statuses, activity names.

*** Settings ***
Resource     dapr.resource
Library      ../libraries/dev_dashboard.py
Variables    ../variables/dapr_agents.py

*** Variables ***
# `exec` makes the shell that Robot starts become `dapr run` itself, so the SIGINT that
# `Stop Process With SIGINT` sends reaches it as a Ctrl+C would.
${DAPR_RUN}    exec dapr run -f .
${AGENT_ALIAS}    agentdemo

*** Keywords ***
Agent Port Should Be Free
    [Arguments]    ${port}
    # curl exits 7 (connection refused) only when nothing listens.
    ${result}=    Run Process    curl -s -o /dev/null --max-time 2 http://localhost:${port}/    shell=True
    Should Be Equal As Integers    ${result.rc}    7
    ...    msg=Something is already listening on port ${port}. Stop the leaked app before running this suite.

The Agent Ports Should Be Free
    FOR    ${port}    IN    5501    5502    3550    3551    3552
        Agent Port Should Be Free    ${port}
    END

Wait For The Agent Ports To Be Free
    # The previous app can take a moment to release its ports after SIGINT.
    FOR    ${port}    IN    5501    5502    3550    3551    3552
        Wait Until Keyword Succeeds    30s    1s    Agent Port Should Be Free    ${port}
    END

Run The Agents Clean Start
    # The page's clean start, as the page shows it: deletes the agent registry entries from Redis.
    Run And Expect RC Zero    ${CLEAN_START_REGISTRY}
    ${left}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'agents:*'
    Should Be Empty    ${left}    msg=The clean start left registry keys: ${left}

Start Agent Demo
    # `dapr run -f .` in the demo folder, as the page's run section. ${dir} is the demo folder name
    # (${DEMO1} to ${DEMO5}) or an absolute path. Waits until every app in ${app_ids} is listed by
    # the Dev Dashboard's Applications page as healthy (demo 1 exits within seconds, so pass an
    # empty list for it and wait on its log instead). ${log} is the process's output file.
    [Arguments]    ${dir}    ${app_ids}=@{EMPTY}    ${log}=${TEMPDIR}/agent-demo.log    ${timeout}=180s
    ${path}=    Evaluate    os.path.join($AGENTS_BASE, $dir)    modules=os
    Start Background Process    ${DAPR_RUN}    ${log}    ${AGENT_ALIAS}    cwd=${path}
    FOR    ${app_id}    IN    @{app_ids}
        Wait Until Dashboard App Is Healthy    ${app_id}    ${timeout}
    END
    RETURN    ${log}

Wait Until The Agent Subscribes
    # Pub/sub demos (page 3): `Started Dapr with app id` and the Dashboard's health dot come before
    # the app has called runner.subscribe, so wait for the Dashboard's Subscriptions page to list
    # the topic before publishing.
    [Arguments]    ${app_id}    ${topic}    ${timeout}=120s
    Wait Until Dashboard App Subscribes    ${app_id}    ${topic}    ${timeout}

Stop Agent Demo
    # The page's Ctrl+C in the Dapr CLI window, then wait until every port is released.
    Stop Process With SIGINT If Running    ${AGENT_ALIAS}    30s
    Wait For The Agent Ports To Be Free

Start Agent Task
    # POST /agent/run on the HTTP agent (demos 2 and 5's triage agent): returns the instance ID.
    # Waits for the port first, so call it right after Start Agent Demo.
    [Arguments]    ${task}=What is the weather in London?    ${url}=${AGENT_URL}
    Wait Until App Responds    ${url}/openapi.json    120s
    ${id}=    Capture Command Output
    ...    curl -s -X POST ${url}/agent/run -H "Content-Type: application/json" -d '{"task": "${task}"}' | jq -r '.instance_id'
    Should Not Be Empty    ${id}
    Should Not Be Equal    ${id}    null    msg=POST /agent/run returned no instance_id
    RETURN    ${id}

Agent Instance Status
    # runtime_status from GET /agent/instances/<id> (RUNNING, COMPLETED, FAILED ...).
    [Arguments]    ${id}    ${url}=${AGENT_URL}
    ${status}=    Capture Command Output    curl -s ${url}/agent/instances/${id} | jq -r '.runtime_status'
    RETURN    ${status}

Agent Instance Should Be Completed
    [Arguments]    ${id}    ${url}=${AGENT_URL}
    ${status}=    Agent Instance Status    ${id}    ${url}
    Should Be Equal    ${status}    COMPLETED    msg=Instance ${id} is ${status}, not COMPLETED

Wait Until Agent Instance Completed
    # LLM calls vary in latency; a run takes about 10 s but may take longer.
    [Arguments]    ${id}    ${timeout}=120s    ${url}=${AGENT_URL}
    Wait Until Keyword Succeeds    ${timeout}    2s    Agent Instance Should Be Completed    ${id}    ${url}

Dashboard Workflow Status
    # The status the Dashboard's Workflows page shows for the instance, as the pill reads it
    # (COMPLETED, RUNNING, FAILED). ${app_id} narrows the lookup; empty searches every app.
    [Arguments]    ${id}    ${app_id}=${EMPTY}
    ${status}=    Dashboard Workflow Status Of    ${id}    ${app_id}
    RETURN    ${status}

Dashboard Workflow Should Be Completed
    [Arguments]    ${id}    ${app_id}=${EMPTY}
    ${status}=    Dashboard Workflow Status    ${id}    ${app_id}
    Should Be Equal    ${status}    COMPLETED    msg=The Dashboard shows ${id} as ${status}

Wait Until Dashboard Workflow Completed
    [Arguments]    ${id}    ${app_id}=${EMPTY}    ${timeout}=120s
    Wait Until Keyword Succeeds    ${timeout}    2s    Dashboard Workflow Should Be Completed    ${id}    ${app_id}

Dashboard Workflow Activities
    # The activity names in the instance's Events (TaskScheduled), in order, e.g. call_llm,
    # run_tool. Returns a list of the short names (the part after the last dot).
    [Arguments]    ${id}    ${app_id}=${EMPTY}
    ${names}=    Dashboard Workflow Activity Names    ${id}    ${app_id}
    RETURN    ${names}

Dashboard App Components
    # The component names the Dashboard's Components page lists for the app (e.g. llm-provider).
    [Arguments]    ${app_id}
    ${names}=    Dashboard App Component Names    ${app_id}
    RETURN    ${names}

Dashboard Child Workflows
    # The child workflow instances of a parent: a list of {instanceId, name, status, appId}.
    [Arguments]    ${parent_id}    ${app_id}=${EMPTY}
    ${children}=    Dashboard Child Workflow Instances    ${parent_id}    ${app_id}
    RETURN    ${children}

Dashboard Workflow Instances
    # The Workflows page's list for an app, newest first: a list of {instanceId, name, status,
    # parentInstanceId}. ${name_contains} filters on the workflow name.
    [Arguments]    ${app_id}    ${name_contains}=${EMPTY}
    ${items}=    Dashboard Workflow Instance List    ${app_id}    ${name_contains}
    RETURN    ${items}
