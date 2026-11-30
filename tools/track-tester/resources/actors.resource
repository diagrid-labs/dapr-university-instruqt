# Reusable keywords for the dapr-actors suites. Imports the generic Dapr process and assertion
# keywords from dapr.resource and the Dev Dashboard keywords from libraries/dev_dashboard.py, and
# adds what every actors page shares: the ports, the clean start, and starting and stopping the
# `operations` demo the way the learner does.

*** Settings ***
Resource     dapr.resource
Library      ../libraries/dev_dashboard.py
Variables    ../variables/dapr_actors.py

*** Variables ***
# `exec` makes the shell that Robot starts become `dapr run` itself, so the SIGINT that
# `Stop Process With SIGINT` sends reaches it as a Ctrl+C would (see dapr-workflow-101 page 1).
${DAPR_RUN}    exec dapr run -f .

*** Keywords ***
Port Should Be Free
    [Arguments]    ${port}
    # curl exits 7 (connection refused) only when nothing listens. Anything else, an HTTP answer
    # (rc 0) or a gRPC server that doesn't speak HTTP/1.1 (another rc), means the port is taken.
    ${result}=    Run Process    curl -s -o /dev/null --max-time 2 http://localhost:${port}/    shell=True
    Should Be Equal As Integers    ${result.rc}    7
    ...    msg=Something is already listening on port ${port}. Stop the leaked app before running this suite.

The Demo Ports Should Be Free
    FOR    ${port}    IN    5401    ${DOTNET_ACTOR_PORT}    ${DAPR_HTTP_PORT}    ${DAPR_GRPC_PORT}
        Port Should Be Free    ${port}
    END

Wait For The Ports To Be Free
    # The previous app can take a moment to release the ports after SIGINT. Without this, a
    # readiness probe could be answered by the previous app, or the next sidecar fails to bind.
    FOR    ${port}    IN    5401    ${DOTNET_ACTOR_PORT}    ${DAPR_HTTP_PORT}    ${DAPR_GRPC_PORT}
        Wait Until Keyword Succeeds    30s    1s    Port Should Be Free    ${port}
    END

Run The Clean Start
    # The page's clean start, the two commands as the page shows them, with the demo stopped.
    Run And Expect RC Zero    ${CLEAN_START_REDIS}
    Run And Expect RC Zero    ${CLEAN_START_SCHEDULER}
    ${left}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'operations||*'
    Should Be Empty    ${left}    msg=The clean start left keys of app operations: ${left}

Seed A Stray Key
    # Leftover state from another page or language, which the clean start must remove.
    [Arguments]    ${key}    ${value}=7
    Run And Expect RC Zero    docker exec dapr_redis redis-cli HSET '${key}' data '${value}' version 1

Start The Demo
    # `dapr run -f .` from the demo folder, as the page's run section. Ready when the app answers
    # (a request that doesn't activate an actor) and the sidecar lists ${actor_type}.
    [Arguments]    ${demo_dir}    ${log}    ${actor_type}    ${timeout}=180s
    Start Background Process    ${DAPR_RUN}    ${log}    app    cwd=${demo_dir}
    Wait Until App Responds    ${APP_URL}/    ${timeout}
    Wait Until Keyword Succeeds    60s    1s    Run And Expect RC Zero
    ...    curl -s http://localhost:${DAPR_HTTP_PORT}/v1.0/metadata | jq -e '.actors[]? | select(.type == "${actor_type}")'

Stop The Demo
    # The page's Ctrl+C in the Dapr CLI window, then wait until every port is released.
    Stop Process With SIGINT If Running    app
    Wait For The Ports To Be Free

Build Step For
    # The pre-build the sandbox runs (dapr-actors/scripts/lab-setup.sh), so the timed run doesn't
    # include it. TypeScript is installed by CI (`npm ci`) before the suites run.
    [Arguments]    ${lang}    ${demo_dir}
    IF    '${lang}' == 'dotnet'
        Run And Expect RC Zero    dotnet build    ${demo_dir}/Operations
    ELSE IF    '${lang}' == 'python'
        Run And Expect RC Zero    uv sync    ${demo_dir}/operations
    ELSE IF    '${lang}' == 'java'
        Run And Expect RC Zero    mvn -q -DskipTests package    ${demo_dir}/operations
    ELSE
        Directory Should Exist    ${demo_dir}/operations/node_modules
    END
