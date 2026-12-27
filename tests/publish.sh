#!/bin/bash
set -o errexit
set -o nounset
set -o pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
export REAL_SKOPEO
REAL_SKOPEO=$(command -v skopeo)
work=$(mktemp -d "$root/.publish-test.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
export PATH="$work:$PATH" HOME=$work XDG_DATA_HOME=$work TMPDIR=$work GH_REPO=test/offline
mkdir assets
# Minimal Docker save archives, including one real tar layer per architecture.
python3 - <<'PY'
import hashlib, io, json, tarfile

def add(archive, name, data):
    info = tarfile.TarInfo(name)
    info.size = len(data)
    archive.addfile(info, io.BytesIO(data))

for arch in ('amd64', 'arm64'):
    layer = io.BytesIO()
    with tarfile.open(fileobj=layer, mode='w') as tar:
        add(tar, 'platform', arch.encode())
    digest = hashlib.sha256(layer.getvalue()).hexdigest()
    config = {'os': 'linux', 'architecture': arch, 'config': {},
              'rootfs': {'type': 'layers', 'diff_ids': ['sha256:' + digest]}}
    manifest = [{'Config': 'config.json', 'Layers': ['layer.tar'],
                 'RepoTags': ['local/imapfilter:' + arch]}]
    with tarfile.open('assets/image-' + arch + '.tar.gz', 'w:gz') as tar:
        add(tar, 'layer.tar', layer.getvalue())
        add(tar, 'config.json', json.dumps(config).encode())
        add(tar, 'manifest.json', json.dumps(manifest).encode())
PY
printf '2.8.2\n' > assets/IMAPFILTER_VERSION
touch assets/packages-{amd64,arm64}.txt
checksums() { (cd assets && sha256sum IMAPFILTER_VERSION image-* packages-* > SHA256SUMS); }
checksums
cat > gh <<'SH'
#!/bin/bash
set -o errexit -o nounset
if [[ $2 == view ]]; then
    printf '{"isDraft":false,"isPrerelease":%s}\n' "${PRERELEASE:-false}"
    exit 0
fi
[[ $1 == release && $2 == download && $3 == "$VERSION" && $4 == --repo && $5 == test/offline ]]
shift 5
while (( $# )); do
    [[ $1 == --pattern ]]
    cp "$HOME/assets/$2" .
    shift 2
done
SH
cat > skopeo <<'SH'
#!/bin/bash
set -o errexit -o nounset
case "$1" in
    list-tags)
        [[ ${FAIL_LIST:-} != yes ]]
        cat "$HOME/${2#docker://}".json ;;
    copy)
        if [[ ${!#} == docker://* ]]; then
            [[ $2 == --all && $3 == --preserve-digests && $4 == oci:images:release ]]
            echo "${5#docker://}" >> "$HOME/pushes"
            [[ $5 != "${FAIL_PUSH:-}" ]]
            set -- "$1" "$2" "$3" "$4" "oci:$HOME/output:release"
        else
            [[ $2 == docker-archive:* && $3 == oci:* ]]
        fi ;;
    inspect) [[ $3 == oci:* ]] ;;
    *) exit 1 ;;
esac
if [[ $1 != list-tags ]]; then
    exec "$REAL_SKOPEO" --insecure-policy "$@"
fi
SH
chmod +x gh skopeo
export VERSION=v3.1.2
publish() { : > pushes; "$root/scripts/publish.sh" "$VERSION" > log 2>&1; }
reject() { if publish || [[ -s pushes ]]; then cat log pushes; exit 1; fi; }
registry() {
    mkdir -p "$1/sandipb"
    jq -n --args '{Tags: $ARGS.positional}' "${@:2}" > "$1/sandipb/imapfilter.json"
}
expect() { printf "$1/sandipb/imapfilter:%s\n" "${@:2}"; }
for host in docker.io ghcr.io; do registry "$host" 2.8.2 2.8.2-2 latest; done
VERSION=v3.0.0 publish
{ for host in docker.io ghcr.io; do expect "$host" 3.0.0 3.0 3 latest imapfilter-2.8.2 2.8.2; done; } | diff -u - pushes
registry docker.io 2.8.2 2.8.2-2 3.1 3.1.1 latest
registry ghcr.io 3.1.2
VERSION=v3.01.2 reject
PRERELEASE=true reject
FAIL_LIST=yes reject
sed -i '/image-amd64/d' assets/SHA256SUMS
reject
checksums
echo 2.9.0 > assets/IMAPFILTER_VERSION
reject
echo 2.8.2 > assets/IMAPFILTER_VERSION
mv assets/image-arm64.tar.gz original.tar.gz
cp assets/image-amd64.tar.gz assets/image-arm64.tar.gz
checksums
reject
mv original.tar.gz assets/image-arm64.tar.gz
checksums
if FAIL_PUSH=docker://ghcr.io/sandipb/imapfilter:latest publish; then exit 1; fi
grep -qx 'ghcr.io/sandipb/imapfilter:latest' pushes
publish || { cat log; exit 1; }
{ for host in docker.io ghcr.io; do expect "$host" 3.1.2 3.1 3 latest imapfilter-2.8.2 2.8.2; done; } | diff -u - pushes
"$REAL_SKOPEO" inspect --raw oci:output:release | jq -e '[.manifests[].platform] == [
    {os:"linux",architecture:"amd64"}, {os:"linux",architecture:"arm64"}]'
for arch in amd64 arm64; do
    tar -xOzf "assets/image-$arch.tar.gz" config.json | jq '.rootfs.diff_ids' > expected
    "$REAL_SKOPEO" --override-arch "$arch" inspect --config oci:output:release |
        jq '.rootfs.diff_ids' | diff -u expected -
done
registry docker.io 3.1.10
registry ghcr.io 3.10.0
publish
{ expect docker.io 3.1.2; expect ghcr.io 3.1.2 3.1; } | diff -u - pushes
registry docker.io 4.0.0
registry ghcr.io 3.1.1
echo 2.9.0 > assets/IMAPFILTER_VERSION
checksums
publish
{ expect docker.io 3.1.2 3.1 3; expect ghcr.io 3.1.2 3.1 3 latest imapfilter-2.9.0; } | diff -u - pushes
echo 'Offline publish rehearsal passed'
