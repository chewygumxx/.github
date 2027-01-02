#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/tombi.sh
#
#

# Checks formatting and lints every tracked TOML file with tombi, offline, as
# @chewygumxx/hk-config's `tombi` step does. tombi has no option naming a
# configuration file, but it falls back to a user-level one under
# `XDG_CONFIG_HOME`: a scratch one, linked to @chewygumxx/tombi-config. A
# configuration in the repository, which may extend that package, still
# takes precedence.

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)

# shellcheck disable=SC2312 # wait checks the substitution's status.
mapfile -d '' files < <("$lib/tracked.sh" '*.toml')
wait "$!"
((${#files[@]})) || exit 0

# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"
shared tombi-config

XDG_CONFIG_HOME=$(mktemp -d)
shared_scratch "$XDG_CONFIG_HOME"
mkdir -- "$XDG_CONFIG_HOME/tombi"
ln -s -- "$shared_dir/tombi.toml" "$XDG_CONFIG_HOME/tombi/config.toml"
export XDG_CONFIG_HOME

status=0
tombi format --check --diff --offline -- "${files[@]}" || status=1
tombi lint --error-on-warnings --offline -- "${files[@]}" || status=1
exit "$status"
