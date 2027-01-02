<!--
   -
   - ~chewygumxx/.github.git
   - ::: :/AGENTS.md
   -
   -->

# Repository Agent Instructions

This repository holds the reusable workflows and composite actions that
every `chewygumxx` repository's CI runs. The [README](./README.md) is
their reference: update it with any change to their inputs, outputs or
behaviour.

## mise Is the Authority

`.config/mise/` states which development tools this repository has and
which one owns which concern. Consult it before reaching for a tool, run
work through its tasks rather than the tools behind them, and change it,
not a script elsewhere, to change what a task does.

- `mise tasks` lists every task, and `mise run <task> --help` its flags.
- `config.toml` holds what is needed before the packages install, and
  what this repository does differently.
- `conf.d/` links the files the `@chewygumxx` configuration packages ship:
  the standard tasks, the `cgxx:` templates they extend, and the tools
  they pin. The packages come with the collections in `package.json`.
  Unlike a scaffolded repository's, the links are not committed: GitHub's
  runner unpacks this repository to run its actions and fails on a link
  into `node_modules`. The `postinstall` script of `package.json` makes
  them.
- `tasks.toml` and `tasks/*.task.toml` hold this repository's own tasks. A
  task named as a shipped one replaces it.

| Concern                | Task                    | Done by                                            | Configured by                               |
| ---------------------- | ----------------------- | -------------------------------------------------- | ------------------------------------------- |
| Tools, environment     | `mise install`          | mise                                               | `.config/mise/`                             |
| Packages, provisioning | `install`, `setup`      | Bun, then each package's `setup:*` step            | `package.json`, `bun.lock`                  |
| Lint and format        | `lint`, `format`        | hk, running hk-config's steps                      | `.config/hk.pkl`                            |
| Tests                  | `test`                  | `bun test`, over `test/`                           | `.config/mise/tasks.toml`                   |
| What CI runs           | `check --all`           | `lint` and `test`                                  | `.github/workflows/`                        |
| Commits                | `commit`, `commit:lint` | commitizen and commitlint                          | `.commitlintrc.mts`                         |
| Releases               |                         | Release Please, then `self-test` moves `v1`        | `.config/release-please.json`               |
| Spelling               | `words:add`             | CSpell                                             | `.config/cspell.json`                       |
| Agent skills           | `skills`                | the skills CLI                                     | `skills-lock.json`                          |
| Dependency source      | `vendor`                | chezmoi, from archives, into `vendor/`             | `.config/vendor.lock.toml`                  |
| Worktrees              |                         | worktrunk, running `mise install` in each          | `.config/overlay/wt.toml`                   |
| Linting callers        |                         | the composite actions, by shared-config's packages | `actions/package.json`, `actions/.config/`  |

Each tool reads a shared configuration from its `@chewygumxx` package,
which the file named here extends or imports; a setting of this
repository's own goes in that file. ShellCheck, editorconfig-checker and
worktrunk cannot extend one, so `mise run format` writes `.shellcheckrc`,
`.editorconfig-checker.json` and `.config/wt.toml` from the shared file
and this repository's overlay of the same name in `.config/overlay/`:
edit the overlay, never the written file.

## Continuous Granular Commits

Continuously granularly commit as you work. Compose single-line commit
messages whenever appropriate. If the granular commit does indeed warrant
further context, include such within the commit message body.

Commit messages are Conventional Commits, checked by commitlint against
`.commitlintrc.mts`, which lists the scopes this repository allows. Keep
the header within 50 characters and body lines within 72.
`mise run commit:rules` prints every rule a message must meet, and
`mise run commit` composes one interactively.

commitlint checks each message twice: the commit-msg hook as it is
written, and the `commitlint` job of `self-test` once it is pushed. The
job runs the reusable `commitlint.yaml` with this repository's own
configuration: over the pull request's commits from its base, over a
push's commits since the previous tip, and over the tip alone for a new
branch or `workflow_dispatch`. A pushed message that fails cannot be
fixed without rewriting published history, so let the hook reject it
first.

## Hooks and CI

`mise install` installs the Git hooks. The pre-commit hook lints the
staged files; the commit-msg hook runs commitlint. Fix what a hook
reports; never skip it.

CI checks the rest: every push to `main` and every pull request runs
`self-test`, below, and with it `mise run check --all`. It is not a step
to run before pushing: push, watch the run with `gh run watch`, and fix
what it reports in a further commit. Locally, run only the narrowest
task that covers the work at hand, to iterate on a change or reproduce a
failure: `mise run test`, or `mise run lint --all --step <name>` for one
step. To try a change to a workflow or action first, `mise run act`
runs `self-test` in Docker.

The `self-test` workflow is this repository's CI, its own standard
workflow. On a Dependabot pull request it relocks the tools with the
working tree's `relock.yaml`; it syncs the file headers with the working
tree's `sync-headers` action, runs the composite actions from the working tree
against this repository and against the fixture repositories
`test/fixture.sh` makes, the reusable `commitlint.yaml` over the new
commits and `lint.yaml`, which runs `mise run check --all` and with it
the tests under `test/`, and, on a push to `main`, applies
`.repo-metadata.jsonc` and releases. A change to an action's behaviour
needs a test there, or a fixture case. `mise run act` runs it
locally in Docker, without the syncs.

## Versioning

Callers pin the `v1` tag or a release's commit. The workflows reach
this repository's other workflows and actions by `$/`, which resolves
at the commit that runs, never by `@v1` or `./`, and
`.github/workflows/actions.lock` pins every other action, which GitHub
enforces: run `gh actions-lock` after changing a `uses:`, and commit the
lock. `mise run act` stands in for `$/`, which act cannot resolve yet.
Release Please proposes each `vX.Y.Z` release
from the commit messages, so their types are the changelog: `feat` and
`fix` are what callers see, and a breaking change, marked `!`, needs a
new major tag. Once the release pull request merges and `self-test`
passes, its `release` job tags the release and moves `v1` to it; never
move it by hand.

The actions take every house configuration from the
`chewygumxx/shared-config` packages `actions/package.json` pins, and the
linters' versions from `@chewygumxx/hk-config`'s `tools.toml`, as
`actions/.config/mise/mise.lock` records them. Never copy a configuration
into this repository: change it in shared-config, release it, then bump
the pin and, in `actions/` once `lib/link-tools.sh` has run, `mise lock`.
On Dependabot's pull requests, `self-test`'s relock job does the locking,
for the repository's lock and the actions' alike. Read the
`composing-github-workflows` skill before writing a workflow or action.

## Skills and Sources

The packages ship agent skills, which every install links into
`.agents/skills/` and `.claude/skills/` and `skills-lock.json` records.
Read the skill that covers a task before starting it: committing, the
mise tasks, hk's steps, spelling, vendored sources, creating
repositories. After a package bump changes them, run `mise run skills`
and commit the lock.

`vendor/` holds the source of the tools this repository pins, at the
pinned versions. Read it rather than guessing at a tool's behaviour.

## Repository Metadata

`.repo-metadata.jsonc` holds the GitHub repository's description, topics
and licence. `self-test` applies it on every push to `main`, so edit
those settings there, never in GitHub's web interface: nothing rejects a
web edit, and the next push silently reverts it.

<!-- vim:set expandtab shiftwidth=2 filetype=markdown foldlevel=3: -->
