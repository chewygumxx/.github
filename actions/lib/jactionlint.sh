#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: GPL-3.0-only

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/jactionlint.sh
#
#

# Runs jactionlint over the repository's workflows, composite actions and
# Dependabot configuration. A repository's own `.github/jactionlint.yaml`
# decides the checks. Without one, a repository that declares
# `@chewygumxx/jactionlint-config` is checked by that, as hk-config's step
# names it, and any other by the `correctness` profile, actionlint's checks,
# which an `.github/actionlint.yaml` of its own may configure. ShellCheck
# checks `run:` scripts with the repository's own rc file, as compose-config
# writes it, and with no rc file otherwise, as actionlint did.

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"

args=()
if [[ -e .github/jactionlint.yaml || -e .github/jactionlint.yml ]]; then
    :
elif [[ ! -e .github/actionlint.yaml && ! -e .github/actionlint.yml ]] &&
    supply jactionlint-config; then
    args=(--config-file node_modules/@chewygumxx/jactionlint-config/config.yaml)
else
    args=(--profile correctness)
fi

if [[ -e .shellcheckrc ]]; then
    args+=(--shellcheck-rcfile .shellcheckrc)
elif [[ -e shellcheckrc ]]; then
    args+=(--shellcheck-rcfile shellcheckrc)
fi

jactionlint --color=always "${args[@]}"
