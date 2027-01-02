#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/emdash.sh
#
#

# Fails on any em dash (U+2014) in a tracked text file, annotating each one,
# with @chewygumxx/hk-config's `cgxx-lint-emdash`, which its `emdash` step
# runs. With LINT_BASE, only the files changed since it are searched (see
# tracked.sh).

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"

# The repository's own hk-config, as its emdash step runs it, or the actions'.
shared hk-config
"$lib/tracked.sh" | xargs -0 -r "$shared_dir/bin/cgxx-lint-emdash"
