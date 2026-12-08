# A .resource file holds reusable keywords (Robot Framework's equivalent of
# functions) that test suites import via `Resource    .../dapr.resource`. It has no
# *** Test Cases *** section — only *** Settings *** and *** Keywords ***.

*** Settings ***
# `Library` imports keywords from an external (Python) library. These three ship
# with Robot Framework: Process (start/stop processes), OperatingSystem (files),
# and Collections (list/dict helpers).
Library    Process
Library    OperatingSystem
Library    Collections
# String is used by Capture Command Output (Strip String).
Library    String
# Checks for assignment commands that pipe curl into jq (Output Should Be Pretty JSON, Split
# Pretty JSON With Status).
Library    ../libraries/jq_output.py

*** Keywords ***
# Each unindented name below defines a keyword. `[Arguments]` declares its
# parameters; `name=default` makes an argument optional. Keywords are called from
# suites (or other keywords) with 2+ spaces between the name and each argument.
Start Background Process
    # ${cwd}=${EMPTY} — optional working dir, defaulting to the built-in empty string.
    [Arguments]    ${command}    ${logfile}    ${alias}    ${cwd}=${EMPTY}
    # Truncate/create the log file so a stale one from a previous run can't be matched.
    Create File    ${logfile}    ${EMPTY}
    # Launch without blocking. shell=True runs via the shell; alias lets callers refer
    # to this process by name later; stderr=STDOUT merges both streams into the logfile.
    # Start `dapr run` as `exec dapr run …` (and a wrapper as `exec bash -c '… && exec dapr run …'`)
    # so the shell becomes the CLI. Linux's /bin/sh (dash) forks a plain command instead, `dapr run`
    # then moves itself into a new process group, and the SIGINT from Stop Process With SIGINT
    # never reaches it (see that keyword).
    ${handle}=    Start Process    ${command}    shell=True    alias=${alias}
    ...    cwd=${cwd}    stdout=${logfile}    stderr=STDOUT
    # `RETURN` hands the process handle back to the caller.
    RETURN    ${handle}

Wait Until Log Contains
    [Arguments]    ${logfile}    ${text}    ${timeout}=60s
    # Retry the wrapped keyword (File Should Contain) every 2s until it passes or the
    # timeout elapses. This is how we poll a log for an expected line.
    Wait Until Keyword Succeeds    ${timeout}    2s
    ...    File Should Contain    ${logfile}    ${text}

File Should Contain
    [Arguments]    ${logfile}    ${text}
    # Read the whole file, then assert the substring is present (fails otherwise).
    ${content}=    Get File    ${logfile}
    Should Contain    ${content}    ${text}

Stop Process With SIGINT
    [Arguments]    ${alias}    ${timeout}=15s
    # Referenced by the alias set in Start Background Process.
    # group=True signals the tracked process's whole group (like Ctrl+C). Robot starts
    # each process in its own session/group, so this targets only our process, not the
    # runner. For the SIGINT to reach the dapr CLI, the CLI must BE the tracked process:
    # start it with `exec dapr run …`. Without `exec`, Linux's /bin/sh (dash) forks the
    # command, `dapr run` calls setpgid(0,0) at startup and moves into a new group, and
    # the group SIGINT only hits the shell, which ignores it. macOS's /bin/sh (bash)
    # execs a single command, so there it worked either way.
    Send Signal To Process    SIGINT    ${alias}    group=True
    # Block until the process exits; if it overruns the timeout, do NOT rely on
    # Robot's built-in on_timeout=kill, since that only force-kills the single
    # tracked top-level PID (the `dapr run -f .` process), not its children.
    # daprd and the app process can survive that as orphans, still squatting the
    # fixed ports/app-id and corrupting the next test. Instead, wait without
    # killing, and if it's still not done, force-kill the whole tree.
    ${result}=    Wait For Process    ${alias}    timeout=${timeout}    on_timeout=continue
    IF    $result is None
        # SIGINT didn't stop the tree in time: the safety net. A group signal can't
        # reach everything here: a `dapr run` that a shell forked (no `exec`) sits in
        # its own group, and daprd and the app are each started in their own group
        # too. Left alone they survive as orphans (reparented to init) squatting the
        # fixed ports, even after a group-targeted SIGKILL. So walk the real OS
        # parent/child PID tree (not process groups) from the tracked PID, any depth,
        # and SIGKILL every descendant directly.
        ${pid}=    Get Process Id    ${alias}
        Run Process    bash    -c
        ...    kill_tree() { for c in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$c"; done; kill -9 "$1" 2>/dev/null; }; kill_tree ${pid}
        ${result}=    Wait For Process    ${alias}    timeout=10s    on_timeout=kill
    END
    RETURN    ${result}

Stop Process With SIGINT If Running
    # For teardowns: stop ${alias} only when it still runs. A test that failed before its start,
    # or between a stop and a restart, has no running process under the alias; signalling the
    # already-reaped process would fail with ProcessLookupError and hide the real failure.
    [Arguments]    ${alias}    ${timeout}=15s
    ${running}=    Run Keyword And Return Status    Process Should Be Running    ${alias}
    IF    ${running}    Stop Process With SIGINT    ${alias}    ${timeout}

Run And Expect RC Zero
    # Run a command to completion (blocking) and fail the test unless it exits 0.
    [Arguments]    ${command}    ${cwd}=${EMPTY}
    # stdout GOES TO A FILE, and that is not cosmetic. Robot's ProcessConfiguration._new_stream
    # returns subprocess.PIPE when stdout= is omitted -- not "a managed temp file", as this
    # comment claimed until 2026-12-08. A command whose output exceeds the OS pipe buffer
    # (~64 KiB) then deadlocks: the child blocks writing, Run Process blocks waiting, and the
    # keyword burns its whole timeout before the process is killed.
    #
    # That is not hypothetical. `diagrid workflow get` on a crashed-and-resumed LangGraph run
    # emits 66,508 bytes and hung for the full 300s in CI, while the same command outside Robot
    # returned in 1 second. Reproduced with 70 KB of output on Windows and Linux: PIPE hangs,
    # a file passes. Every other command in every track is under 64 KiB, which is the only
    # reason this went unnoticed.
    #
    # Pass an absolute path: _new_stream joins a relative name onto cwd. result.stdout still
    # works -- Robot reads the file back. stderr=STDOUT merges stderr into the same file.
    ${stdout_file}=    Set Variable    ${TEMPDIR}${/}run-and-expect-rc-zero.stdout
    ${result}=    Run Process    ${command}    shell=True    cwd=${cwd}
    ...    stdout=${stdout_file}    stderr=STDOUT    timeout=300s
    # ${result.rc} is the exit code. `msg=` is the failure message shown if it's non-zero;
    # \n is a newline so the captured output prints on its own line.
    Should Be Equal As Integers    ${result.rc}    0
    ...    msg=Command failed (rc=${result.rc}): ${command}\n${result.stdout}
    RETURN    ${result}

Assert Command Output Contains
    # Convenience wrapper: run a command (expecting rc 0) AND assert its output contains text.
    [Arguments]    ${command}    ${text}    ${cwd}=${EMPTY}
    ${result}=    Run And Expect RC Zero    ${command}    ${cwd}
    Should Contain    ${result.stdout}    ${text}
    RETURN    ${result}

Assert Pretty JSON Output
    # Run a command that pipes into jq (`curl -s URL | jq`) and assert its output is exactly
    # jq's formatting of the compact JSON ${compact}. Without pipefail a failed curl gives jq
    # empty input and rc 0, so the empty output fails the comparison instead.
    [Arguments]    ${command}    ${compact}    ${cwd}=${EMPTY}
    ${result}=    Run And Expect RC Zero    ${command}    ${cwd}
    Output Should Be Pretty JSON    ${result.stdout}    ${compact}
    RETURN    ${result}

Run Multi-App And Assert Markers
    # ${markers} is a list; iterated below to confirm each expected line appears in the log.
    [Arguments]    ${run_command}    ${cwd}    ${logfile}    ${markers}    ${timeout}=180s
    # Start the multi-app `dapr run` in the background under the alias "apps".
    Start Background Process    ${run_command}    ${logfile}    apps    cwd=${cwd}
    # FOR loop over the list; @{markers} expands the list variable into its items.
    FOR    ${marker}    IN    @{markers}
        Wait Until Log Contains    ${logfile}    ${marker}    ${timeout}
    END
    # `END` closes the FOR block. Once all markers are seen, shut the apps down.
    Stop Process With SIGINT    apps

Assert Redis Keys Contain
    # Run `redis-cli KEYS *` inside the Dapr Redis container and assert ${key} is listed.
    [Arguments]    ${key}
    Assert Command Output Contains    docker exec dapr_redis redis-cli KEYS '*'    ${key}

Assert Version Line Matches Minor
    # Assert ${output} contains a `${label}: X.Y.Z` line whose X.Y equals the MAJOR.MINOR
    # of ${pinned}, with ANY patch (and any pre-release suffix). Patch releases
    # (1.18.0 -> 1.18.4) therefore don't fail the suite, while a minor/major bump still
    # does - that's the drift worth reporting, since that's when the assignment's expected
    # output (and the pinned version in the track's versions.hcl, or in modules/dapr-sandbox/versions.hcl) genuinely needs revisiting.
    [Arguments]    ${output}    ${label}    ${pinned}
    # The pattern is assembled in Python (via Evaluate) because it must not contain a
    # literal backslash: Robot strips backslashes out of test data before the expression
    # is evaluated, so even r"\.\d+" arrives at Python as "..d+". Hence re.escape() for
    # the "label: MAJOR.MINOR" prefix (its backslashes are produced at runtime, safely),
    # then backslash-free classes: [.] for the literal dot, [0-9]+ for the patch, and a
    # trailing class allowing any pre-release/build suffix such as "-rc.1".
    ${pattern}=    Evaluate
    ...    re.escape($label + ": " + ".".join($pinned.split(".")[:2])) + "[.][0-9]+[-+.0-9A-Za-z]*"
    ...    modules=re
    # Should Match Regexp (BuiltIn) searches anywhere in the string, so the surrounding
    # lines of `dapr --version` output don't need to be part of the pattern.
    Should Match Regexp    ${output}    ${pattern}
    ...    msg=No "${label}: <MAJOR.MINOR of ${pinned}>.x" line in output:\n${output}

Wait Until App Responds
    # Readiness probe: curl the app's port until the connection succeeds. A running
    # HTTP server returns *some* response (even 404) => curl exits 0; a refused
    # connection => curl exits 7. This is language-agnostic (works for the .NET,
    # Python and Java apps) and avoids depending on exact framework log lines.
    [Arguments]    ${probe_url}    ${timeout}=120s
    Wait Until Keyword Succeeds    ${timeout}    2s
    ...    Run And Expect RC Zero    curl -s -o /dev/null ${probe_url}

Capture Command Output
    # Run a command to completion (rc 0 required) and return its stdout, stripped
    # of surrounding whitespace/newlines. Generic: used wherever a suite needs a command's
    # output as a value (for example an ID extracted by a curl+grep+sed pipeline).
    [Arguments]    ${command}    ${cwd}=${EMPTY}
    ${r}=    Run And Expect RC Zero    ${command}    ${cwd}
    ${out}=    Strip String    ${r.stdout}
    RETURN    ${out}

Wait Until Command Output Contains
    # Poll: retry running ${command} until its output contains ${text}.
    [Arguments]    ${command}    ${text}    ${timeout}=90s
    Wait Until Keyword Succeeds    ${timeout}    3s
    ...    Assert Command Output Contains    ${command}    ${text}
