#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/link-tools.sh
#
#

# Usage: link-tools.sh
#
# Links @chewygumxx/hk-config's `tools.toml`, installed in
# `actions/node_modules/`, into `actions/.config/mise/conf.d/`, so mise run
# in `actions/` sees the linters' pins beside `.config/mise/config.toml`'s.
# Made at run time, never committed; see that file.

set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p .config/mise/conf.d
ln -sfn ../../../node_modules/@chewygumxx/hk-config/tools.toml \
    .config/mise/conf.d/40-cgxx-hk.toml
