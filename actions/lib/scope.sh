#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/scope.sh
#
#

# Usage: [LINT_BASE=COMMIT] scope.sh KIND
#
# Prints how much of one kind of file a lint must check:
#
#   all      every file: LINT_BASE is empty or missing, or a file that
#            configures the linter changed, which can break any file
#   changed  only the files changed since LINT_BASE; tracked.sh lists them
#   none     nothing of this kind changed
#
# KIND is actions, shell, zsh, toml, yaml, editorconfig or emdash. CI sets
# no LINT_BASE, and checks every file: the linters and house style pinned
# by this repository's tag move with it, and no earlier run shows which
# rules an unchanged file passed. A caller's own job may still pass a lint
# action a `base`, to check deliberately less; this then says so in the
# job's summary. Given by hand, LINT_BASE replays such a decision.

set -euo pipefail

kind=$1
lib=$(cd "$(dirname "$0")" && pwd)

if [[ -z ${LINT_BASE-} ]]; then
    echo all
    exit 0
fi
if ! git cat-file -e "$LINT_BASE^{commit}" 2>/dev/null; then
    echo "::notice title=Full lint::$LINT_BASE is not in the checkout; check out with fetch-depth: 0 to lint only changes" >&2
    echo all
    exit 0
fi

shuck_configured() {
    local configured
    configured=$(git ls-files -- .shuck.toml shuck.toml)
    [[ -n $configured ]]
}

# Each kind: the files configuring its linter, then a command listing its
# files. Shared configurations come from package.json, at the version
# bun.lock resolves (see shared-config.sh).
case $kind in
actions)
    # jactionlint checks a workflow against the workflows and actions it
    # calls, so any change to one checks them all.
    config=(.github/workflows .github/jactionlint.yaml .github/jactionlint.yml
        .github/actionlint.yaml .github/actionlint.yml
        .github/dependabot.yml .github/dependabot.yaml
        action.yml action.yaml '*/action.yml' '*/action.yaml'
        .shellcheckrc shellcheckrc package.json bun.lock package-lock.json)
    list=("$lib/tracked.sh" '.github/workflows/*.yml' '.github/workflows/*.yaml')
    ;;
shell)
    # shfmt takes its style from .editorconfig. A root shuck configuration
    # decides whether shuck or ShellCheck checks these scripts, so adding or
    # removing one hands every script to the other.
    config=(.shellcheckrc shellcheckrc .editorconfig '*/.editorconfig'
        .shuck.toml shuck.toml package.json bun.lock package-lock.json)
    list=("$lib/filetype.sh" sh)
    ;;
zsh)
    # shuck reads the configuration nearest each script, nested ones too.
    config=(.shuck.toml shuck.toml '*/.shuck.toml' '*/shuck.toml')
    list=("$lib/filetype.sh" zsh)
    ;;
toml)
    config=(.tombi.toml tombi.toml .config/tombi.toml pyproject.toml
        package.json bun.lock package-lock.json)
    list=("$lib/tracked.sh" '*.toml')
    ;;
yaml)
    # prettier takes indentation from .editorconfig.
    config=(.yamllint .yamllint.yaml .yamllint.yml '.prettierrc*'
        'prettier.config.*' .config/prettierrc.json .prettierignore
        .editorconfig '*/.editorconfig' package.json bun.lock package-lock.json)
    list=("$lib/tracked.sh" '*.yaml' '*.yml')
    ;;
editorconfig)
    config=(.editorconfig '*/.editorconfig' .editorconfig-checker.json .ecrc
        package.json bun.lock package-lock.json)
    list=("$lib/tracked.sh")
    ;;
emdash)
    config=()
    list=("$lib/tracked.sh")
    ;;
*)
    echo "scope.sh: unknown kind: $kind" >&2
    exit 2
    ;;
esac

# Deletions count here: removing a configuration changes it too.
if ((${#config[@]})) && ! git diff --quiet --no-ext-diff --no-textconv "$LINT_BASE" HEAD -- "${config[@]}"; then
    echo all
    exit 0
fi

# Reads all of its input: grep -q would stop at the first match and fail the
# producer with SIGPIPE under pipefail.
changed=$("${list[@]}" | grep -cz . || true)
# A shuck configuration gives shuck the sh scripts too.
if [[ $kind == zsh ]] && shuck_configured; then
    changed=$((changed + $("$lib/filetype.sh" sh | grep -cz . || true)))
fi
((changed)) && scope=changed || scope=none
# A narrower check than CI's, so the job's summary says what it left out.
if [[ -n ${GITHUB_STEP_SUMMARY-} ]]; then
    echo "$kind: only the files changed since $LINT_BASE ($scope)" >>"$GITHUB_STEP_SUMMARY"
fi
echo "$scope"
