#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/shellcheck.sh
#
#

# Runs shellcheck over the tracked sh, bash, dash and ksh scripts, with the
# repository's own `.shellcheckrc`, or @chewygumxx/shellcheck-config's, as
# @chewygumxx/hk-config's `shellcheck` step does.

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"

args=()
if [[ ! -e .shellcheckrc && ! -e shellcheckrc ]]; then
    shared shellcheck-config
    args=(--rcfile "$shared_dir/config.shellcheckrc")
fi

"$lib/filetype.sh" sh | xargs -0 -r shellcheck "${args[@]}" --
