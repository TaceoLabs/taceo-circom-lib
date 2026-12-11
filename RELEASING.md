# Releasing

Releases are driven by [release-please](https://github.com/googleapis/release-please) (config in
`release-please-config.json`, current version in `.release-please-manifest.json`). Publishing to
npm runs from the same workflow once a release is created.

## How versions are chosen

Commits on `main` must follow [Conventional Commits](https://www.conventionalcommits.org/). While
the package is pre-1.0, `feat` bumps the minor version, `fix` bumps the patch version, and a
breaking change (`feat!:`, `refactor!:`, ...) also bumps the minor version. `chore` and `ci`
commits are left out of the changelog.

## Cutting a release

1. On every push to `main`, `.github/workflows/release.yml` opens or updates a release PR
   (`chore(main): release X.Y.Z`) that bumps `package.json` and updates `CHANGELOG.md`.
2. Review the proposed version and changelog. Wrong bump? Fix the commit type, or add a
   `Release-As: X.Y.Z` footer to a commit on `main`.
3. The release PR is opened with a GitHub App token, so `ci.yml` runs on it. If GitHub prompts
   for it, select **Approve workflows to run**. If no CI run appears, close and reopen the PR.
   Wait for the required `test` check to pass before merging.
4. Merge the release PR. The `release-please` job then creates the `vX.Y.Z` tag and the GitHub
   Release. Publishing the release triggers the `publish` job of the same workflow, which runs
   the tests and publishes `@taceo/circom-lib` to npm. It runs on the `release` event so the
   checked out commit, the tag and the npm provenance are all the same commit.

## Publishing to npm

Publishing is automatic and uses [npm trusted publishing](https://docs.npmjs.com/trusted-publishers)
via OIDC, so no token is stored. If the job fails, check whether the tagged version is already on
npm (`npm view @taceo/circom-lib versions`), since a failure can happen after npm accepted the
upload. If it is absent, fix the cause and rerun the failed `publish` job, which keeps OIDC and
provenance. If you must publish manually, use the tag:

```sh
git fetch --tags && git checkout vX.Y.Z
pnpm install --frozen-lockfile
pnpm test
npm publish --access public
```

## One-time repository setup

The release PR and tag are created with the `RELEASE_PLZ` GitHub App (same as in merces), so that
CI runs on the release PR. The app must be installed on `taceo-circom-lib` with contents and
pull-requests write access, and the `RELEASE_PLZ_APP_CLIENT_ID` variable and
`RELEASE_PLZ_APP_PRIVATE_KEY` secret must be available to this repository.

Register the trusted publisher on npmjs.com: package `@taceo/circom-lib` > Settings > Trusted
Publisher > GitHub Actions, organization `TaceoLabs`, repository `taceo-circom-lib`, workflow
`release.yml`.
