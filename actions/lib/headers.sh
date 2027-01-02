#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/headers.sh
#
#

# Usage: headers.sh [verify|update]
#
# Checks, or rewrites, the repository and path header lines of the tracked
# files with sync-header-metadata: the repository's own, at the version its
# `bun.lock` resolves, so CI writes what its `headers` lint step expects, or
# else the version `actions/package.json` pins.

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"

bin=node_modules/sync-header-metadata/bin/sync-header-metadata.js
if supply_package sync-header-metadata; then
    bin=$PWD/$bin
else
    bin=$shared_house/sync-header-metadata/bin/sync-header-metadata.js
fi

bun "$bin" --mode "${1:-update}"
