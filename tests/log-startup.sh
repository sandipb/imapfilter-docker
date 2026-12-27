#!/bin/bash
set -o errexit -o nounset -o pipefail

docker run --rm --network none --entrypoint bash "${1:-local/imapfilter}" -ec '
    [[ $(id -u) == 2000 ]]
    export IMAPFILTER_DRY_RUN=yes IMAPFILTER_CONFIG=/config/marker.lua
    printf "%s\n" "assert(io.open(\"/tmp/config-ran\", \"w\")):close()" >"$IMAPFILTER_CONFIG"

    # Prove the marker config works before checking that startup failures skip it.
    /entrypoint.sh
    rm /tmp/config-ran

    expect_log_failure() {
        if IMAPFILTER_LOG_DIR="$1" /entrypoint.sh 2>/tmp/startup-error; then
            echo "Unexpected startup success for $1" >&2
            exit 1
        fi
        [[ ! -e /tmp/config-ran ]]
        grep -F -- "$1/$2: $3" /tmp/startup-error
    }

    mkdir /logs/readonly /logs/partial
    chmod 555 /logs/readonly
    touch /logs/partial/imapfilter-errors.log
    chmod 444 /logs/partial/imapfilter-errors.log

    expect_log_failure /logs/missing imapfilter-stdout.log "No such file or directory"
    expect_log_failure /logs/readonly imapfilter-stdout.log "Permission denied"
    expect_log_failure /logs/partial imapfilter-errors.log "Permission denied"
'
