# Reusable keywords for the durable-agents suites. Imports the generic process and assertion
# keywords from dapr.resource and the track-wide literals from variables/durable_agents.py, and
# adds the one thing every page of this track does: start the damage-control app with
# `diagrid dev run`, wait for the readiness line it prints itself, and stop it again with the
# page's Ctrl+C.
#
# **There is no Dapr here.** This track runs against Diagrid, not a local sidecar, so nothing
# below starts `dapr run`, probes a sidecar port or talks to a Dev Dashboard. dapr.resource is
# imported for its process, log and command keywords, which are not Dapr-specific.
#
# All three frameworks run the same app ID on the same port (5601), so **only one app of this
# track can be up at a time** -- across frameworks, across pages and across suites. That is why
# starting waits for the port to be free and stopping waits for it to be released again.
#
# Page-specific things stay in the page's own suite: the run file, the page's curl commands, and
# anything a suite asserts on. This file holds only what pages 2, 3 and 4 genuinely share.

*** Settings ***
Resource     dapr.resource
Variables    ../variables/durable_agents.py

*** Variables ***
# One alias for the app process, because only one can run at a time (see above).
${ALIAS}            damagecontrol
# A cold start installs the app's dependencies (`uv sync` of an agent framework) before the app
# runs at all, which is the slow part; the readiness probe itself adds 2 to 6 seconds.
${START_TIMEOUT}    600s

*** Keywords ***
Start The Agent App
    [Documentation]    The page's `diagrid dev run -f <run file> --approve` from the demo folder,
    ...    then the wait for the readiness line the page tells the learner to wait for.
    ...
    ...    **${READY_LINE} and nothing earlier.** Not `Uvicorn running`: the port is open 2 to 6
    ...    seconds before the workflow backend accepts work, and a run posted into that gap came
    ...    back HTTP 500 `context canceled` on 9 of 9 attempts when this was measured. Waiting for
    ...    anything earlier makes a suite flaky in a way that looks like a product bug.
    ...
    ...    ${command} is the page's start command, with `exec ` in front of it (see ${DEV_RUN} in
    ...    the calling suite): without it, Linux's /bin/sh forks the command and the SIGINT from
    ...    Stop The Agent App never reaches the CLI.
    [Arguments]    ${cwd}    ${command}    ${log}    ${timeout}=${START_TIMEOUT}
    Directory Should Exist    ${cwd}
    Start Background Process    ${command}    ${log}    ${ALIAS}    cwd=${cwd}
    Wait Until Log Contains    ${log}    ${READY_LINE}    ${timeout}

Stop The Agent App
    [Documentation]    The page's Ctrl+C in the Diagrid CLI window, then the wait for the port.
    ...    `If Running` because a crash demo stops its own app: on page 3 the first process kills
    ...    itself, and signalling an already-reaped process would fail with ProcessLookupError and
    ...    hide the real failure.
    Stop Process With SIGINT If Running    ${ALIAS}    30s
    Wait Until The App Port Is Free

Wait Until The App Port Is Free
    [Documentation]    A leaked app from an earlier test squats port 5601 and makes the next
    ...    `diagrid dev run` fail with a bind error that looks nothing like its cause. Also used
    ...    as the "the app really died" check on page 3: a dead connection and a connection that
    ...    was never open look the same to the client, so the closed port is what tells a crash
    ...    apart from an app that never came up.
    Wait Until Keyword Succeeds    60s    2s    The App Port Should Be Free

The App Port Should Be Free
    [Documentation]    curl exits 7 (connection refused) only when nothing listens on the port.
    ...    An HTTP answer of any status, 404 included, means something is still there.
    ${result}=    Run Process    curl -s -o /dev/null --max-time 2 ${APP_URL}/    shell=True
    Should Be Equal As Integers    ${result.rc}    7
    ...    msg=Something is still listening on ${APP_URL}. Stop the leaked app before running this suite.
