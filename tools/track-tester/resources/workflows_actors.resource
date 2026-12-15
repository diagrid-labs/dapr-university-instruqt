# Reusable keywords for the dapr-workflows-actors suites. Imports the generic Dapr process and
# assertion keywords from dapr.resource, the Dev Dashboard keywords from
# libraries/dev_dashboard.py (actor keywords take app_id sensor-grid, workflow keywords app
# engineering) and the variables in dapr_workflows_actors.py, and adds what every page of this
# lab shares: the two apps' ports and the clean start. The page suites (Tasks 3 to 7) add what
# they need here as they are written.

*** Settings ***
Resource     dapr.resource
Library      ../libraries/dev_dashboard.py
Library      ../libraries/sidecar_logs.py
Library      ../libraries/ports.py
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
    # readiness probe could be answered by the previous app, or the next sidecar fails to start.
    # Nothing answering is not enough: a sidecar stops answering when its graceful shutdown
    # starts, but its daprd process stays in `dapr list` a little longer, and `dapr run` refuses
    # any port a listed instance claims ("Port 50330 is not available"). So this waits for what
    # the Dapr CLI checks: no instance in `dapr list` on these ports, and every port bindable.
    Wait Until Keyword Succeeds    60s    1s    Ports Should Be Free For Dapr    @{DEMO_PORTS}

Run The Clean Start
    # The page's clean start: ONE Run block with the two commands, here as one shell script with
    # the commands in the page's order, with the demos stopped.
    Run And Expect RC Zero    ${CLEAN_START_REDIS}\n${CLEAN_START_SCHEDULER}
    ${left}=    Capture Command Output    docker exec dapr_redis redis-cli --scan --pattern 'sensor-grid||*'
    Should Be Empty    ${left}    msg=The clean start left keys of app sensor-grid: ${left}

Seed A Stray Reminder
    # A HullRepair reminder left by a later lab, which the clean start must remove. Needs no demo:
    # a stub actor host (libraries/actor_host_stub.py) behind a sensor-grid sidecar lets the
    # sidecar accept the reminder call. Call it with the demo ports free, and wait for them again.
    [Arguments]    ${actor_id}=stray-1    ${name}=stray
    Start Process    exec dapr run --app-id ${SENSOR_APP} --app-port 5601 --dapr-http-port ${SENSOR_DAPR_HTTP_PORT} --dapr-grpc-port ${SENSOR_DAPR_GRPC_PORT} -- python3 ${CURDIR}/../libraries/actor_host_stub.py 5601 HullRepair
    ...    shell=True    alias=stub-host    stdout=${TEMPDIR}/dapr-workflows-actors-stub.log    stderr=STDOUT
    Wait Until Keyword Succeeds    30s    1s    Run And Expect RC Zero    curl -sf http://localhost:${SENSOR_DAPR_HTTP_PORT}/v1.0/healthz
    Run And Expect RC Zero    curl -sf -X POST http://localhost:${SENSOR_DAPR_HTTP_PORT}/v1.0/actors/HullRepair/${actor_id}/reminders/${name} -H 'Content-Type: application/json' -d '{"dueTime":"1h"}'
    Stop Process With SIGINT    stub-host
    Wait For The Ports To Be Free

Scheduler Should Have No HullRepair Reminders
    ${out}=    Capture Command Output    dapr scheduler list -o json
    Should Not Contain    ${out}    actor/HullRepair

Scheduler Should Have A HullRepair Reminder
    ${out}=    Capture Command Output    dapr scheduler list -o json
    Should Contain    ${out}    actor/HullRepair

Seed A Stray Key
    # Leftover actor state from another page or language, which the clean start must remove.
    [Arguments]    ${key}    ${value}=7
    Run And Expect RC Zero    docker exec dapr_redis redis-cli HSET '${key}' data '${value}' version 1

Build Step For
    # The pre-build the sandbox runs for both apps of a demo (dapr-workflows-actors/scripts/
    # lab-setup.sh), so the timed run doesn't include it. TypeScript is installed by CI (`npm ci`)
    # before the suites run.
    [Arguments]    ${lang}    ${demo_dir}
    IF    '${lang}' == 'dotnet'
        Run And Expect RC Zero    dotnet build    ${demo_dir}/SensorGrid
        Run And Expect RC Zero    dotnet build    ${demo_dir}/Engineering
    ELSE IF    '${lang}' == 'python'
        Run And Expect RC Zero    uv sync    ${demo_dir}/sensor-grid
        Run And Expect RC Zero    uv sync    ${demo_dir}/engineering
    ELSE IF    '${lang}' == 'java'
        Run And Expect RC Zero    mvn -q -DskipTests package    ${demo_dir}/sensor-grid
        Run And Expect RC Zero    mvn -q -DskipTests package    ${demo_dir}/engineering
    ELSE
        Directory Should Exist    ${demo_dir}/sensor-grid/node_modules
        Directory Should Exist    ${demo_dir}/engineering/node_modules
    END

Start The Demo
    # `dapr run -f .` from the demo folder, as the page's run section: both apps and both sidecars.
    # Ready when both apps answer (a request to / calls no actor and starts no workflow), the
    # sensor-grid sidecar lists ${actor_type}, and the engineering sidecar lists the internal
    # workflow actor type, which it registers once the app's workflow runtime has connected.
    # If they don't get ready, the tail of the `dapr run` output is logged as a warning before the
    # test fails, and so is the tail of each sidecar's own log. `dapr run -f` writes the sidecars'
    # output only to `<app>/.dapr/logs/*_daprd_*.log`, so without it the warning shows just an app
    # retrying a closed port, never why its sidecar didn't start. The workflow uploads those files
    # with the Robot results as well.
    [Arguments]    ${demo_dir}    ${log}    ${timeout}=180s    ${actor_type}=HullSensor
    ${started}=    Evaluate    time.time() - 1    modules=time
    Start Background Process    ${DAPR_RUN}    ${log}    app    cwd=${demo_dir}
    TRY
        Wait Until App Responds    ${SENSOR_URL}/    ${timeout}
        Wait Until App Responds    ${ENG_URL}/    ${timeout}
        Wait Until Keyword Succeeds    60s    1s    Run And Expect RC Zero
        ...    curl -s http://localhost:${SENSOR_DAPR_HTTP_PORT}/v1.0/metadata | jq -e '.actorRuntime.activeActors[]? | select(.type == "${actor_type}")'
        Wait Until Keyword Succeeds    60s    1s    Run And Expect RC Zero
        ...    curl -s http://localhost:${ENG_DAPR_HTTP_PORT}/v1.0/metadata | jq -e '.actorRuntime.activeActors[]? | select(.type == "dapr.internal.default.${ENG_APP}.workflow")'
    EXCEPT    AS    ${error}
        ${output}=    Get File    ${log}    encoding_errors=replace
        ${tail}=    Evaluate    "\\n".join($output.splitlines()[-60:])
        Log    The demo didn't get ready. Last lines of ${log}:\n${tail}    WARN
        ${sidecars}=    Sidecar Log Tails    ${demo_dir}    ${started}
        Log    The sidecars' own logs for this start:\n${sidecars}    WARN
        Fail    ${error}
    END

Stop The Demo
    # The page's Ctrl+C in the Dapr CLI window, then wait until every port is released. Also stops
    # the stub actor host of `Seed A Stray Reminder` if that keyword failed before its own stop,
    # the same way as the app (SIGINT to the group, then the kill-tree fallback), so daprd and the
    # stub don't stay behind holding 5601 and 3560.
    Stop Process With SIGINT If Running    stub-host
    Stop Process With SIGINT If Running    app
    Wait For The Ports To Be Free

Count In File Should Be
    [Arguments]    ${file}    ${text}    ${expected}
    ${content}=    Get File    ${file}
    ${count}=    Get Count    ${content}    ${text}
    Should Be Equal As Integers    ${count}    ${expected}
    ...    msg=Expected "${text}" ${expected} time(s) in ${file}, found ${count}.

Both Apps Should Be Healthy On The Dashboard
    # The Applications page (`GET /api/apps`): one row per app, whose `health` the page shows as a
    # green dot. Other apps may be listed too (another terminal's); only these two are checked.
    ${apps}=    Capture Command Output    curl -s ${DEV_DASHBOARD_URL}/api/apps
    ${health}=    Evaluate    {a['appId']: a.get('health') for a in json.loads($apps)}    modules=json
    FOR    ${app}    IN    ${SENSOR_APP}    ${ENG_APP}
        ${state}=    Evaluate    $health.get($app)
        Should Be Equal    ${state}    healthy    msg=${app} is not healthy on the Applications page: ${health}
    END

Dashboard Actor Rows
    # The rows of the Actors page (`GET /api/actors`) of one host app, as {type: internal}. The
    # page hides the rows with `internal` true unless Show internal is ticked.
    [Arguments]    ${app_id}
    ${rows}=    Capture Command Output    curl -s ${DEV_DASHBOARD_URL}/api/actors
    ${types}=    Evaluate    {r['type']: r['internal'] for r in json.loads($rows) if r['appId'] == $app_id}    modules=json
    RETURN    ${types}

Dashboard Workflow Field
    # One field of the workflow page data (`GET /api/workflows/<app>/<id>`), through a jq filter,
    # as compact JSON.
    [Arguments]    ${instance_id}    ${filter}
    ${value}=    Capture Command Output
    ...    curl -s ${DEV_DASHBOARD_URL}/api/workflows/${ENG_APP}/${instance_id} | jq -c '${filter}'
    RETURN    ${value}

Terminate Running Track Workflows
    # Careful: this terminates ANY running workflow of app engineering whose ID starts with one
    # of TRACK_WF_PREFIXES, on this machine, whoever started it. It is meant for a Dapr instance
    # of this track's tester only, never one with real work in it.
    # Terminate this track's workflows that are still running (IDs starting with one of
    # TRACK_WF_PREFIXES), so a test that failed half-way leaves none behind for the next suite.
    # Other workflows of app engineering (another track's, another terminal's) are left alone.
    # `dapr workflow list` can't combine `-s` with `-o ids`, so read the JSON list; with no
    # workflows at all, or no app running, it prints a message instead of JSON.
    ${list}=    Run Process    dapr workflow list -a ${ENG_APP} -o json    shell=True    stderr=STDOUT
    IF    ${list.rc} != 0 or not $list.stdout.strip().startswith('[')    RETURN
    ${ids}=    Evaluate
    ...    [w['instanceID'] for w in json.loads($list.stdout) if w['runtimeStatus'] in ('RUNNING', 'SUSPENDED', 'PENDING') and w['instanceID'].startswith(tuple($TRACK_WF_PREFIXES))]
    ...    modules=json
    FOR    ${id}    IN    @{ids}
        Log    Clean-up: terminating ${id}    WARN
        Run Process    dapr workflow terminate ${id} -a ${ENG_APP}    shell=True
    END
    # Terminate is asynchronous, and purge only removes finished workflows.
    IF    ${ids}    Sleep    3s

Purge Track Workflows
    # Best effort, for teardowns and for leftovers of an earlier run: terminate this track's
    # workflows that still run, then purge each given ID. Results are ignored: an ID that doesn't
    # exist fails the purge, and with no app running there is nothing to talk to.
    [Arguments]    @{instance_ids}
    Terminate Running Track Workflows
    FOR    ${id}    IN    @{instance_ids}
        Run Process    dapr workflow purge ${id} -a ${ENG_APP}    shell=True
    END
