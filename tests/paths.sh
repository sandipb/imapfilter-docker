#!/bin/bash
set -o errexit -o nounset -o pipefail

docker run --rm --network none --entrypoint bash "${1:-local/imapfilter}" -eo pipefail -c '
    export IMAPFILTER_DRY_RUN=yes
    export IMAPFILTER_CONFIG="/config/my filter[1].lua"
    export IMAPFILTER_DEBUG_FILE="/logs/debug file[1].log"
    # Matching filenames would catch accidental pathname expansion.
    touch "/config/my filter1.lua" "/logs/debug file1.log"
    echo "print(12345)" >"$IMAPFILTER_CONFIG"
    /entrypoint.sh | grep -Fx 12345
    [[ -f $IMAPFILTER_DEBUG_FILE ]]

    unset IMAPFILTER_DEBUG_FILE
    touch /logs/match1.log
    export IMAPFILTER_EXTRA_ARGS="-v -d /logs/match[1].log"
    /entrypoint.sh
    [[ -f "/logs/match[1].log" ]]

    export IMAPFILTER_EXTRA_ARGS="-v -d /logs/\$(whoami).log"
    /entrypoint.sh
    [[ -f "/logs/\$(whoami).log" ]]
'
