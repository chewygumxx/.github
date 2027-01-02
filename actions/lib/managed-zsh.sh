#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/managed-zsh.sh
#
#

# Usage: managed-zsh.sh
#
# Prints the versions of @chewygumxx/hk-config the repository's lockfile
# resolves, comma-separated and sorted, then "true" when it resolves one
# version alone and that one has the zsh step, which runs the lint-zsh
# action's checks (0.9.0 and later), and "false" otherwise, one to a line.
# Nothing on the first line when it resolves none. More than one version
# leaves which one a repository's check runs uncertain, so it is "false":
# the shared CI keeps checking Zsh. bun.lock and package-lock.json are read
# as managed.sh reads them, whatever the order of their entries.

set -euo pipefail

name='@chewygumxx/hk-config'
first='0.9.0'

versions=
if [[ -f bun.lock ]]; then
    versions=$(grep -oE "\"$name@[0-9]+\.[0-9]+\.[0-9]+[^\"]*\"" bun.lock |
        tr -d '"' | sed "s|^$name@||") || true
elif [[ -f package-lock.json ]]; then
    versions=$(jq -r --arg name "$name" '
        .packages // {} | to_entries[]
            | select(.key == "node_modules/\($name)"
                or (.key | endswith("/node_modules/\($name)")))
            | .value.version // empty
        ' package-lock.json 2>/dev/null) || true
fi
versions=$(printf '%s\n' "$versions" | sed '/^$/d' | sort -uV)
count=$(printf '%s\n' "$versions" | sed '/^$/d' | wc -l)

printf '%s\n' "$versions" | paste -sd, -
lowest=
if ((count == 1)); then
    lowest=$(printf '%s\n%s\n' "$first" "${versions%%-*}" | sort -V | head -n 1)
fi
if [[ $lowest == "$first" ]]; then
    echo true
else
    echo false
fi
