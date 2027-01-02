<!--
   -
   - ~chewygumxx/.github.git
   - ::: :/README.md
   -
   -->

# .github

Shared GitHub configuration for `chewygumxx` repositories.

## Standard workflow

Most repositories need only `standard.yaml`. It lints commit messages,
relocks a Dependabot pull request's tools, syncs file headers, then runs the
generic lint and format checks and, with
`check: true`, the repository's own `check` script against the synced commit,
and applies `.repo-metadata.jsonc` on every push to the default branch or
`workflow_dispatch`, refusing a file whose `slug` names another repository.
Each part has a boolean input to switch it off, such as `metadata-sync: false`
for a repository without the metadata App. The house configuration of every
check is [chewygumxx/shared-config](https://github.com/chewygumxx/shared-config)'s.

```yaml
name: CI

on:
  push:
    branches:
      - main
  pull_request:
  workflow_dispatch: {}

permissions:
  contents: write
  pull-requests: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: false

jobs:
  standard:
    uses: chewygumxx/.github/.github/workflows/standard.yaml@v1
    with:
      check: true
      check-lints: true
      metadata-client-id: ${{ vars.METADATA_APP_CLIENT_ID }}
    secrets:
      metadata-private-key: ${{ secrets.METADATA_APP_PRIVATE_KEY }}
```

`check: true` needs a `check` package script, as a repository built by
`bun create @chewygumxx/repo` has; leave it off in a repository without
`package.json`. `check-lints: true` says the repository's `check` runs
`@chewygumxx/hk-config`'s lint steps, as such a one's does, with the same shared
configuration, so `lint-format` runs none of its lints. Only when the
hk-config the lockfile resolves predates the zsh step, 0.9.0, does the zsh
lint still run, with a notice to bump it. It is the
caller's to say, whether `standard` or a job of its own runs `check`: a
lockfile resolving hk-config does not prove it, as a repository may take a
subset of the steps.

Repository-specific jobs follow with `needs: standard`. The `sha` output is the
last commit the relock or the header sync pushed, if any; `managed` is
`"true"` when the lockfile resolves hk-config; the `actions`, `shell`, `zsh`,
`toml`, `yaml` and `editorconfig` outputs report which kinds of file the
repository tracks. `cancel-in-progress: false` stops a newer run cancelling
the header sync part-way through its commit. A managed repository whose
`standard` leaves `check-lints` off gets a notice to set it, if its `check`
runs the lint steps. Agents composing a workflow have the
`composing-github-workflows` skill of `@chewygumxx/jactionlint-config`.

### Relocking Dependabot's pull requests

A repository that tracks a `mise.lock` and enforces it, with
`[tool_config] locked = true`, installs a tool only as the lock records it.
A bump of a configuration package can move the tools that package pins, and
Dependabot does not run mise, so its pull request would fail until someone
ran `mise lock`. On a pull request Dependabot opens from a branch of the
repository, the `relock` job does: it installs the packages, without their
scripts but for the root's own `postinstall`, runs `mise lock` in each root
that has a tracked `mise.lock`, and
commits any change to the lockfiles and their pipx sidecars, as
`build: Relock the tools`. The rest of the run checks that commit. Like the
header sync's, it starts no run of its own, as GITHUB_TOKEN's pushes never
do, and Dependabot no longer rebases the branch: comment
`@dependabot recreate` for a fresh one, which is relocked in turn.

The lock runs with a read-only token, as the bumped packages' configuration
is read; a second job, which runs none of it, pushes the patch, and only if
it touches nothing but lockfiles. `relock-prepare` is a command to run from
the repository root before the lock, for a root whose configuration needs
more than its packages, such as a `conf.d/` link a package script would
have made: the job fails rather than lock with a link that resolves to
nothing, which would drop that link's tools from the lock. This repository
links its own with its `postinstall` script, which the job runs, and
`actions/`'s with `actions/lib/link-tools.sh`, its prepare command.
`relock: false` switches it off.

## Reusable workflows

Triggers, `permissions` and `concurrency` belong to the caller.

| Workflow                    | Runs                                                                                             | Caller needs                            |
| --------------------------- | ------------------------------------------------------------------------------------------------ | --------------------------------------- |
| `standard.yaml`             | all of the below, `lint.yaml` only with `check: true`                                            | the union of the below                  |
| `commitlint.yaml`           | commitlint over the pushed or pull request commit range                                          | `contents: read`, `pull-requests: read` |
| `relock.yaml`               | `mise lock` on Dependabot's pull requests, then commits the result; outputs `sha`                | `contents: write`                       |
| `sync-header-metadata.yaml` | `actions/sync-headers`, then commits the result; outputs `sha`                                   | `contents: write`                       |
| `sync-repo-metadata.yaml`   | applies `.repo-metadata.jsonc` to repository settings                                            | input `client-id`, secret `private-key` |
| `lint-format.yaml`          | the lint actions below, one job per kind of file; only zsh with `check-lints`                    | `contents: read`                        |
| `lint.yaml`                 | the repository's `bun run <script>` or `npm run <script>`, as its lockfile says, default `check` | `contents: read`                        |

`commitlint.yaml` and `lint.yaml` run the calling repository's own
dependencies and configs, installed with Bun when it holds `bun.lock` and npm
when it holds `package-lock.json`, so CI checks the same rules as its local
hooks.

`lint.yaml` checks out the triggering commit, or `ref`, one commit deep unless
`fetch-depth` asks for more; `0` fetches the whole history. `apt-packages`
names Ubuntu packages, separated by spaces, to install before the toolchain,
for a script that needs tools mise does not provide.

`lint.yaml` runs `mise install` again once the packages are installed, for the
tools the configuration packages pin through `.config/mise/conf.d/`, and saves
mise's cache at the end of the job under a key that includes the lockfile, so
a later run restores those tools rather than downloading them again.
`commitlint.yaml` installs the packages without running their scripts, so it
installs none of the tools.

## Composite actions

Each lint action runs as steps inside the caller's job, so a repository's own
job can combine them with its own steps.

| Action                      | Checks                                                                |
| --------------------------- | --------------------------------------------------------------------- |
| `actions/detect`            | which kinds of file are tracked, and changed, as outputs              |
| `actions/lint-actions`      | workflows and actions with jactionlint, their scripts with shellcheck |
| `actions/lint-shell`        | sh, bash, dash and ksh scripts with shellcheck and shfmt              |
| `actions/lint-zsh`          | zsh scripts with shuck                                                |
| `actions/lint-toml`         | TOML formatting and lint with tombi                                   |
| `actions/lint-yaml`         | YAML formatting with prettier, and lint with yamllint                 |
| `actions/lint-editorconfig` | files against `.editorconfig`, except indent size                     |
| `actions/lint-emdash`       | tracked text files for em dashes (U+2014)                             |
| `actions/sync-headers`      | rewrites, or verifies, file headers with `sync-header-metadata`       |

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: chewygumxx/.github/actions/lint-shell@v1
```

Each action takes its configuration and tools from chewygumxx/shared-config,
never a copy. `actions/package.json` pins the shared packages, which the
action installs with Bun beside itself; the linters come from mise at the
versions `@chewygumxx/hk-config`'s `tools.toml` pins, shuck included, the same
pin hk-config's zsh step runs, with the URLs and checksums
`actions/.config/mise/mise.lock` records. Neither reads the caller's
`mise.toml`, so every repository lints with the same versions. Dependabot
updates the packages, and `self-test`'s relock job the lock to match.

A repository's own configuration of a linter takes precedence, as locally.
Without one, each action takes the shared package hk-config's step would:
`jactionlint-config`, `shellcheck-config` (for scripts, and the `run:`
scripts of workflows), `tombi-config`, `yamllint-config` and
`editorconfig-checker-config`, which leaves indent size to the formatters.
`lint-emdash` runs hk-config's `cgxx-lint-emdash`, and `sync-headers` the
`sync-header-metadata` npm package. A repository that declares one of these
packages, in `package.json` directly or through a collection such as
`@chewygumxx/validate-config` that its `bun.lock` or `package-lock.json`
resolves, is checked by its own version, fetched from the npm registry and
checked against the lock's integrity hash, as its configuration may extend it
from `node_modules`, which these jobs do not install. A package `package.json`
declares by a range, with no lock, takes the registry's latest.

Files are sorted into shell families by extension, zsh startup file name,
shebang, then a vim modeline such as `filetype=zsh`, which catches autoloaded
zsh functions with no extension. Symlinks are never linted.

A repository with `.shuck.toml` or `shuck.toml` has chosen shuck for every
shell script: `lint-zsh` then runs shuck over the whole tree, its
`[per-file-shell]` map decides each file's dialect, and `lint-shell` stands
aside, since shfmt and shuck format differently. Shuck's walk skips a file with
no extension and no shebang, such as an autoloaded function, so the detected zsh
scripts are passed to it as well. Without a configuration, shuck sees only the
detected zsh scripts, forced to the zsh dialect.

`lint-toml` gives tombi the shared style as its user-level configuration,
through `XDG_CONFIG_HOME`, so a `.tombi.toml`, `tombi.toml`, `.config/tombi.toml`
or `[tool.tombi]` in the repository still takes precedence. Both tombi commands
run `--offline`, so schemas come only from tombi's cache.

Biome does not read YAML, so `lint-yaml` checks it with prettier and yamllint.
yamllint is given the shared style through `YAMLLINT_CONFIG_FILE`, which it
reads only when the repository has no `.yamllint` of its own. prettier reads
`.config/prettierrc.json`, where hk-config's step looks, for every file;
without one, each file's own configuration, or prettier's defaults, which are
the house style for YAML. It takes indentation from `.editorconfig` either
way. Pass `editorconfig-args` to give
editorconfig-checker further flags.

## What the lints check

`lint-format` checks every file of each kind the repository tracks, on every
event, and skips the job of a kind it does not track. The linters and the
shared configuration are pinned by this repository's tag, unless the caller
declares the configuration itself, so they move whenever `v1` does: a
commit that passed under the previous linters says nothing about the
current ones, and an unchanged file can start failing. Every file of a kind
costs well under a second to lint; almost all of a job's time is its
checkout and tool setup.

A repository using the composite actions directly gets the same from
`actions/detect`, whose `*-scope` outputs gate each lint. Its `base` output
is always empty and kept for callers that pass it on. A job of the
repository's own may give a lint action a `base` to check deliberately
less: only the files changed since that commit, or every file when one
configuring the linter changed (`actions/lib/scope.sh` lists those for each
lint). The job's summary then names each kind it narrowed. Set as
`LINT_BASE`, the same commit replays the decision with `scope.sh` locally.

```yaml
steps:
  - uses: actions/checkout@v7
  - id: detect
    uses: chewygumxx/.github/actions/detect@v1
  - if: steps.detect.outputs.shell-scope != 'none'
    uses: chewygumxx/.github/actions/lint-shell@v1
```

## Running CI locally

`mise run act` runs a repository's CI workflow in Docker with
[act](https://github.com/nektos/act), as a push of `HEAD` against the working
tree, uncommitted changes included. Arguments pass through to act, such as
`-j check` for one job.

A repository that links `std.task.toml` from
[`@chewygumxx/mise-tasks-config`](https://www.npmjs.com/package/@chewygumxx/mise-tasks-config)
into `.config/mise/conf.d/`, as a scaffolded one does, has the task already.
Any other references the shared file itself; `git::` file tasks are
experimental, and without the setting mise warns and act never runs:

```toml
[settings]
experimental = true

[act]
description = "Run CI locally with act"
file        = "git::https://github.com/chewygumxx/.github.git//tasks/act?ref=v1"
```

The task runs `.github/workflows/ci.yaml`, or the workflow `ACT_WORKFLOW`
names; this repository runs `self-test.yaml` against its own working tree.
Set `ACT_GITHUB` to a local checkout of this repository to try a caller
against an unreleased change: it stands in for every ref of this repository
the caller's workflow names.

mise keeps its first copy of the task until `mise cache clear`. After `v1`
moves, `mise run --no-cache act` runs a fresh copy that once, and leaves the
cached one as it was; run `mise cache clear` to replace that, or set
`MISE_TASK_REMOTE_NO_CACHE=1` to fetch the task on every run.

`relock`, `header-sync` and `metadata-sync` write to GitHub, so they skip
themselves under act, whose actor is `nektos/act`. Every other job runs as it
would in CI.
act does not yet resolve the self-repository form `$/`
([nektos/act#6189](https://github.com/nektos/act/issues/6189)), so the task
runs copies of this repository's trees in which `$/path` is
`chewygumxx/.github/path@<ref>`, at the same ref: the working tree here, and
for a caller, `ACT_GITHUB` or else each ref its workflow names, fetched. The
rewrite goes once an act release resolves `$/`, with
[nektos/act#6285](https://github.com/nektos/act/pull/6285);
[#38](https://github.com/chewygumxx/.github/issues/38) tracks it.

## Development

Run `mise install` to set the repository up, then `mise tasks` to see what it
can do. `mise run check --all` runs what CI's `check` job runs, and
`mise run act` runs the `self-test` workflow. `mise run test` runs the tests of
the actions' scripts, under `test/`; `self-test` also runs every lint action on
four fixture repositories that `test/fixture.sh` makes: one without
`package.json`, one declaring only the collections, one holding only a
composite action and Dependabot's configuration, and one with a fault for each
lint to find. [AGENTS.md](./AGENTS.md) maps each concern to the tool that
owns it, and `.config/mise/` is where each is configured; the configuration
comes from the collections of
[`chewygumxx/shared-config`](https://github.com/chewygumxx/shared-config).

## Versioning

Callers pin a major tag such as `@v1`, or a release's full commit ID. Each
release is also tagged `vX.Y.Z`, with its notes on GitHub, so a caller can see
what changed. Compatible changes move the major tag forward, so every caller
on it picks them up on its next run; breaking changes get a new major tag, and
callers opt in by editing the reference.

Whatever the caller pins, it gets one consistent set. The workflows reach this
repository's other workflows and its actions by the self-repository form,
`$/.github/workflows/lint.yaml` and `$/actions/detect`, which GitHub resolves
in this repository at the commit that runs, so a caller pinning a commit runs
that commit's workflows and actions throughout. Every other action is pinned,
direct and transitive, by `.github/workflows/actions.lock`, which GitHub reads
for the workflows this repository defines, whichever repository calls them;
`self-test` verifies it.

Release Please proposes each release from the Conventional Commits since the
last. Once its pull request merges and `self-test` passes on `main`, the
`release` job tags the release and moves the major tag to it. It acts as the
Release Please App, and is skipped until the `RELEASE_APP_CLIENT_ID` variable
and `RELEASE_APP_PRIVATE_KEY` secret are set.

<!-- vim:set expandtab shiftwidth=2 filetype=markdown foldlevel=3: -->
