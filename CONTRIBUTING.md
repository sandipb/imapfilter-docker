# Contributing to imapfilter-docker

## Test without a mailbox

Mounted configs can contain passwords. Never commit real configs, credentials,
logs or mailbox data.

After changing the Dockerfile or entrypoint, run `make build` and
`bash scripts/smoke.sh`. The smoke test uses a disposable Lua config,
`IMAPFILTER_DRY_RUN=yes` and `--network none`. Use the same safeguards for
manual entrypoint tests. See [Local development](README.md#local-development)
for the full test suite.

Document behavior changes in [README.md](README.md). Prefix new container
settings with `IMAPFILTER_`. Update `IMAPFILTER_VERSION` only when the
packaged IMAPFilter version changes, not for an image release.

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

The [v3.0.0 migration](https://github.com/sandipb/imapfilter-docker/commit/077e5e75e4b8e12bee33a0497daadc60c25b739b)
used `Release-As: 3.0.0` to set the version and kept the `2.8.2` image alias.
Had we removed that alias, the squash message could have looked like this:

```text
feat!: remove the 2.8.2 image alias

BREAKING CHANGE: Replace the `2.8.2` tag with `imapfilter-2.8.2`.
```

Preserve issue references and release footers when amending or squashing.
See [Maintenance and releases](README.md#maintenance-and-releases) for versioning.
