# Reusable keywords for the dapr-workflows-actors suites. Imports the generic Dapr process and
# assertion keywords from dapr.resource, the Dev Dashboard keywords from
# libraries/dev_dashboard.py (actor keywords take app_id sensor-grid, workflow keywords app
# engineering) and the variables in dapr_workflows_actors.py, and adds what every page of this
# lab shares: the two apps' ports and the clean start. The page suites (Tasks 3 to 7) add what
# they need here as they are written.

*** Settings ***
Resource     dapr.resource
Library      ../libraries/dev_dashboard.py
Variables    ../variables/dapr_workflows_actors.py

*** Variables ***
# `exec` makes the shell that Robot starts become `dapr run` itself, so the SIGINT that
# `Stop Process With SIGINT` sends reaches it as a Ctrl+C would (see dapr-workflow-101 page 1).
${DAPR_RUN}    exec dapr run -f .
# Every port a demo of this track binds: sensor-grid app, the .NET actor channel, engineering app
# and both sidecars' HTTP and gRPC ports.
@{DEMO_PORTS}    5601    ${DOTNET_ACTOR_PORT}    5301    ${SENSOR_DAPR_HTTP_PORT}    ${SENSOR_DAPR_GRPC_PORT}    ${ENG_DAPR_HTTP_PORT}    ${ENG_DAPR_GRPC_PORT}

*** Keywords ***
Port Should Be Free
    [Arguments]    ${port}
    # curl exits 7 (connection refused) only when nothing listens. Anything else, an HTTP answer
    # (rc 0) or a gRPC server that doesn't speak HTTP/1.1 (another rc), means the port is taken.
    ${result}=    Run Process    curl -s -o /dev/null --max-time 2 http://localhost:${port}/    shell=True
    Should Be Equal As Integers    ${result.rc}    7
    ...    msg=Something is already listening on port ${port}. Stop the leaked app before running this suite.

The Demo Ports Should Be Free
    FOR    ${port}    IN    @{DEMO_PORTS}
        Port Should Be Free    ${port}
    END

Wait For The Ports To Be Free
    # The previous apps can take a moment to release the ports after SIGINT. Without this, a
    # readiness probe could be answered by the previous app, or the next sidecar fails to bind.
    FOR    ${port}    IN    @{DEMO_PORTS}
        Wait Until Keyword Succeeds    30s    1s    Port Should Be Free    ${port}
    END

Run The Clean Start
    # The page's clean start, the two commands as the page shows them, with the demos stopped.
    Run And Expect RC Zero    ${CLEAN_START_REDIS}
    Run And Expect RC Zero    ${CLEAN_START_SCHEDULER}
    ${left}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*'
    Should Be Empty    ${left}    msg=The clean start left keys of app sensor-grid: ${left}
