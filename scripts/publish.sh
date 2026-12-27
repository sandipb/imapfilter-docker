#!/bin/bash
set -o errexit
set -o nounset
set -o pipefail

number='(0|[1-9][0-9]*)'
semver="$number\.$number\.$number"
if [[ $# != 1 || ! $1 =~ ^v$semver$ ]]; then
    echo "Usage: $0 vMAJOR.MINOR.PATCH" >&2
    exit 1
fi
version=${1#v}
minor=${version%.*}
major=${minor%.*}

work=$(mktemp -d "$PWD/.publish.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
export TMPDIR=$work
assets=(IMAPFILTER_VERSION image-{amd64,arm64}.tar.gz packages-{amd64,arm64}.txt)
patterns=()
for asset in "${assets[@]}" SHA256SUMS; do
    patterns+=(--pattern "$asset")
done
gh release view "$1" --repo "${GH_REPO:?}" --json isDraft,isPrerelease |
    jq -e '.isDraft == false and .isPrerelease == false' >/dev/null
gh release download "$1" --repo "${GH_REPO:?}" "${patterns[@]}"
# Require coverage of every asset before interpreting any release content.
printf '%s\n' "${assets[@]}" | sort > expected
awk '{print substr($0,67)}' SHA256SUMS | sort | diff -u expected -
sha256sum --check --strict SHA256SUMS
upstream=$(<IMAPFILTER_VERSION)
[[ $upstream =~ ^$semver$ ]] || { echo 'Invalid IMAPFILTER_VERSION' >&2; exit 1; }

for arch in amd64 arm64; do
    skopeo copy "docker-archive:image-$arch.tar.gz:local/imapfilter:$arch" "oci:images:$arch"
    skopeo inspect --config "oci:images:$arch" |
        jq -e --arg arch "$arch" '.os == "linux" and .architecture == $arch' >/dev/null
done

# The layout's index names local references. Store the portable multi-platform
# index as a blob, then point a single local reference at it for copy --all.
jq '{schemaVersion: 2, mediaType: "application/vnd.oci.image.index.v1+json",
     manifests: [.manifests[] | .platform = {os: "linux", architecture: .annotations["org.opencontainers.image.ref.name"]} | del(.annotations)]}
    | .manifests |= sort_by(.platform.architecture)
    | if [.manifests[].platform.architecture] == ["amd64", "arm64"] then . else error("Unexpected platforms") end' \
    images/index.json > manifest.json
digest=$(sha256sum manifest.json | cut -d' ' -f1)
jq --arg digest "sha256:$digest" --argjson size "$(wc -c < manifest.json)" \
    '{schemaVersion: 2, manifests: [{mediaType, digest: $digest, size: $size,
      annotations: {"org.opencontainers.image.ref.name": "release"}}]}' manifest.json > images/index.json
mv manifest.json "images/blobs/sha256/$digest"

# Compare each floating tag against its own line, independently per registry.
# A failed lookup must abort, not masquerade as an empty repository.
newest() {
    awk -v prefix="$1" 'index($0, prefix) == 1 { result = $0 } END { print result }' versions
}

for registry in docker.io ghcr.io; do
    repo="docker://$registry/sandipb/imapfilter"
    skopeo list-tags "$repo" |
        jq -r --arg current "$version" --arg stable "^$semver$" \
            '$current, (.Tags[] | select(test($stable)))' | sort -V > versions
    [[ -s versions ]] || { echo "No tag response from $repo" >&2; exit 1; }
    tags=("$version")
    if [[ $(newest "$minor.") == "$version" ]]; then
        tags+=("$minor")
    fi
    if [[ $(newest "$major.") == "$version" ]]; then
        tags+=("$major")
    fi
    if [[ $(newest '') == "$version" ]]; then
        tags+=(latest "imapfilter-$upstream")
        if [[ $upstream == 2.8.2 ]]; then
            tags+=(2.8.2)
        fi
    fi
    for tag in "${tags[@]}"; do
        echo "Publishing $repo:$tag"
        skopeo copy --all --preserve-digests oci:images:release "$repo:$tag"
    done
done
