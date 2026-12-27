#!/bin/bash

set -o errexit

CMD="/usr/bin/imapfilter"
# Keep each path in one array element so spaces and wildcards stay literal.
ARGS=()

if [[ -n $IMAPFILTER_CONFIG_DIR ]];then
    export IMAPFILTER_HOME=$IMAPFILTER_CONFIG_DIR
fi

if [[ -n $IMAPFILTER_CONFIG ]];then
    ARGS+=(-c "$IMAPFILTER_CONFIG")
fi

if [[ -n $IMAPFILTER_VERBOSE ]];then
    ARGS+=(-v)
fi

if [[ -n $IMAPFILTER_DEBUG_FILE ]];then
    ARGS+=(-d "$IMAPFILTER_DEBUG_FILE")
fi

if [[ -n $IMAPFILTER_DRY_RUN ]];then
    ARGS+=(-n)
fi

if [[ -n $IMAPFILTER_EXTRA_ARGS ]];then
    # Extra flags are whitespace-separated, not shell syntax. Use read -r
    # to split without expanding wildcards or treating backslashes as escapes.
    # Replace newlines with spaces because read stops at the first newline.
    read -r -a EXTRA_ARGS <<< "${IMAPFILTER_EXTRA_ARGS//$'\n'/ }"
    ARGS+=("${EXTRA_ARGS[@]}")
fi

if [[ -n $IMAPFILTER_LOG_DIR ]]; then
    # Open both logs before starting the timestamp filters or running the config.
    exec 4>>"${IMAPFILTER_LOG_DIR}/imapfilter-stdout.log" 5>>"${IMAPFILTER_LOG_DIR}/imapfilter-errors.log"
    echo "Redirecting stdout to ${IMAPFILTER_LOG_DIR}/imapfilter-stdout.log"
    echo "Redirecting stderr to ${IMAPFILTER_LOG_DIR}/imapfilter-errors.log"
fi

echo "Running: $CMD" "${ARGS[@]}"
if [[ -z $IMAPFILTER_LOG_DIR ]]; then
    exec "$CMD" "${ARGS[@]}"
fi

# Keep the timestamp filters alive until they have drained both streams.
exec 6> >(ts "%Y-%m-%d %H:%M:%S: " >&4)
stdout_pid=$!
exec 7> >(ts "%Y-%m-%d %H:%M:%S: " >&5 6>&-)
stderr_pid=$!
exec 4>&- 5>&-

# A signal can arrive between starting IMAPFilter and recording its PID.
filter_pid=
pending_signal=
forward_signal() {
    if [[ -z $filter_pid ]]; then
        pending_signal=$1
    else
        kill -s "$1" "$filter_pid" 2>/dev/null || :
    fi
}
trap 'forward_signal TERM' TERM
trap 'forward_signal INT' INT
trap 'forward_signal QUIT' QUIT
trap 'forward_signal HUP' HUP

# Bash ignores INT and QUIT for background jobs and redirects their stdin.
env --default-signal=INT,QUIT "$CMD" "${ARGS[@]}" <&0 >&6 2>&7 6>&- 7>&- &
filter_pid=$!
if [[ -n $pending_signal ]]; then
    forward_signal "$pending_signal"
fi
exec 6>&- 7>&-

# A trapped signal interrupts wait without setting the completed PID.
while true; do
    status=0
    wait -p finished "$filter_pid" || status=$?
    [[ -v finished ]] && break
done
trap '' TERM INT QUIT HUP
wait "$stdout_pid" "$stderr_pid" || :
exit "$status"
