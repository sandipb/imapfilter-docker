# Changelog

All notable changes to this project will be documented in this file.

## [3.0.1](https://github.com/sandipb/imapfilter-docker/compare/v3.0.0...v3.0.1) (2026-12-27)


### Bug Fixes

* drain timestamped logs on exit without leaving named pipes ([a064e01](https://github.com/sandipb/imapfilter-docker/commit/a064e01918d5340e8b2a20725ca7f7d591dbb1da)), refs [#15](https://github.com/sandipb/imapfilter-docker/issues/15) [#17](https://github.com/sandipb/imapfilter-docker/issues/17)
* preserve literal config, debug and log paths ([#18](https://github.com/sandipb/imapfilter-docker/issues/18)) ([9004fee](https://github.com/sandipb/imapfilter-docker/commit/9004fee79e5c22d4e44cc9058a0a80685f1eeb7d)), refs [#16](https://github.com/sandipb/imapfilter-docker/issues/16)
* stop before filtering if either log cannot be opened ([#19](https://github.com/sandipb/imapfilter-docker/issues/19)) ([a064e01](https://github.com/sandipb/imapfilter-docker/commit/a064e01918d5340e8b2a20725ca7f7d591dbb1da))

## [3.0.0](https://github.com/sandipb/imapfilter-docker/compare/v2.8.2-2...v3.0.0) (2026-12-27)


### Features

* automate independent image releases with Release Please ([#12](https://github.com/sandipb/imapfilter-docker/issues/12)) ([077e5e7](https://github.com/sandipb/imapfilter-docker/commit/077e5e75e4b8e12bee33a0497daadc60c25b739b))
* propose Debian package updates weekly ([077e5e7](https://github.com/sandipb/imapfilter-docker/commit/077e5e75e4b8e12bee33a0497daadc60c25b739b))
* publish tested multi-architecture images with retry support ([077e5e7](https://github.com/sandipb/imapfilter-docker/commit/077e5e75e4b8e12bee33a0497daadc60c25b739b))


### Bug Fixes

* UID 2000 can write config/log volumes; bind mounts keep host modes ([077e5e7](https://github.com/sandipb/imapfilter-docker/commit/077e5e75e4b8e12bee33a0497daadc60c25b739b)), refs [#11](https://github.com/sandipb/imapfilter-docker/issues/11)
* use Debian 13 Slim for IMAPFilter 2.8.2, not Alpine edge/testing ([077e5e7](https://github.com/sandipb/imapfilter-docker/commit/077e5e75e4b8e12bee33a0497daadc60c25b739b))
* use GitHub App tokens for maintenance PRs ([#14](https://github.com/sandipb/imapfilter-docker/issues/14)) ([920c46c](https://github.com/sandipb/imapfilter-docker/commit/920c46cb60b7b3d1a1b52c4b3450aaec74cfa836)), refs [#13](https://github.com/sandipb/imapfilter-docker/issues/13)

## [v2.8.2-2] - 2026-05-22

### Changed

- Added a Renovate configuration for grouped GitHub Actions updates with a 30-day minimum release age.
- Pinned the Dockerfile base image to Alpine `3.23` so future releases can deliberately adopt new Alpine `3.x` minor versions.
- Documented the Renovate maintenance workflow and its scope for developers.

## [v2.8.2-1] - 2026-05-18

### Changed

- Updated the packaged `imapfilter` version to `2.8.2`, pinned the Docker base image to Alpine `3`, removed stale explicit OpenSSL and unused network-tool package installs, and relied on the `imapfilter` package to pull its runtime dependencies from Alpine `edge/testing`.
- Added a `dgoss`-based container validation suite and CI job so pull requests can require a stable image test status check before merge.
- Extended CI container validation to run against both `amd64` and `arm64`, while keeping local `make test` behavior aligned with the host architecture by default.
- Fixed local `dgoss` execution on Apple Silicon by using a Linux `arm64` `goss` binary for container-side validation instead of the macOS host binary.

## [2026-05-18]

### Added

- Added local development command documentation to `README.md`.
- Added repository agent guidance covering documentation ownership, validation, changelog expectations, signed-commit and PR rules, and security handling.
