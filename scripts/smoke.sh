#!/bin/bash
set -o errexit -o nounset -o pipefail

docker run --rm --network none --entrypoint bash local/imapfilter -ec '
    [[ $(id -u):$(id -g) == 2000:2000 ]]
    [[ -s /etc/ssl/certs/ca-certificates.crt ]]
    printf "%s\n" "print(12345)" "io.stderr:write(\"67890\n\")" >/config/smoke.lua
    export IMAPFILTER_DRY_RUN=yes IMAPFILTER_CONFIG=/config/smoke.lua
    export IMAPFILTER_LOG_DIR="/logs/with spaces"
    mkdir "$IMAPFILTER_LOG_DIR"
    check_logs() {
        timestamp="^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}: +"
        grep -Eq "${timestamp}$1$" "$IMAPFILTER_LOG_DIR/imapfilter-stdout.log"
        grep -Eq "${timestamp}$2$" "$IMAPFILTER_LOG_DIR/imapfilter-errors.log"
    }
    /entrypoint.sh
    check_logs 12345 67890

    # Repeat on the same filesystem, with distinct final lines and a nonzero exit.
    printf "%s\n" "print(11111)" "io.stderr:write(22222)" "os.exit(23)" > /config/smoke.lua
    status=0
    /entrypoint.sh || status=$?
    [[ $status == 23 ]]
    check_logs 11111 22222
    check_logs 12345 67890
    # Send TERM only to the wrapper. The bounded loop prevents a hung test.
    printf "%s\n" "print(33333)" "io.stdout:flush()" \
        "local stop = os.time() + 10; while os.time() < stop do end" > /config/smoke.lua
    /entrypoint.sh &
    pid=$!
    for i in {1..100}; do
        if grep -q 33333 "$IMAPFILTER_LOG_DIR/imapfilter-stdout.log"; then break; fi
        sleep 0.05
    done
    kill -TERM "$pid"
    status=0
    wait "$pid" || status=$?
    [[ $status == 1 ]]
    grep -q "killed by signal 15" "$IMAPFILTER_LOG_DIR/imapfilter-errors.log"

    pipes=$(find /tmp -type p)
    if [[ -n $pipes ]]; then
        echo "File logging left named pipes in /tmp: $pipes" >&2
        exit 1
    fi
' | grep -F -- "-c /config/smoke.lua -n"
