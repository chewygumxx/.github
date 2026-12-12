#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: GPL-3.0-only

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/shared-config.sh
#
#

# Sourced, from the root of the calling repository's checkout:
#
#   source "$lib/shared-config.sh"
#   shared shellcheck-config
#   rcfile=$shared_dir/config.shellcheckrc
#
# The house configuration is chewygumxx/shared-config's, never a copy. The
# actions pin its packages in `actions/package.json`, which
# `setup-tools.sh` installs beside them. A repository that declares one of
# them itself, in `package.json` directly or through a collection its
# `bun.lock` resolves, is checked by its own version instead, as its local
# hooks are.
#
# `shared NAME` sets `shared_dir` to `@chewygumxx/NAME`: the repository's,
# supplied if it has not installed it, or else the actions' own.
#
# `supply NAME` puts `@chewygumxx/NAME`, when the repository declares it,
# into its `node_modules`, which these jobs do not install, so a
# configuration that extends or names it resolves: the version its
# `bun.lock` resolves (the latest without one), fetched from the npm
# registry and checked against the lock's integrity hash. `supply_package`
# does the same for any package, named in full. Each returns 0 when the
# package is then in place, and 1 when the repository does not declare it;
# any other failure exits. What was created is removed on exit, so a later step in the
# caller's job sees the checkout as it was; this file owns the EXIT trap.

shared_registry=https://registry.npmjs.org
shared_house=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/node_modules

shared_created=()
# shellcheck disable=SC2329 # Invoked by the trap.
shared_cleanup() {
    if ((${#shared_created[@]})); then
        rm -rf -- "${shared_created[@]}"
    fi
}
trap shared_cleanup EXIT

# Removes the path given on exit, for a caller's scratch files.
shared_scratch() {
    shared_created+=("$1")
}

supply() {
    supply_package "@chewygumxx/$1"
}

supply_package() {
    local name=$1
    local dir=node_modules/$name
    local entry version integrity metadata tarball created tgz digest
    [[ -e $dir ]] && return 0
    [[ -f package.json ]] || return 1

    # One line per package: "name": ["name@version", "", {...}, "sha512-..."]
    # A package the lock resolves is declared through a collection, if not
    # in package.json itself.
    entry=$(grep -m 1 -F "    \"$name\": [\"$name@" bun.lock 2>/dev/null || true)
    if [[ -z $entry ]]; then
        jq -e --arg name "$name" \
            '(.dependencies // {}) + (.devDependencies // {}) | has($name)' \
            package.json >/dev/null || return 1
    fi
    if [[ -n $entry ]]; then
        version=$(sed -E 's/^[^[]*\["[^"]*@([^"@]+)".*/\1/' <<<"$entry")
        integrity=$(grep -oE '"sha512-[A-Za-z0-9+/=]+"' <<<"$entry")
        integrity=${integrity//\"/}
    else
        version=latest
    fi

    metadata=$(curl -fsSL --retry 3 "$shared_registry/$name/$version")
    tarball=$(jq -r .dist.tarball <<<"$metadata")
    integrity=${integrity:-$(jq -r .dist.integrity <<<"$metadata")}

    created=$dir
    while [[ ! -e $(dirname "$created") ]]; do
        created=$(dirname "$created")
    done
    tgz=$(mktemp)
    shared_created+=("$created" "$tgz")
    curl -fsSL --retry 3 -o "$tgz" "$tarball"
    # shellcheck disable=SC2312 # Every caller sets pipefail.
    digest=$(openssl dgst -sha512 -binary "$tgz" | base64 -w 0)
    if [[ sha512-$digest != "$integrity" ]]; then
        echo "::error::$name@$version does not match its integrity $integrity" >&2
        exit 1
    fi
    mkdir -p -- "$dir"
    tar -xzf "$tgz" -C "$dir" --strip-components 1
    version=$(jq -r .version "$dir/package.json")
    echo "Supplied $name@$version from the npm registry"
}

shared_dir=
# shellcheck disable=SC2034 # The scripts that source this file read it.
shared() {
    if supply "$1"; then
        shared_dir=$PWD/node_modules/@chewygumxx/$1
    else
        shared_dir=$shared_house/@chewygumxx/$1
    fi
}
