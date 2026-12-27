#!/bin/bash
set -o errexit
set -o nounset
set -o pipefail

mkdir -p packages
for arch in amd64 arm64; do
    image="local/imapfilter:$arch"
    docker buildx build --platform "linux/$arch" --pull --no-cache --load -t "$image" .
    run=(docker run --rm --platform "linux/$arch" --network none)
    inventory="packages-$arch.txt"
    # shellcheck disable=SC2016 # dpkg-query expands these fields.
    "${run[@]}" --entrypoint dpkg-query "$image" -W -f='${binary:Package}\t${Version}\n' \
        | LC_ALL=C sort > "$RUNNER_TEMP/$inventory"
    if ! cmp -s "$RUNNER_TEMP/released/$inventory" "$RUNNER_TEMP/$inventory"; then
        cp "$RUNNER_TEMP/$inventory" "packages/$inventory"
    fi

    version=$("${run[@]}" --entrypoint imapfilter "$image" -V 2>&1 | awk '/^IMAPFilter / {print $2}')
    if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ || $version != "${upstream:-$version}" ]]; then
        echo "Invalid or inconsistent IMAPFilter version on $arch: $version" >&2
        exit 1
    fi
    upstream=$version
done

if [[ $upstream != "$(cat IMAPFILTER_VERSION)" ]]; then
    printf '%s\n' "$upstream" > IMAPFILTER_VERSION
fi
