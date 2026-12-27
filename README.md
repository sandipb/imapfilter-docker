# About

[![Main](https://github.com/sandipb/imapfilter-docker/actions/workflows/main.yml/badge.svg)](https://github.com/sandipb/imapfilter-docker/actions/workflows/main.yml) [![Docker Pulls](https://img.shields.io/docker/pulls/sandipb/imapfilter.svg)](https://hub.docker.com/r/sandipb/imapfilter/)

This image runs [imapfilter](https://github.com/lefcha/imapfilter), a tool for email filtering. It serves similar
purposes as [Sieve](http://sieve.info/), but no server-side support is required.

NOTE: Originally based on a fork of <https://github.com/eikendev/imapfilter-docker>

## Running the image

Create a directory to put your `imapfilter` config in. Since the configuration might have passwords, you should apply
appropriate permissions on it restricting it to a specific uid.

```shell-session
$ docker run  --rm --init  --user 1025:1025  --name=imapfilter \
              -v /etc/imapfilter:/config \
              -e IMAPFILTER_CONFIG=/config/config.lua \
              ghcr.io/sandipb/imapfilter
Running: /usr/bin/imapfilter -c /config/config.lua
...
```

The behavior of `imapfilter` can be customized by setting the following environment variables:

- `IMAPFILTER_CONFIG_DIR`: If this is provided and `IMAPFILTER_CONFIG` is not provided, then `imapfilter` will look for
  the config file `${IMAPFILTER_CONFIG_DIR}/.imapfilter/config.lua`. This will also set the environment variable
  `IMAPFILTER_HOME` to this value.
- `IMAPFILTER_CONFIG`: Path to the config file. Usually this is the minimum environment variable you need to set. Make
  sure this path is readable by the userid the docker runs with (default `2000:2000`). Spaces and wildcard characters
  in the path are treated literally.
- `IMAPFILTER_VERBOSE`: Adds `-v` parameter to `imapfilter` causing the imap protocol details to be dumped to stdout.
- `IMAPFILTER_DEBUG_FILE`: Path to a file where debug information will be dumped. Adds the `-d DEBUGFILE` parameter to
  `imapfilter` invocation. As with `IMAPFILTER_CONFIG`, spaces and wildcard characters are treated literally.
- `IMAPFILTER_DRY_RUN`: Run `imapfilter` in dry-run mode (parameter `-n`).
- `IMAPFILTER_LOG_DIR`: Path to a directory where the `imapfilter` process will write its stdout and stderr output.
  Specifically, in `${IMAPFILTER_LOG_DIR}/imapfilter-stdout.log` and `${IMAPFILTER_LOG_DIR}/imapfilter-errors.log`
  respectively. The directory must already exist. If either file cannot be opened for append, the entrypoint
  reports the path and reason on stderr and exits nonzero without running the config.
  File logging uses anonymous pipes, so no `tmpfs` mount is needed. The entrypoint waits for both timestamp
  filters to finish writing before returning IMAPFilter's exit status.
- `IMAPFILTER_EXTRA_ARGS`: Extra arguments separated by spaces, tabs or newlines (for example, `-v -n`). The entrypoint
  does not interpret shell syntax or expand wildcards. Quotes and backslashes are literal and cannot group words.
  Use `IMAPFILTER_CONFIG` or `IMAPFILTER_DEBUG_FILE` for paths containing spaces.

## Local development

See [CONTRIBUTING.md](CONTRIBUTING.md) for safe testing and pull request guidelines.

Build the image locally:

```shell-session
$ make build
```

The `Makefile` uses Docker by default. To use Podman or another compatible command:

```shell-session
$ make BUILD_CMD=podman build
```

The image uses `debian:trixie-slim` and installs `imapfilter`, `moreutils` (for `ts`), and CA certificates from Debian 13 repositories.

Run the container validation suite with `dgoss`:

```shell-session
$ make test
```

This requires `dgoss` to be installed locally and validates that the container contains the expected tooling, reports the version tracked in `IMAPFILTER_VERSION`, and can invoke `imapfilter` through the packaged entrypoint.

On macOS, `dgoss` needs a Linux `goss` binary because it copies `goss` into the test container and executes it there. The `Makefile` defaults to `/Users/sandipb/bin/goss-linux-arm64` on Apple Silicon. Override `DGOSS_GOSS_PATH` if your local setup uses a different location or architecture.

By default, `make test` validates the image for the local Docker host architecture. To exercise a specific Docker platform explicitly, pass `TEST_PLATFORM`, for example:

```shell-session
$ make test BUILD_EXTRA_ARGS="--platform linux/arm64" TEST_PLATFORM=linux/arm64
```

Run the local image against a config directory:

```shell-session
$ make run CONFIG_DIR=/etc/imapfilter
```

Local runs enable `IMAPFILTER_DRY_RUN=yes`, `IMAPFILTER_VERBOSE=yes`, and `IMAPFILTER_CONFIG_DIR=/config` by default.
To test log redirection, provide a host log directory:

```shell-session
$ make run CONFIG_DIR=/etc/imapfilter LOG_DIR=/tmp/imapfilter-logs
```

After changing the packaged `imapfilter` version, update the version file from the built image:

```shell-session
$ make update-version
```

Run `bash scripts/smoke.sh` after building to check the default user, writable volumes,
CA bundle and timestamped file logging with a network-isolated Lua config.

## Choosing an image tag

Starting with `v3.0.0`, Git releases version the container interface independently of
IMAPFilter. Docker Hub (`sandipb/imapfilter`) and GHCR (`ghcr.io/sandipb/imapfilter`)
use the same tags, without the Git tag's leading `v`:

- `3.0.0` selects a specific wrapper release. Pin the registry digest for an immutable deployment.
- `3.0`, `3` and `latest` follow the newest patch, major line and stable release respectively.
- `imapfilter-2.8.2` follows stable images containing that upstream version. The legacy
  `2.8.2` alias stops moving when the packaged version changes. Existing revision
  tags such as `2.8.2-2` stay available.

The amd64 image grew from about 16 MB compressed on Alpine to 44 MB on Debian.
To migrate, change only the image reference. Keep your existing user, mounts and
environment variables. Bind mounts still need host permissions for the selected UID.
Roll back by restoring the previous full tag or digest. Inspect the
`net.sandipb.imapfilter.version` image label to check the packaged version.

## Maintenance and releases

Install a private GitHub App only on this repository with Contents, Pull requests
and Issues read/write access. Store its client ID and full PEM private key as Actions
secrets `MAINTENANCE_APP_CLIENT_ID` and `MAINTENANCE_APP_PRIVATE_KEY`, respectively.
Both workflows request short-lived installation tokens so bot PRs trigger CI.
Verify that GitHub marks the release commit as **Verified** before merging.

Retain `DOCKERHUB_USERNAME` and
`DOCKERHUB_TOKEN` for publishing. Require the rehearsal and both image tests
on PRs. Check that bot PRs run them before merging. Use GitHub squash merges
to keep signed commits and linear history.

1. Review dependency PRs. Renovate proposes `fix:` updates for the pinned
   `trixie-slim` digest and groups GitHub Actions updates aged at least 30 days
   under `chore:`. Review Debian major upgrades separately.
2. Each Monday, **Refresh Debian packages** compares fresh amd64 and arm64
   inventories with the newest release marked `published.txt` after both registries
   pass pull checks. It opens or updates one `fix:`
   PR for package changes, including Debian-only revisions. Files in `packages/`
   record proposed changes, not an APT lockfile. Only upstream version changes
   require an `IMAPFILTER_VERSION` update. Checks start after the first v3 release.
3. Preserve conventional squash subjects: `fix:` for patches, `feat:` for new
   features, and `feat!:` for incompatible container changes. Docs-only and
   chore-only changes do not trigger releases. For the migration squash only,
   preserve the individual change paragraphs and the `Release-As: 3.0.0` footer.
4. Review the Release Please PR's version and changelog. Leave its title, branch,
   body and labels intact. Merge when ready. **Main** builds and tests each
   architecture at the release commit, attaches the tested images, inventories
   and checksums to the GitHub release, then publishes both registries.
   Verify the changelog matches the Git tag and both platform pulls pass.

### Recovering a failed publication

If the build or archive failed, rerun **failed jobs** in the original Actions run.
Once the release has both images, both inventories, `IMAPFILTER_VERSION` and
`SHA256SUMS`, retry either registry failure from the same assets:

```sh
gh workflow run main.yml --ref main -f tag=v3.0.0
```

This retries both registries without rebuilding or creating a release. Each registry's
newer release tags protect its floating aliases. Do not delete version tags.
To rehearse locally without publishing, run `bash tests/refresh.sh` and
`bash tests/publish.sh` on Linux with Git, jq, Python 3 and Skopeo installed.

## imapfilter resources

These are some resources I found useful for writing imapfilter rules:
- imapfilter configuration man page: <https://linux.die.net/man/5/imapfilter_config>
- Official imapfilter sample recipes: <https://github.com/lefcha/imapfilter/tree/master/samples>
- <https://moiristo.wordpress.com/2008/11/18/sorting-imap-mail-with-imapfilter/>
- <https://www.npcglib.org/~stathis/blog/2012/07/09/linux-task-sorting-mail-with-imapfilter/>
- <https://raymii.org/s/blog/Filtering_IMAP_mail_with_imapfilter.html>
- <https://ineed.coffee/Old+Posts/Imapfilter+for+remote+rules+to+an+IMAP>
