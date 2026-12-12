#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: GPL-3.0-only

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/yaml.sh
#
#

# Checks formatting of every tracked YAML file with prettier and lints it with
# yamllint, as @chewygumxx/hk-config's `prettier` and `yamllint` steps do. A
# repository's own configuration of either takes precedence; without one,
# they take @chewygumxx/prettier-config and @chewygumxx/yamllint-config.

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
# usually names @chewygumxx/prettier-config, which must then resolve; a
# configuration prettier finds itself is left to it.
prettier=$shared_house/prettier/bin/prettier.cjs
args=()
if [[ -e .config/prettierrc.json ]]; then
    supply prettier-config || true
    args=(--config .config/prettierrc.json)
elif ! bun "$prettier" --find-config-path "${files[0]}" >/dev/null 2>&1; then
    shared prettier-config
    args=(--config "$shared_dir/index.js")
fi

status=0
bun "$prettier" --check "${args[@]}" -- "${files[@]}" || status=1
yamllint --strict --format github -- "${files[@]}" || status=1
exit "$status"
