#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/jactionlint.sh
#
#

# Runs jactionlint over the repository's workflows, composite actions and
# Dependabot configuration, configured as @chewygumxx/hk-config's
# `jactionlint` step configures it. A repository's own
# `.github/jactionlint.yaml` decides the checks; an `.github/actionlint.yaml`
# gets the `correctness` profile, actionlint's checks; any other is checked
# by @chewygumxx/jactionlint-config. ShellCheck checks the `run:` scripts
# with the repository's own rc file, or @chewygumxx/shellcheck-config's.

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"

args=()
if [[ -e .github/jactionlint.yaml || -e .github/jactionlint.yml ]]; then
    # It may extend @chewygumxx/jactionlint-config from node_modules.
    supply jactionlint-config || true
elif [[ -e .github/actionlint.yaml || -e .github/actionlint.yml ]]; then
    args=(--profile correctness)
else
    shared jactionlint-config
    args=(--config-file "$shared_dir/config.yaml")
fi

if [[ -e .shellcheckrc ]]; then
    args+=(--shellcheck-rcfile .shellcheckrc)
elif [[ -e shellcheckrc ]]; then
    args+=(--shellcheck-rcfile shellcheckrc)
else
    shared shellcheck-config
    args+=(--shellcheck-rcfile "$shared_dir/config.shellcheckrc")
fi

jactionlint --color=always "${args[@]}"
