#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/setup-tools.sh
#
#

# Usage: setup-tools.sh [TOOL...]
#
# Installs the shared configuration packages `actions/package.json` pins,
# then the named tools at the versions pinned by `actions/mise.toml` and
# @chewygumxx/hk-config's `tools.toml`, and puts their bin directories on
# the job's PATH. Later steps then run them from the calling repository's
# checkout, where mise would otherwise resolve that repository's own
# configuration instead. Bun is always installed, and on PATH.

set -euo pipefail

cd "$(dirname "$0")/.."
export MISE_TRUSTED_CONFIG_PATHS=$PWD

mise install bun
mise exec bun -- bun ci --ignore-scripts --silent

# Made here rather than committed; see mise.toml.
mkdir -p .config/mise/conf.d
ln -sfn ../../../node_modules/@chewygumxx/hk-config/tools.toml \
    .config/mise/conf.d/40-cgxx-hk.toml

if (($#)); then
    mise install "$@"
fi
# shellcheck disable=SC2154 # The runner sets GITHUB_PATH.
mise bin-paths bun "$@" >>"$GITHUB_PATH"
