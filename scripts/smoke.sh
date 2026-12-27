#!/bin/bash
set -o errexit -o nounset -o pipefail

# Keep the container alive until both timestamp filters have flushed.
docker run --rm --network none --entrypoint bash local/imapfilter -ec '
    [[ $(id -u):$(id -g) == 2000:2000 ]]
    [[ -s /etc/ssl/certs/ca-certificates.crt ]]
    printf "%s\n" "print(12345)" "io.stderr:write(67890)" >/config/smoke.lua
    export IMAPFILTER_DRY_RUN=yes IMAPFILTER_CONFIG=/config/smoke.lua
    export IMAPFILTER_LOG_DIR="/logs/with spaces"
    mkdir "$IMAPFILTER_LOG_DIR"
    /entrypoint.sh
    timestamp="^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}: +"
    for i in {1..50}; do
        if grep -Eq "${timestamp}12345$" "$IMAPFILTER_LOG_DIR/imapfilter-stdout.log" &&
           grep -Eq "${timestamp}67890$" "$IMAPFILTER_LOG_DIR/imapfilter-errors.log"; then exit 0; fi
        sleep 0.1
    done
    exit 1
' | grep -F -- "-c /config/smoke.lua -n"
