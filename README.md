# ci-workflows

Reusable GitHub Actions workflows for my projects, so CI looks the same everywhere.

- `.github/workflows/standard.yml`: sets up the toolchain (with caching) and runs
  `make setup lint test build`.
- `.github/workflows/review.yml`: AI pull request review with Claude.
- `.github/workflows/openspec.yml`: validates OpenSpec specs and changes.
- `.github/workflows/release.yml`: release PRs, changelogs and GitHub Releases
  with release-please.
- `.github/workflows/pr-title.yml`: checks that PR titles are Conventional Commits.
- `templates/`: starter files to copy into a project.
- `scripts/bootstrap.sh`: copies the right templates into a project.

## The Makefile contract

Every project has a Makefile with these targets. CI only ever calls them, so the
workflows don't need to know anything about the language.

| Target    | Does                                                         |
|-----------|--------------------------------------------------------------|
| `setup`   | Install dependencies (from a lockfile where there is one).   |
| `lint`    | Formatting, static checks, type checks.                      |
| `test`    | Run the tests.                                               |
| `build`   | Produce build output, or just compile to prove it builds.    |
| `release` | Optional. Put files to release in `dist/`; `VERSION` is the tag. |

Each target must work locally too: `make setup lint test build` on a clean
checkout should behave as it does in CI.

Toolchain prerequisites for caching:

- **go**: `go.mod` and `go.sum` (version defaults to `go.mod`).
- **python**: `requirements*.txt` or `pyproject.toml` (version defaults to `3.x`).
- **node**: a committed lockfile; see [JS/TS projects](#jsts-projects).

## Adopting in a repo

```sh
scripts/bootstrap.sh ~/repos/my-project go   # or python, node-pnpm, node-bun
```

Add `--release` to set up [releases](#releases) too.

This copies `.github/workflows/ci.yml`, `.github/workflows/review.yml`,
`REVIEW.md` and, where a template exists, the Makefile and config files. Existing
files are never overwritten. Then:

1. Add the `CLAUDE_CODE_OAUTH_TOKEN` repository secret (`claude setup-token`).
2. Fill in `REVIEW.md`.
3. Run `make setup lint test build` locally and commit.

Inputs to `standard.yml`:

| Input               | Default | Notes                                              |
|---------------------|---------|----------------------------------------------------|
| `toolchain`         | —       | `go`, `python` or `node`                           |
| `version`           | `""`    | Empty uses the toolchain's default (above)         |
| `package_manager`   | `pnpm`  | node only: `pnpm` or `bun`                         |
| `skip_node`         | `false` | node+bun only: don't install Node LTS next to Bun  |
| `working_directory` | `.`     | Directory with the Makefile (e.g. in a monorepo)   |
| `ref`               | `""`    | Git ref to check out; empty is the triggering commit |
| `release_version`   | `""`    | Also run `make release`; set by `release.yml`      |

### AI review

`review.yml` reviews pull requests against the repo's `REVIEW.md`, falling
back to `CLAUDE.md`. Blockers are posted as inline comments only. Everything
else goes into one summary comment that ends with `RISK: low|high — <reason>`.
Draft PRs are skipped. PRs from forks get no secrets, so they aren't reviewed.

Release PRs are skipped too, because they are generated from commits that were
already reviewed. A PR counts as one only if the release bot opened it, on a
`release-please--branches--*` branch in the same repo, and the bot made the
latest change. If a person pushes to the branch, that push is reviewed. The bot
is the `release_bot` input: the login of your release App, by default
`rfbigelow-release-bot[bot]`. Set it to `""` to review every PR.

Build, lint, tests and spec validation are left to CI. The reviewer is told
not to run them or ask the author to confirm them.

### OpenSpec

`openspec.yml` runs `openspec validate --all --strict` on the repo's
`openspec/` directory. It doesn't depend on the toolchain or the Makefile, so
it runs as its own job. Add it to `ci.yml` in repos that use OpenSpec:

```yaml
  openspec:
    uses: rfbigelow/ci-workflows/.github/workflows/openspec.yml@v1
```

It fails if there is no OpenSpec root (`openspec/config.yaml`, `specs/` or
`changes/`) in `working_directory`. Spec stores aren't supported.

| Input               | Default                | Notes                                         |
|---------------------|------------------------|-----------------------------------------------|
| `version`           | `2.1.1`                | `@fission-ai/openspec` version                 |
| `resolve_before`    | `2026-11-20T00:00:00Z` | npm `--before` for the CLI's dependencies      |
| `strict`            | `true`                 | Warnings fail the check                        |
| `working_directory` | `.`                    | Directory containing `openspec/`               |

The CLI is pinned, but its dependencies use version ranges and there's no
lockfile. `resolve_before` makes npm resolve those ranges as they stood just
after the pinned version came out, so a newly published dependency can't
reach CI, and install scripts are turned off. If you override `version` with
a newer release, also set `resolve_before` to a time after it was published,
or npm won't find it.

**Bumping the CLI:** Dependabot can't see these defaults. To bump, change
`version` and `resolve_before` together (`npm view @fission-ai/openspec time`
gives publish dates; a day or so after is fine). Run the new version locally
on a real repo first: new releases can add checks that fail under `--strict`.
That makes a bump a judgment call, like an action's major version.

### Releases

`release.yml` uses [release-please](https://github.com/googleapis/release-please).
On each push to `main` it updates a release PR with the next version and
`CHANGELOG.md`, based on the commits since the last release. **Merge that PR to
release.** The workflow then tags the commit, runs
`make setup lint test build release` on the tag if `toolchain` is set, attaches
the files in `dist/`, and publishes the GitHub Release. If the build fails, the
release stays a draft: re-run the failed jobs. The tag can't be reused for a
code fix, so for that, delete the draft and release a new patch version.

| Commit                       | Changelog | Version (from 1.0) | Version (before 1.0) |
|------------------------------|-----------|--------------------|----------------------|
| `feat!:`, `fix!:`, ...       | yes       | major              | minor                |
| `feat:`                      | yes       | minor              | minor                |
| `fix:`                       | yes       | patch              | patch                |
| `docs:`, `chore:`, `ci:`, ... | no       | none               | none                 |

`pr-title.yml` checks PR titles, because a squash merge turns the title into the
commit subject. Merge commits don't work well here: release-please reads both
the commits and the PR title in the merge commit, so changes are listed twice.

Setup, once for all repos:

1. [Create a GitHub App](https://github.com/settings/apps/new) with the webhook
   off and these repository permissions: Contents, Issues and Pull requests, all
   read and write. It's needed because PRs opened with the built-in
   `GITHUB_TOKEN` don't trigger CI.
2. Generate a private key.

Setup, in each repo:

1. Run `bootstrap.sh` with `--release`, or copy the four files by hand.
2. Install the App on the repo, then add its client ID and key:
   ```sh
   gh variable set RELEASE_APP_CLIENT_ID --body <client-id>
   gh secret set RELEASE_APP_PRIVATE_KEY < key.pem
   ```
3. Allow only squash merges, with the PR title and description as the message:
   ```sh
   gh api -X PATCH repos/{owner}/{repo} \
     -F allow_squash_merge=true -F allow_merge_commit=false -F allow_rebase_merge=false \
     -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY
   ```
4. If the repo already has releases, put the latest version in
   `.release-please-manifest.json`, e.g. `{".": "1.4.0"}`. Otherwise the first
   release is `initial-version` (`0.1.0`) and covers the whole history. To start
   later, set `bootstrap-sha` in `release-please-config.json` to the full SHA of
   the commit before the first one to include.
5. Once the setup is merged, [protect `main`](#protecting-main).

To edit the notes, change both the release PR's description (used for the GitHub
Release) and `CHANGELOG.md` on its branch, just before merging: release-please
rewrites them when new changes land.

Keep `draft` and `force-tag-creation` in `release-please-config.json`. Without
the first, a release is public before its files are attached. Without the second,
a draft has no tag to build from.

| Input             | Default | Notes                                                 |
|-------------------|---------|-------------------------------------------------------|
| `app_client_id`   | —       | The App's client ID                                   |
| `toolchain`       | `""`    | As in `standard.yml`; empty means notes only, no files |
| `version`         | `""`    | As in `standard.yml`                                  |
| `package_manager` | `pnpm`  | As in `standard.yml`                                  |
| `skip_node`       | `false` | As in `standard.yml`                                  |

Only the Go Makefile template has a `release` target. It builds for Linux and
macOS on amd64 and arm64; set `PLATFORMS` to change that. The release files live
at the repo root, so monorepos with several packages aren't supported.

### Protecting `main`

A push to `main` can start a release, so `templates/ruleset.json` lets changes in
only through a squash-merged PR with passing checks, and blocks force-pushes and
deletion. Nobody can bypass it; in an emergency, disable it in
**Settings → Rules**. From the project, run:

```sh
gh api -X POST repos/{owner}/{repo}/rulesets --input ~/repos/ci-workflows/templates/ruleset.json
```

It requires `ci / ci` and `pr-title / check`. If the project uses OpenSpec, add
`openspec / validate` too.

**Required checks match by name.** After renaming a job, or changing a matrix
that is part of its name, update the ruleset. Otherwise PRs wait forever for a
check marked "Expected".

Left off on purpose:

- **Approvals:** you can't approve your own PR, so a solo maintainer couldn't merge.
- **The AI review:** an outage or expired token would block every merge.
- **Up-to-date branches:** extra CI runs for little gain when working alone.

### Private repos

Workflows in a private repo can only call reusable workflows from another
private repo if that repo allows it. In **this** repo, go to
**Settings → Actions → General → Access** and choose
"Accessible from repositories owned by the user 'rfbigelow'".

## Versioning

Projects pin the major tag: `uses: rfbigelow/ci-workflows/.github/workflows/standard.yml@v1`.

Every release also gets a full version tag (`v1.0.0`, `v1.1.0`, ...) that never
moves. `v1` points at the latest `v1.x.y`. If a release breaks a project, pin
that project to the previous full version while you fix it.

**Breaking (needs `v2`):** removing or renaming an input, changing a default
(`package_manager`, default toolchain versions), changing the Makefile
contract, adding a required secret, or needing a caller permission beyond what
the templates grant (`contents: read`; for review also `pull-requests: write`,
`id-token: write`; for release `contents: write`).

**Not breaking:** new optional inputs, new toolchains, fixes. Bumping an
action's major version is a judgment call: read its changelog.

**Releasing:** this repo uses its own `release.yml`, called by
`self-release.yml`. PR titles are Conventional Commits; use `!` for anything
breaking in the list above.

The type follows what changes for the projects that use this repo, not which
files changed. Templates are part of what it provides:

| Change                                                        | Type    |
|---------------------------------------------------------------|---------|
| Add a workflow, input or template, or a capability to one     | `feat:` |
| Correct one that is broken or produces something wrong        | `fix:`  |
| Reword the README or a comment, including in a template       | `docs:` |

1. Squash-merge PRs to `main`. A `feat:` or `fix:` opens or updates the release PR.
2. Merge the release PR. `self-release.yml` runs `self-test` on that commit,
   publishes the release, then moves `v1` to it. If any step fails, `v1` stays
   where it was.

`self-test` runs `standard.yml` and `openspec.yml` against `tests/fixtures/`,
lints the workflows, and checks that the fixtures match `bootstrap.sh` output.
For `release.yml` it only covers the build, and it doesn't run `review.yml`. To
try other changes to those, point a real project at the commit
(`uses: ...@<sha>`) before merging the release PR.

To move `v1` by hand, for example back to an earlier version:

```sh
git tag -f v1 v1.2.0^{} && git push -f origin v1
```

**Pinned actions:** third-party actions in the reusable workflows are pinned
to commit SHAs (with the version in a comment). Dependabot opens weekly PRs
to update them, so updates go through `self-test` like any other change.

**Templates aren't versioned.** Makefiles, `tsconfig.json`, `biome.json` and
the other config files are copied into a project once. Later template changes
only reach a project if you copy them in by hand. Only the workflows update
through `@v1`.

## JS/TS projects

Use toolchain `node` with `package_manager: pnpm` or `bun`.

- **Bun** is the default for new TypeScript projects without native modules.
- **Node + pnpm** for projects with native modules or that need to live a long time.
- **Deno** is not supported. In October 2026 the Deno team announced one more
  year of maintenance releases, after which development ends (~Oct 2027).

`make lint` runs `tsc --noEmit` and `biome ci .`. Both runtimes strip types
without checking them, so `tsc` is the only type check. Biome covers lint and
format in one dependency. The `biome.json` template switches to
space indentation and skips `dist/`. Run `biome format --write .` once after
adopting.

`package.json` needs:

- `"type": "module"` (the tsconfig uses `nodenext`, which treats `.ts` files as
  CommonJS without it).
- pnpm: `"packageManager": "pnpm@<version>"` (CI reads the pnpm version from it).
- bun: `"trustedDependencies": []` (or an explicit list).
- devDependencies `typescript`, `@biomejs/biome`, and `@types/node` or `@types/bun`
  (`tsconfig.json` lists the one it uses under `types`; bootstrap sets it).

### Supply-chain defaults

These live in the templates, where you can see them, not hidden in CI:

- **Frozen lockfile installs** (`make setup`): CI installs exactly what was
  reviewed in the lockfile and never resolves new versions.
- **Missing lockfile fails CI**: no lockfile means unreviewed resolution, so
  `standard.yml` and `make setup` both refuse to continue.
- **Dependency install scripts off**: postinstall scripts are the main way
  malicious packages run code. Exceptions are listed explicitly in
  `allowBuilds` (pnpm, `pnpm-workspace.yaml`) or `trustedDependencies` (Bun,
  `package.json`). An empty Bun list also turns off Bun's built-in allowlist.
- **Minimum release age of 3 days** (`minimumReleaseAge` in
  `pnpm-workspace.yaml` / `bunfig.toml`): most malicious releases are caught
  and pulled within days, so new versions wait before they can be installed.
