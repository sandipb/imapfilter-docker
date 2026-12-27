#!/bin/bash
set -o errexit -o nounset -o pipefail

workdir=$(mktemp -d)
trap 'rm -rf -- "$workdir"' EXIT
cat >"$workdir/exit.lua" <<'LUA'
print("final stdout")
io.stderr:write("final stderr")
os.exit(23)
LUA

status=0
docker run --init --rm --network none --user "$(id -u):$(id -g)" \
    -v "$workdir:/config" -e IMAPFILTER_CONFIG=/config/exit.lua \
    -e IMAPFILTER_DRY_RUN=yes -e IMAPFILTER_LOG_DIR=/config \
    "${1:-local/imapfilter}" || status=$?
if [[ $status != 23 ]]; then
    echo "Expected container exit status 23, got $status" >&2
    exit 1
fi

# Check the files only after Docker has stopped the container.
timestamp='^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}: +'
failed=0
check_log() {
    if ! grep -Eq "${timestamp}final $1$" "$workdir/$2"; then
        echo "Missing timestamped final $1 in $2" >&2
        failed=1
    fi
}
check_log stdout imapfilter-stdout.log
check_log stderr imapfilter-errors.log
exit "$failed"
