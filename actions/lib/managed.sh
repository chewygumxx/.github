#!/usr/bin/env bash
# vim:set expandtab shiftwidth=4 filetype=bash:
# SPDX-License-Identifier: (0BSD OR CC0-1.0)

#
#
# ~chewygumxx/.github.git
# ::: :/actions/lib/managed.sh
#
#

# Usage: managed.sh
#
# Prints "true" when the repository's lockfile resolves
# @chewygumxx/hk-config anywhere in its tree, as a collection places it, and
# "false" otherwise. Such a repository runs hk-config's steps, every linter
# here, shuck from 0.9.0 (see managed-zsh.sh), in its own `check`, with the
# same shared configuration.
# Needs only grep, as detect runs before any tool is installed.

set -euo pipefail

name='@chewygumxx/hk-config'
# Either lockfile may be written compact or indented.
if grep -qE "\"([^\"]*/)?$name\": *\[\"$name@" bun.lock 2>/dev/null ||
    grep -qE "\"(node_modules/[^\"]*/)?node_modules/$name\": *\{" package-lock.json 2>/dev/null; then
    echo true
else
    echo false
fi
