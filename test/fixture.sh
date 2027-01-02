#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/test/fixture.sh
#
#

# Usage: fixture.sh KIND DIR
#
# Makes DIR a git repository of one commit, for the self-test workflow to
# run the composite actions on, as a caller unlike this repository:
#
#   bare        no package.json: every lint takes the actions' own shared
#               configuration, and passes
#   collection  this repository's package.json and bun.lock, which declare
#               only the collections: each lint supplies the configuration
#               packages they resolve, and passes
#   dirty       no package.json, and a fault for every lint to find
#   action      a composite action and Dependabot's configuration, and no
#               workflow: jactionlint still checks them, and passes
#
# Files already in DIR, such as this repository's checkout, are ignored.

# shellcheck disable=SC2016 # The fixtures' own scripts expand, not this.
set -euo pipefail

kind=$1
dir=$2
self=$(cd "$(dirname "$0")/.." && pwd)

cd "$dir"
git init -q -b main
git config user.name fixture
git config user.email fixture@example.invalid

ignored=$(git ls-files --others --directory --exclude-standard)
printf '%s\n' "$ignored" | sed -e '/^$/d' -e 's|^|/|' >.gitignore

cat >.editorconfig <<'END'
root = true

[*]
charset = utf-8
end_of_line = lf
indent_size = 4
indent_style = space
insert_final_newline = true
trim_trailing_whitespace = true
END

mkdir -p .github/workflows

case $kind in
bare | collection)
    printf 'name = "fixture"\n\n[table]\nkey = 1\n' >settings.toml
    printf 'key: value\nlist:\n    - a\n    - b\n' >settings.yaml
    printf '#!/bin/sh\nprintf "%%s\\n" "$1"\n' >script.sh
    printf '#!/usr/bin/env zsh\nprint -r -- "$1"\n' >script.zsh
    printf '# Fixture\n\nA plain line.\n' >README.md
    cat >.github/workflows/ci.yaml <<'END'
name: CI

on: push

permissions:
    contents: read

jobs:
    test:
        runs-on: ubuntu-latest
        steps:
            - run: echo test
END
    ;;
dirty)
    printf 'name="fixture"\n' >settings.toml
    printf 'key:   value\n' >settings.yaml
    printf '#!/bin/sh\necho $1\n' >script.sh
    printf '#!/usr/bin/env zsh\nif then fi\n' >script.zsh
    printf '# Fixture\n\nA dash \342\200\224 here.\n' >README.md
    printf 'trailing   \n' >notes.txt
    cat >.github/workflows/ci.yaml <<'END'
name: CI

on: push

jobs:
    test:
        runs-on: ${{ matrix.os }}
        steps:
            - run: echo test
END
    ;;
action)
    rmdir .github/workflows
    cat >action.yml <<'END'
name: Greet
description: Greets the name given.

inputs:
    name:
        description: Whom to greet
        required: true

runs:
    using: composite
    steps:
        - shell: bash
          env:
              NAME: ${{ inputs.name }}
          run: echo "Hello, $NAME"
END
    cat >.github/dependabot.yml <<'END'
version: 2
updates:
    - package-ecosystem: github-actions
      directory: /
      schedule:
          interval: weekly
END
    ;;
*)
    echo "fixture.sh: unknown kind: $kind" >&2
    exit 2
    ;;
esac

if [[ $kind == collection ]]; then
    cp "$self/package.json" "$self/bun.lock" .
    mkdir -p .config
    printf 'extends = [ "./node_modules/@chewygumxx/tombi-config/tombi.toml" ]\n' \
        >.config/tombi.toml
    printf '"@chewygumxx/prettier-config"\n' >.config/prettierrc.json
fi

git add -A
git commit -q -m fixture
