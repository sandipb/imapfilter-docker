# Contributing to imapfilter-docker

**Contents:** [Build and smoke test](#test-without-a-mailbox) ·
[Container tests](#run-the-container-tests) · [Local config](#try-a-local-lua-config) ·
[Pull requests](#open-a-pull-request) · [Squash messages](#review-the-squash-message)

## Test without a mailbox

Mounted configs can contain passwords. Never commit real configs, credentials,
logs or mailbox data. Use checkout and mount paths without whitespace:
the Makefile passes these paths to the shell without quoting them.

After changing the Dockerfile or entrypoint, build the image and run the smoke
test. It checks the default user, writable volumes, CA bundle and timestamped
logging with a disposable Lua config, `IMAPFILTER_DRY_RUN=yes` and `--network none`.

```sh
make build
bash scripts/smoke.sh
```

The Makefile uses Docker by default. To build with Podman, run
`make BUILD_CMD=podman build`. The test scripts use Docker.

### Run the container tests

Install `dgoss` and a Linux `goss` binary matching the container architecture.
On Apple Silicon the Makefile defaults to `/Users/sandipb/bin/goss-linux-arm64`.
Set `DGOSS_GOSS_PATH` to your binary's path if it differs.

```sh
make test
bash tests/paths.sh
bash tests/log-startup.sh
bash tests/log-exit.sh
```

`make test` rebuilds the image and runs `dgoss` to check installed tools,
the version in `IMAPFILTER_VERSION` and the packaged entrypoint.
By default, `make test` uses the Docker host architecture. To test another platform
with native support or emulation, specify it for both the build and the test:

```sh
make test BUILD_EXTRA_ARGS="--platform linux/arm64" TEST_PLATFORM=linux/arm64
```

### Try a local Lua config

For a manual test, put a disposable `config.lua` in `./config` and make sure
UID 2000 can read it. For the logging test, create `./logs` and grant UID 2000
write access. Run these commands from an interactive terminal:

```sh
make run CONFIG_DIR="$PWD/config" EXTRA_DOCKER_PARAMS="--network none"
make run CONFIG_DIR="$PWD/config" LOG_DIR="$PWD/logs" EXTRA_DOCKER_PARAMS="--network none"
```

Both runs enable dry-run and verbose mode and set `IMAPFILTER_CONFIG_DIR=/config`.
Keep networking disabled even in dry-run mode because the config runs Lua code.

Document behavior changes in [README.md](README.md). Prefix new container
settings with `IMAPFILTER_`. If the packaged IMAPFilter version changes,
build with Docker, run `make update-version` and check the resulting
`IMAPFILTER_VERSION`. This target always calls Docker, even if you set
`BUILD_CMD`. Do not change the file for an image release alone.

## Open a pull request

Sign your commits and open a PR instead of pushing directly to `main`.
Describe what changed, how you tested it and any checks you couldn't run.

Prefer one commit per PR. Amend your own commit when practical. Before
rewriting a published branch, check for others’ work and use
`git push --force-with-lease`.

## Review the squash message

Release Please builds the changelog from squash messages on `main`. Leave
`CHANGELOG.md` to the bot. Give each distinct change its own Conventional
Commit header. To explain a change, leave a blank line after its header and
write the body before the next header. For example, this is one squash message:

```text
fix: stop before filtering if either log cannot be opened

A scheduled run could report success even when logging failed. Open
both files before running the Lua config so no rules run without logs.

fix: flush both logs before the container exits

Short runs could lose their final messages. Wait for both timestamp
filters to finish, then return IMAPFilter's exit status.

Verified both streams after a dry run that exited with status 23.

Fixes #15
Fixes #17
```

Only the two `fix:` headers become release entries. Write each so readers can
understand the change without the body. For compatible changes that need more
explanation, link to the relevant documentation in the header.

For incompatible changes, use a `BREAKING CHANGE:` footer to tell users what
must change. Release Please includes it in the notes and bumps the major version.

For example, if a future release drops the legacy `2.8.2` alias, explain how
to keep tracking the same upstream version:

```text
feat!: remove the 2.8.2 image alias

BREAKING CHANGE: Replace the `2.8.2` tag with `imapfilter-2.8.2`.
```

Preserve issue references and release footers when amending or squashing.
See [Release versioning](MAINTAINERS.md#release-versioning) for version rules.
