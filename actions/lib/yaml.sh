#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/yaml.sh
#
#

# Checks formatting of every tracked YAML file with prettier and lints it with
# yamllint, as @chewygumxx/hk-config's `prettier` and `yamllint` steps do. A
# repository's own configuration of either takes precedence; without one,
# they take the house style of @chewygumxx/yamllint-config, and prettier's
# defaults, which @chewygumxx/prettier-config keeps for YAML.

set -euo pipefail

lib=$(cd "$(dirname "$0")" && pwd)

# shellcheck disable=SC2312 # wait checks the substitution's status.
mapfile -d '' files < <("$lib/tracked.sh" '*.yaml' '*.yml')
wait "$!"
((${#files[@]})) || exit 0

# shellcheck source=actions/lib/shared-config.sh
source "$lib/shared-config.sh"

# yamllint reads the repository's `.yamllint` before this.
shared yamllint-config
export YAMLLINT_CONFIG_FILE=$shared_dir/config.yaml

# The repository's `.config/prettierrc.json`, where hk-config's step looks,
# usually names @chewygumxx/prettier-config, which must then resolve, and
# applies to every file. Otherwise prettier finds each file's own
# configuration, as it would locally, and takes its defaults where there is
# none: for YAML, the house style, whose only setting concerns JSONC.
prettier=$shared_house/prettier/bin/prettier.cjs
args=()
if [[ -e .config/prettierrc.json ]]; then
    supply prettier-config || true
    args=(--config .config/prettierrc.json)
fi

status=0
bun "$prettier" --check "${args[@]}" -- "${files[@]}" || status=1
yamllint --strict --format github -- "${files[@]}" || status=1
exit "$status"
