#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/editorconfig.sh
#
#

# Checks files against `.editorconfig` with editorconfig-checker, configured
# as @chewygumxx/hk-config's `editorconfig` step configures it: by the
# repository's own `.editorconfig-checker.json` or `.ecrc`, or else
# @chewygumxx/editorconfig-checker-config, which leaves indent size to the
# formatters. ARGS adds flags, split on whitespace. With LINT_BASE, only the
# files changed since it are checked (see tracked.sh); named files are
# excluded by the same defaults as the walk.

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"

read -ra args <<<"${ARGS-}"
if [[ ! -e .editorconfig-checker.json && ! -e .ecrc ]]; then
    shared editorconfig-checker-config
    args=(-config "$shared_dir/config.json" "${args[@]}")
fi

if [[ -n ${LINT_BASE-} ]]; then
    "$lib/tracked.sh" | xargs -0 -r editorconfig-checker "${args[@]}" --
else
    editorconfig-checker "${args[@]}"
fi
