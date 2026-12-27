#!/bin/bash
set -o errexit
set -o nounset
set -o pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "$root/.refresh-test.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
export RUNNER_TEMP=$work PATH="$work:$PATH" GITHUB_REPOSITORY=test/offline GITHUB_REPOSITORY_OWNER=test RELEASE_TAG=v3.0.0
mkdir released main proposed
printf '2.8.2\n' > IMAPFILTER_VERSION
cp IMAPFILTER_VERSION main/
for arch in amd64 arm64; do
    printf 'imapfilter\t1:2.8.2-1\nlib:%s\t4\n' "$arch" > "released/packages-$arch.txt"
done
cat > docker <<'SH'
#!/bin/bash
set -o errexit -o nounset
case "$*" in
    'buildx build --platform linux/'*' --pull --no-cache --load '*) exit 0 ;;
    *'linux/amd64 '*) arch=amd64 ;;
    *'linux/arm64 '*) arch=arm64 ;;
    *) exit 1 ;;
esac
if [[ $* == *'--entrypoint dpkg-query '* ]]; then
    printf 'lib:%s\t4\nimapfilter\t1:2.8.2-%s\n' "$arch" "${REVISION:-1}"
else
    echo "IMAPFilter ${VERSION:-2.8.2}" >&2
fi
SH
cat > git <<'SH'
#!/bin/bash
set -o errexit -o nounset
case "$1" in
    hash-object) command -p git hash-object "$2" ;;
    rev-parse)
        if [[ $2 != --verify ]]; then echo "$2"; exit 0; fi
        dir=main
        if [[ $4 != HEAD:* ]]; then dir=proposed; fi
        command -p git hash-object "$dir/${4#*:}" 2>/dev/null ;;
    show-ref) exit 1 ;;
    *) exit 1 ;;
esac
SH
cat > gh <<'SH'
#!/bin/bash
set -o errexit -o nounset
echo "$*" >> calls
case "$2" in
    -X) echo "${PR:-}" ;;
    graphql) cat > request.json ;;
    repos/test/offline/git/refs|repos/test/offline/pulls) ;;
    *) exit 1 ;;
esac
SH
chmod +x docker git gh
refresh() {
    : > calls
    "$root/scripts/refresh-inventories.sh"
    "$root/scripts/refresh-pr.sh"
}
refresh
[[ $(wc -l < calls) == 1 ]]
PR=5 refresh
grep -q 'PATCH repos/test/offline/pulls/5 -f state=closed' calls
REVISION=2 refresh
jq -e '.variables.input | (.message.headline | startswith("fix: ")) and
    (.fileChanges.additions | map(.path) == ["packages/packages-amd64.txt", "packages/packages-arm64.txt"])' request.json
grep -q '^api repos/test/offline/pulls ' calls
cp -R packages IMAPFILTER_VERSION proposed/
PR=5 REVISION=2 refresh
[[ $(wc -l < calls) == 1 ]]
PR=5 REVISION=2 VERSION=2.8.3 refresh
jq -e '.variables.input | (.expectedHeadOid != "HEAD") and
    (.fileChanges.additions | length == 1 and .[0].path == "IMAPFILTER_VERSION" and (.[0].contents | @base64d) == "2.8.3\n")' request.json
[[ $(wc -l < calls) == 2 ]]
cp -R packages IMAPFILTER_VERSION main/
REVISION=2 VERSION=2.8.3 refresh
[[ $(wc -l < calls) == 1 ]]
