# Maintaining imapfilter-docker

**Contents:** [Repository setup](#repository-setup) · [Dependencies](#review-dependency-updates) ·
[Versioning](#release-versioning) · [Publishing](#publish-a-release) ·
[Recovery](#recover-a-failed-publication)

## Repository setup

Create a private GitHub App and install it only on this repository. Grant read/write access
to Contents, Pull requests and Issues. Configure these repository Actions secrets:

| Secret | Value |
| --- | --- |
| `MAINTENANCE_APP_CLIENT_ID` | GitHub App client ID |
| `MAINTENANCE_APP_PRIVATE_KEY` | Complete PEM private key |
| `DOCKERHUB_USERNAME` | Docker Hub account that publishes the image |
| `DOCKERHUB_TOKEN` | Docker Hub token with push access |

The release and package refresh workflows use short-lived installation tokens
so bot PRs trigger CI. The publish job uses the workflow token to push to GHCR.

Protect `main` with signed commits, linear history and mandatory PRs. Allow
squash merges only. Require `rehearsal`, `Test image (linux/amd64)` and
`Test image (linux/arm64)`. Check that bot PRs run all three and that GitHub
marks their commits **Verified**.

## Review dependency updates

The [Dockerfile](Dockerfile) installs IMAPFilter, `moreutils` (for `ts`) and CA
certificates from Debian 13 repositories.

- Enable Renovate for this repository. [The configuration](renovate.json) requests `fix:` updates to the pinned `trixie-slim`
  digest. Review Debian major upgrades separately. GitHub Actions updates are
  grouped under `chore:` after a 30-day minimum release age.
- Each Monday, [Refresh Debian packages](.github/workflows/refresh.yml) compares
  fresh amd64 and arm64 package inventories with those from the highest stable
  version with a `published.txt` asset. It skips the comparison if no such release
  exists. It opens or updates one `fix:` PR for changes, including
  Debian-only revisions. Files in `packages/` record proposed changes, not an
  APT lockfile. Only an upstream version change warrants updating
  `IMAPFILTER_VERSION`.

Test the refresh and publication scripts offline on Linux with Git, jq,
Python 3 and Skopeo. These tests simulate GitHub and registry operations:

```sh
bash tests/refresh.sh
bash tests/publish.sh
```

## Release versioning

The image version tracks the container interface independently of upstream
IMAPFilter. Use `fix:` for patches, `feat:` for new features and `feat!:` for
incompatible changes. Docs-only and chore-only changes do not trigger releases.
Review the [squash message](CONTRIBUTING.md#review-the-squash-message) before
merging because Release Please uses it to generate release notes.

## Publish a release

Keep GitHub release immutability disabled. The workflow adds assets after
publishing the GitHub release.

1. Review the version and changelog in the Release Please PR. Leave its title,
   branch, body and labels intact. Merge when ready.
2. Watch [Main](.github/workflows/main.yml). It creates the GitHub release,
   builds and tests each architecture at the release commit, then attaches
   the tested images, inventories and checksums to the release.
3. Confirm that the workflow verified the full version tag on Docker Hub and
   GHCR. It pulls both architectures from each registry, checks the upstream
   version label and attaches `published.txt` after verification.
4. Compare the changelog with the Git tag. Check the [floating tags](README.md#image-tags)
   separately on both registries. The automated pull checks cover only the full version tag.

## Recover a failed publication

If the build or archive failed, rerun **failed jobs** in the original Actions run.
For a registry failure, first check that the GitHub release has both images,
both inventories, `IMAPFILTER_VERSION` and `SHA256SUMS`. Then retry using the
failed release's tag, for example:

```sh
gh workflow run main.yml --ref main -f tag=v3.0.1
```

This retries both registries from the saved assets without rebuilding or cutting
another release. Each registry's newer version tags protect its floating aliases
from rollback. Do not delete version tags.
