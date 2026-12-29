#!/bin/bash -e
# SPDX-License-Identifier: MIT
#
# Update everything that is an unmodified copy from linux-next:
#   Bindings/             Documentation/devicetree/bindings/
#   tools/dt-check-style  scripts/dtc/dt-check-style
# and note the version they came from in .linux-next
#
# Usage: tools/sync-linux-next.sh [-u] [<linux-next tree>]	(default: ~/linux-next)
#   -u  first update the linux-next tree to the newest origin/master
#
# The changes are only staged, not committed.

update=
if [ "$1" = "-u" ] ; then
	update=1
	shift
fi

next="$(realpath -e "${1:-$HOME/linux-next}")"
cd "$(dirname "$(realpath "$0")")/.."

bindings="Documentation/devicetree/bindings"
style="scripts/dtc/dt-check-style"
synced="Bindings tools/dt-check-style .linux-next"

# rsync --delete empties Bindings/ when pointed at the wrong directory
for file in localversion-next "${bindings}/writing-schema.rst" "${style}" ; do
	if [ ! -s "${next}/${file}" ] ; then
		echo "Error: ${next} is not a linux-next tree, ${file} is missing" >&2
		exit 1
	fi
done

# The sync would overwrite these without a way back
if [ -n "$(git status --porcelain -- ${synced})" ] ; then
	echo "Error: commit or drop these changes first:" >&2
	git status --short -- ${synced} >&2
	exit 1
fi

# linux-next is rebuilt for every release, 'git pull' would merge the old one
# with the new one: move master over instead. Other branches are left alone.
if [ -n "${update}" ] ; then
	if [ -n "$(git -C "${next}" status --porcelain --untracked-files=no)" ] ; then
		echo "Error: ${next} has uncommitted changes" >&2
		exit 1
	fi
	# fine when master is, or once was, what origin had: no commits of your own
	if [ "$(git -C "${next}" merge-base --fork-point origin/master master)" != \
	     "$(git -C "${next}" rev-parse master)" ] ; then
		echo "Error: master in ${next} has local commits, to drop them:" >&2
		echo "  git -C ${next} checkout -B master origin/master" >&2
		exit 1
	fi
	echo "Updating ${next}"
	git -C "${next}" fetch origin
	git -C "${next}" checkout --quiet -B master origin/master
fi

version="$(sed 's/^-//' "${next}/localversion-next")"
echo "Syncing from ${next} (${version})"

rsync -a --delete "${next}/${bindings}/" ./Bindings/
rsync -a "${next}/${style}" ./tools/
echo "linux-next: ${version}" > .linux-next

git add -A -- ${synced}
if git diff --cached --quiet -- ${synced} ; then
	echo "Already up to date"
	exit 0
fi

git diff --cached --stat=100 -- ${synced}

# Newer rules may find something in boards that were fine before
make --no-print-directory dt_check_style DT_STYLE_MODE=relaxed || \
	echo "Warning: the boards need fixes for the new dt-check-style" >&2

echo
echo "Staged, to commit:"
echo "  git commit -s -m 'sync: linux-next: ${version}' -- ${synced}"
