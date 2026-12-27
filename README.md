# IMAPFilter for Docker

[![Main](https://github.com/sandipb/imapfilter-docker/actions/workflows/main.yml/badge.svg)](https://github.com/sandipb/imapfilter-docker/actions/workflows/main.yml) [![Docker Pulls](https://img.shields.io/docker/pulls/sandipb/imapfilter.svg)](https://hub.docker.com/r/sandipb/imapfilter/)

Run [IMAPFilter](https://github.com/lefcha/imapfilter) against an IMAP mailbox
using your own Lua rules. Unlike [Sieve](https://www.rfc-editor.org/rfc/rfc5228), it requires no
server-side filtering support. The container exits when your script finishes.
For periodic filtering, schedule the same command with cron or another scheduler.

**Contents:** [Run the image](#run-the-image) · [Configuration](#configuration) ·
[Persistent logs](#persistent-logs) · [Image tags](#image-tags) ·
[Lua resources](#lua-resources) · [Project links](#project-links)

## Run the image

Put your rules in `/etc/imapfilter/config.lua` on the host. Start with a dry run:

```sh
docker run --rm --init \
  -v /etc/imapfilter:/config \
  -e IMAPFILTER_CONFIG=/config/config.lua \
  -e IMAPFILTER_DRY_RUN=yes \
  ghcr.io/sandipb/imapfilter:3
```

Dry-run mode (`-n`) skips IMAPFilter operations that would change your mailbox.
It still runs your Lua code and can read mail. IMAPFilter reports simulated
actions as if they succeeded. To apply your rules, remove the entire
`IMAPFILTER_DRY_RUN` line. Setting it to `no` still enables dry-run mode.

The image runs as UID/GID `2000:2000`. Restrict access to configs containing
passwords. If your files belong to another user, add `--user 1025:1025` before
the image name, substituting the host UID and GID that have access.

## Configuration

Use paths inside the container. The entrypoint treats spaces and wildcard
characters in config, debug and log paths literally.

| Variable | Effect |
| --- | --- |
| `IMAPFILTER_CONFIG` | Select a Lua file with `-c`. This overrides the default config lookup. |
| `IMAPFILTER_CONFIG_DIR` | Set `IMAPFILTER_HOME`. With `/config`, IMAPFilter looks for `/config/config.lua`. With neither config variable set, it looks for `/config/.imapfilter/config.lua`. |
| `IMAPFILTER_DRY_RUN` | Any nonempty value enables dry-run mode (`-n`). |
| `IMAPFILTER_VERBOSE` | Any nonempty value prints brief details of IMAP communication to stdout (`-v`). |
| `IMAPFILTER_DEBUG_FILE` | Log full IMAP exchanges to this file (`-d`). Protect it like your mail. |
| `IMAPFILTER_LOG_DIR` | Append timestamped stdout and stderr to separate files. See [Persistent logs](#persistent-logs). |
| `IMAPFILTER_EXTRA_ARGS` | Pass extra flags such as `-v -n`. Spaces, tabs and newlines separate arguments. Quotes and backslashes are literal. |

The entrypoint does not evaluate shell syntax or expand wildcards in extra
arguments. Use the dedicated path variables for filenames containing spaces.

## Persistent logs

By default, output goes to the container's stdout and stderr. To keep logs after
`--rm` removes the container, create a host directory writable by the container
user and mount it at `/logs`:

```sh
docker run --rm --init \
  -v /etc/imapfilter:/config \
  -v /var/log/imapfilter:/logs \
  -e IMAPFILTER_CONFIG=/config/config.lua \
  -e IMAPFILTER_DRY_RUN=yes \
  -e IMAPFILTER_LOG_DIR=/logs \
  ghcr.io/sandipb/imapfilter:3
```

Look in `/var/log/imapfilter` on the host for `imapfilter-stdout.log` and
`imapfilter-errors.log`. The entrypoint waits for both streams to finish writing
and returns IMAPFilter's exit status. No `tmpfs` mount is needed.

If either file cannot be opened for append, the container reports the path and
reason on stderr and exits nonzero **before running your rules**. Check that the directory
exists and the container user can write to it and both existing files.

## Image tags

The image version and the packaged IMAPFilter version are independent.
[Docker Hub](https://hub.docker.com/r/sandipb/imapfilter/) (`sandipb/imapfilter`)
and [GHCR](https://github.com/sandipb/imapfilter-docker/pkgs/container/imapfilter)
(`ghcr.io/sandipb/imapfilter`) publish the same tags for Linux amd64 and arm64.
Omit the Git tag's leading `v` when pulling an image.

- `3.0.1` selects one release. Pin the digest for an immutable deployment.
- `3.0` follows the latest 3.0.x patch. `3` follows the latest 3.x release.
- `latest` follows the newest stable release, including major upgrades.
- `imapfilter-2.8.2` follows stable images containing that upstream version. The legacy
  `2.8.2` alias stops moving when the packaged version changes. Existing revision
  tags such as `2.8.2-2` stay available.

When upgrading from Alpine-based 2.x images to Debian-based 3.x images,
change the image reference. Keep your existing user, mounts and
environment variables. Bind mounts still need host permissions for the selected UID.
Roll back by restoring the previous full tag or digest. Inspect the
`net.sandipb.imapfilter.version` image label to check the packaged version.

## Lua resources

- [IMAPFilter configuration manual for Debian 13](https://manpages.debian.org/trixie/imapfilter/imapfilter_config.5.en.html)
- [Upstream example scripts](https://github.com/lefcha/imapfilter/tree/master/samples)

Older worked examples: [sorting IMAP mail](https://moiristo.wordpress.com/2008/11/18/sorting-imap-mail-with-imapfilter/),
[sorting mail on Linux](https://www.npcglib.org/~stathis/blog/2012/07/09/linux-task-sorting-mail-with-imapfilter/)
and [filtering IMAP mail](https://raymii.org/s/blog/Filtering_IMAP_mail_with_imapfilter.html).
Use the current manual for TLS settings.

## Project links

- [Build, test and contribute](CONTRIBUTING.md)
- [Maintain and publish the image](MAINTAINERS.md)
- [Changelog](CHANGELOG.md)

Based on [eikendev/imapfilter-docker](https://github.com/eikendev/imapfilter-docker).
