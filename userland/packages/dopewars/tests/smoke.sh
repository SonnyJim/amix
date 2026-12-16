#!/bin/sh

DOPEWARS=${DOPEWARS:-/opt/amix/bin/dopewars}
SMOKE_PORT=${SMOKE_PORT:-17902}
TMP=${TMPDIR:-/tmp}/dopewars-smoke.$$

PIDFILE=$TMP/dopewars.pid
SERVER_LOG=$TMP/server.log
OUTPUT=$TMP/output
SERVER_INPUT=$TMP/server.in

FAILURES=0
SERVER_JOB=

pass() {
    echo "PASS: $1"
}

fail() {
    echo "FAIL: $1"
    FAILURES=`expr "$FAILURES" + 1`
}

has() {
    grep "$1" "$2" >/dev/null 2>&1
}

cleanup() {
    if [ -f "$PIDFILE" ]; then
        pid=`cat "$PIDFILE" 2>/dev/null`
        case "$pid" in
            ''|*[!0-9]*) ;;
            *)
                kill -TERM "$pid" 2>/dev/null
                sleep 1
                kill -KILL "$pid" 2>/dev/null
                ;;
        esac
    fi

    if [ -n "$SERVER_JOB" ]; then
        kill -TERM "$SERVER_JOB" 2>/dev/null
        sleep 1
        kill -KILL "$SERVER_JOB" 2>/dev/null
        wait "$SERVER_JOB" 2>/dev/null
    fi

    rm -rf "$TMP"
}

if [ ! -x "$DOPEWARS" ]; then
    echo "Cannot execute dopewars binary: $DOPEWARS"
    exit 1
fi

if mkdir "$TMP"; then
    :
else
    echo "Cannot create temporary directory: $TMP"
    exit 1
fi

trap cleanup 0
trap 'exit 1' 1 2 15

echo "dopewars smoke tests"
echo "Binary: $DOPEWARS"
echo

# Version
if "$DOPEWARS" -v >"$OUTPUT" 2>&1; then
    if has 'dopewars version 1.4.8' "$OUTPUT"; then
        pass "version output"
    else
        fail "version output missing expected version"
        cat "$OUTPUT"
    fi
else
    fail "version command returned failure"
    cat "$OUTPUT"
fi

# Help
if "$DOPEWARS" -h >"$OUTPUT" 2>&1; then
    if has 'Usage: dopewars' "$OUTPUT" &&
       has 'same as -s' "$OUTPUT"; then
        pass "help output"
    else
        fail "help output missing expected text"
        cat "$OUTPUT"
    fi
else
    fail "help command returned failure"
    cat "$OUTPUT"
fi

# Invalid option
"$DOPEWARS" -Z >"$OUTPUT" 2>&1
if has 'illegal option' "$OUTPUT"; then
    pass "invalid option rejected with diagnostic"
else
    fail "invalid option diagnostic missing"
    cat "$OUTPUT"
fi

# Server PID file and programmatic shutdown.
# A regular input file avoids FIFO open/EOF behaviour on the AMIX shell.
: >"$SERVER_INPUT"

"$DOPEWARS" -s -p "$SMOKE_PORT" -r "$PIDFILE" \
    <"$SERVER_INPUT" >"$SERVER_LOG" 2>&1 &
SERVER_JOB=$!

pid=
i=0
while [ "$i" -lt 10 ]; do
    if [ -s "$PIDFILE" ]; then
        pid=`cat "$PIDFILE" 2>/dev/null`
        case "$pid" in
            ''|*[!0-9]*) pid= ;;
            *) break ;;
        esac
    fi

    if kill -0 "$SERVER_JOB" 2>/dev/null; then
        :
    else
        break
    fi

    sleep 1
    i=`expr "$i" + 1`
done

case "$pid" in
    ''|*[!0-9]*)
        fail "server did not create a valid PID file"
        cat "$SERVER_LOG"
        ;;
    *)
        if kill -0 "$pid" 2>/dev/null; then
            pass "server started and wrote PID $pid"

            if kill -TERM "$pid"; then
                i=0
                while [ -f "$PIDFILE" ] && [ "$i" -lt 10 ]; do
                    sleep 1
                    i=`expr "$i" + 1`
                done

                if [ -f "$PIDFILE" ]; then
                    fail "server did not remove PID file after SIGTERM"
                    cat "$SERVER_LOG"
                    kill -KILL "$pid" 2>/dev/null
                else
                    pass "server terminated and removed PID file"
                fi

                wait "$SERVER_JOB" 2>/dev/null
                SERVER_JOB=
            else
                fail "could not send SIGTERM to server PID $pid"
                cat "$SERVER_LOG"
            fi
        else
            fail "PID file refers to a process that is not running"
            cat "$SERVER_LOG"
        fi
        ;;
esac

echo
if [ "$FAILURES" -eq 0 ]; then
    echo "All smoke tests passed."
    exit 0
fi

echo "$FAILURES smoke test(s) failed."
exit 1
