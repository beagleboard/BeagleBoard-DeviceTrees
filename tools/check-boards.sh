#!/bin/bash
# SPDX-License-Identifier: MIT
#
# Run dtbs_check and dt_check_style on the boards maintained or tested by Robert
# Nelson
#
# Usage: tools/check-boards.sh [-f] [<board>...]
#   no board   a summary of all boards
#   <board>    all messages of these boards, part of the name is enough
#   -f         first run dt_fix_style, this changes the .dts files, only done for
#              the maintained boards

maintained="
k3-am625-beagleplay
k3-am6254-boneblack-wireless2
k3-am62-pocketbeagle2
k3-am67a-beagley-ai
k3-j721e-beagleboneai64
"

# Only tested, somebody else maintains these: check them, but never fix them
tested="
k3-am625-sancloud-bbe-2
"

boards="${maintained} ${tested}"

cd "$(dirname "$(realpath "$0")")/.." || exit 1

fix=
if [ "$1" = "-f" ] ; then
	fix=1
	shift
fi

details=
if [ $# -gt 0 ] ; then
	details=1
	selected=
	for name in "$@" ; do
		name="$(basename "${name}")"
		match="$(printf '%s\n' ${boards} | grep -F -- "${name%.dt[sb]}")" || {
			echo "Error: no board matches '${name}', use one of:" ${boards} >&2
			exit 2
		}
		selected="${selected} ${match}"
	done
	boards="$(printf '%s\n' ${selected} | sort -u)"
fi

dtbs="$(printf 'src/arm64/ti/%s.dtb ' ${boards})"
run () { make --no-print-directory "$@" DTBS="${dtbs}" 2>&1 ; }
ret=0

if [ -n "${fix}" ] ; then
	fixable="$(printf '%s\n' ${boards} | grep -Fx -f <(printf '%s\n' ${maintained}))"
	for board in ${boards} ; do
		echo "${fixable}" | grep -qFx "${board}" || echo "Not fixing ${board}, it is only tested here"
	done
	if [ -n "${fixable}" ] ; then
		make --no-print-directory dt_fix_style \
			DTBS="$(printf 'src/arm64/ti/%s.dtb ' ${fixable})" 2>&1 || ret=1
	fi
	echo
fi

[ -t 1 ] && echo "Checking, the first run after a sync takes a minute..."
schema="$(run dtbs_check)" || { echo "${schema}" ; echo "Error: dtbs_check failed" ; exit 1 ; }
relaxed="$(run dt_check_style DT_STYLE_MODE=relaxed)" || ret=1
strict="$(run dt_check_style DT_STYLE_MODE=strict)" || ret=1

# The style tool also exits with 1 when Python fails, there is nothing to count then
crash="$(printf '%s\n' "${relaxed}" "${strict}" | grep -A1000 -m1 '^Traceback')"

if [ -n "${details}" ] ; then
	echo "== dtbs_check"
	echo "${schema}" | grep -v 'is up to date\.$'
	echo
	echo "== dt_check_style"
	echo "${strict}"
	echo
fi

count () { echo "$1" | grep -c "^src/arm64/ti/${board}\.$2:" ; }
style () { if [ -n "${crash}" ] ; then echo "-" ; else count "$1" dts ; fi ; }

printf '%-32s %10s %14s %14s\n' "board" "dtbs_check" "style relaxed" "style strict"
for board in ${boards} ; do
	printf '%-32s %10s %14s %14s\n' "${board}" \
		"$(count "${schema}" dtb)" "$(style "${relaxed}")" "$(style "${strict}")"
done

if [ -n "${crash}" ] ; then
	{
		echo
		echo "Error: tools/dt-check-style did not run, the style was not checked:"
		echo "${crash}" | grep -m1 -E '^[A-Za-z_.]+(Error|Exception)'
		case "${crash}" in
		*"No module named 'ruamel"*) echo "Install it with: sudo apt install python3-ruamel.yaml" ;;
		esac
	} >&2
	exit 1
fi

[ ${ret} = 0 ] || echo "Error: dt_fix_style or dt_check_style failed" >&2
exit ${ret}
