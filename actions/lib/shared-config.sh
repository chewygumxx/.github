#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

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
# lockfile resolves, is checked by its own version instead, as its local
# hooks are.
#
# `shared NAME` sets `shared_dir` to `@chewygumxx/NAME`: the repository's,
# supplied if it has not installed it, or else the actions' own.
#
# `supply NAME` puts `@chewygumxx/NAME`, when the repository declares it,
# into its `node_modules`, which these jobs do not install, so a
# configuration that extends or names it resolves: the version its
# `bun.lock` or `package-lock.json` resolves (see lockfile.mjs; the latest
# without one), fetched from the npm registry, or CGXX_NPM_REGISTRY, and
# checked against the lock's integrity hash. Bun must be on PATH. `supply_package`
# does the same for any package, named in full. Each returns 0 when the
# package is then in place, and 1 when the repository does not declare it;
# any other failure exits. What was created is removed on exit, so a later step in the
# caller's job sees the checkout as it was; this file owns the EXIT trap.

shared_registry=${CGXX_NPM_REGISTRY:-https://registry.npmjs.org}
shared_lib=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
shared_house=$shared_lib/../node_modules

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

# Fails the step with an annotation, whatever the caller's context.
shared_fail() {
    echo "::error::$1" >&2
    exit 1
}

supply() {
    supply_package "@chewygumxx/$1"
}

supply_package() {
    local name=$1
    local dir=node_modules/$name
    local resolved version integrity metadata tarball created tgz digest
    [[ -e $dir ]] && return 0

    # The version the repository's lockfile resolves, wherever a collection
    # places it, or the latest of one only package.json declares.
    local status=0
    resolved=$(bun "$shared_lib/lockfile.mjs" "$name") || status=$?
    case $status in
    0) ;;
    1) return 1 ;;
    *) exit "$status" ;;
    esac
    read -r version integrity <<<"$resolved"
    [[ $integrity == - ]] && integrity=

    # Callers test supply in a condition, where errexit does not apply,
    # so each step that can fail exits itself.
    metadata=$(curl -fsSL --retry 3 "$shared_registry/$name/$version") ||
        shared_fail "$name@$version could not be fetched from $shared_registry"
    tarball=$(jq -er .dist.tarball <<<"$metadata") ||
        shared_fail "$name@$version has no tarball in the registry"
    if [[ -z $integrity ]]; then
        integrity=$(jq -er .dist.integrity <<<"$metadata") ||
            shared_fail "$name@$version has no integrity in the registry"
    fi

    created=$dir
    while [[ ! -e $(dirname "$created") ]]; do
        created=$(dirname "$created")
    done
    tgz=$(mktemp)
    shared_created+=("$created" "$tgz")
    curl -fsSL --retry 3 -o "$tgz" "$tarball" ||
        shared_fail "$name@$version's tarball could not be downloaded"
    # shellcheck disable=SC2312 # Every caller sets pipefail.
    digest=$(openssl dgst -sha512 -binary "$tgz" | base64 -w 0)
    if [[ sha512-$digest != "$integrity" ]]; then
        echo "::error::$name@$version does not match its integrity $integrity" >&2
        exit 1
    fi
    mkdir -p -- "$dir" || shared_fail "$dir could not be made"
    tar -xzf "$tgz" -C "$dir" --strip-components 1 ||
        shared_fail "$name@$version's tarball could not be extracted"
    version=$(jq -er .version "$dir/package.json") ||
        shared_fail "$name@$version's tarball holds no package.json"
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
