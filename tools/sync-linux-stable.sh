#!/bin/bash -e
# SPDX-License-Identifier: MIT
#
# Update Bindings/ from the stable kernel branch this branch follows, and note
# the version in .linux-stable
#
# Usage: tools/sync-linux-stable.sh [-u] [<linux tree>]	(default: ~/linux-src)
#   -u  first fetch the newest version of the stable branch
#
# The files are read from git, the checked out files and branch of the linux
# tree do not matter and are not changed. The sync is only staged, not committed.

stable="linux-7.3.y"

update=
if [ "$1" = "-u" ] ; then
	update=1
	shift
fi

linux="$(realpath -e "${1:-$HOME/linux-src}")"
cd "$(dirname "$(realpath "$0")")/.."

ref="refs/remotes/origin/${stable}"
bindings="Documentation/devicetree/bindings"
synced="Bindings .linux-stable"

# The sync would overwrite these without a way back
if [ -n "$(git status --porcelain -- ${synced})" ] ; then
	echo "Error: commit or drop these changes first:" >&2
	git status --short -- ${synced} >&2
	exit 1
fi

if [ -n "${update}" ] ; then
	echo "Fetching ${stable} in ${linux}"
	git -C "${linux}" fetch origin "+refs/heads/${stable}:${ref}"
fi

# rsync --delete empties Bindings/ when it gets the wrong or no files
if ! git -C "${linux}" cat-file -e "${ref}:${bindings}/writing-schema.rst" 2>/dev/null ; then
	echo "Error: no ${bindings} in origin/${stable} of ${linux}, try -u" >&2
	exit 1
fi

version="$(git -C "${linux}" describe --match 'v[0-9]*' "${ref}")"
echo "Syncing from ${linux} (${stable}: ${version})"

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
git -C "${linux}" archive -o "${tmp}/bindings.tar" "${ref}:${bindings}"
mkdir "${tmp}/bindings"
tar -xf "${tmp}/bindings.tar" -C "${tmp}/bindings"

rsync -rlp --checksum --delete "${tmp}/bindings/" ./Bindings/
echo "${stable}: ${version}" > .linux-stable

git add -A -- ${synced}
if git diff --cached --quiet -- ${synced} ; then
	echo "Already up to date"
	exit 0
fi

git diff --cached --shortstat -- ${synced}
echo
echo "Staged, to commit:"
echo "  git commit -s -m 'sync: Bindings: ${version}' -- ${synced}"
