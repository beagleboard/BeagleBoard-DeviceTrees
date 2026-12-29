#!/bin/bash

# Check the generated files in ./board/, run it after the board scripts.
#
# usage: check.sh [board]...
# example: check.sh pocketbeagle2
#
# Without a board it checks all board scripts which use lib/board.sh:
#
# - style: tools/dt-check-style has to be clean, in strict mode without the rules
#   in ${ignored_rules}
# - *-pinmux.dts: has to compile in place of the -pinmux.dtsi of the board, and all
#   labels have to be in the result
# - PWM overlays: have to apply to the device tree of the board, and enable the PWM
#   at the address in their name
#
# Nothing is changed, all files are built in a temporary directory.

#alignment after "<": the TI files in mainline do not do this
ignored_rules="continuation-alignment"

cd "$(dirname "$0")/.." || exit 1

for tool in cpp dtc fdtget fdtoverlay ; do
	if ! command -v ${tool} > /dev/null ; then
		echo "error: ${tool} is not installed" >&2
		exit 1
	fi
done

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp}"' EXIT

fail () {
	echo "FAIL: $1"
	errors=$((errors + 1))
}

# compile <source> <output> [include directory], same flags as in the Makefile
compile () {
	cpp -nostdinc -Iinclude ${3:+-I"$3"} -Isrc/arm64 -Isrc -undef -D__DTS__ -x assembler-with-cpp -o "$2.tmp" "$1" 2> "$2.log" &&
	dtc -q -@ -O dtb -b 0 -o "$2" "$2.tmp" 2>> "$2.log"
}

check_style () {
	#one file at a time, a file that can not be checked is an error too
	if ! style=$(tools/dt-check-style --mode relaxed "$1" 2>&1) ; then
		fail "$1: style (relaxed)"
		echo "${style}" | head -5
		return
	fi

	#"<file name>.kernel" in /chosen/overlays/ is the name of the overlay, keep it
	style=$(tools/dt-check-style --mode strict "$1" 2>&1 | grep -vE "\[(${ignored_rules})\]" |
		grep -vF "[property-name] property name \"$(basename "$1" .dtso).kernel\"")
	if [ ! "x${style}" = "x" ] ; then
		fail "$1: style (strict), $(echo "${style}" | wc -l) reports"
		echo "${style}" | head -5
	fi
}

check_pinmux () {
	#the board with our file as its -pinmux.dtsi
	mkdir -p ${out}/ti
	cp src/arm64/ti/* ${out}/ti/
	cp ${pinmux} ${out}/ti/${k3name}-pinmux.dtsi

	if ! compile ${out}/ti/${k3name}.dts ${out}/pinmux.dtb ${out} ; then
		fail "${pinmux}: does not compile"
		head -5 ${out}/pinmux.dtb.log
		return
	fi

	#dtc merges two nodes with the same label and name without a warning
	grep -oP '^\t\K[^\s:]+(?=: )' ${pinmux} | sort > ${out}/labels
	if [ ! -s ${out}/labels ] ; then
		fail "${pinmux}: has no labels"
	fi
	repeated=$(uniq -d ${out}/labels | xargs)
	if [ ! "x${repeated}" = "x" ] ; then
		fail "${pinmux}: repeated labels: ${repeated}"
	fi

	fdtget -p ${out}/pinmux.dtb /__symbols__ | sort > ${out}/symbols
	missing=$(comm -23 <(uniq ${out}/labels) ${out}/symbols | xargs)
	if [ ! "x${missing}" = "x" ] ; then
		fail "${pinmux}: labels not in the dtb: ${missing}"
	fi
}

check_overlay () {
	name=$(basename $1 .dtso)
	dtb=${out}/${name}.dtb

	if ! compile $1 ${out}/${name}.dtbo ; then
		fail "$1: does not compile"
		head -5 ${out}/${name}.dtbo.log
		return
	fi
	if ! fdtoverlay -i ${out}/board.dtb -o ${dtb} ${out}/${name}.dtbo 2> ${out}/${name}.log ; then
		fail "$1: does not apply to ${k3name}.dts, is there a label for the pwm?"
		return
	fi

	#<name of the overlay>.<address>.<channel>.<pin>
	value=$(sed -n 's/.*-pwm = "\(.*\)";/\1/p' $1 | tail -1)
	address=$(echo "${value}" | cut -d. -f2)
	if [ ! "x${value%%.*}" = "x${name}" ] ; then
		fail "$1: has the name of another overlay: ${value%%.*}"
	fi

	node=$(sed -n 's/^&\(e[a-z]*[0-9]\) {/\1/p' $1)
	path=$(fdtget ${dtb} /__symbols__ "${node}" 2> /dev/null)
	if [ "x${path}" = "x" ] || [ ! "x${path##*@}" = "x${address}" ] ; then
		fail "$1: address ${address}, but ${node} is ${path}"
		return
	fi
	if [ ! "x$(fdtget ${dtb} ${path} status)" = "xokay" ] ; then
		fail "$1: ${node} is not enabled"
	fi

	#the pwm has to use the pins from this overlay, not some other node
	label=$(grep -oP '^\t\K\w+(?=: )' $1)
	pins=$(fdtget ${dtb} /__symbols__ "${label}" 2> /dev/null)
	if [ "x${pins}" = "x" ] || [ ! "x$(fdtget ${dtb} ${path} pinctrl-0)" = "x$(fdtget ${dtb} ${pins} phandle)" ] ; then
		fail "$1: ${node} does not use the pins of ${label}"
	fi
}

check_board () {
	errors=0
	script="pinmux/$1.sh"
	if ! grep -qs 'lib/board.sh' ${script} ; then
		fail "${script}: not a board script"
		return 1
	fi

	k3name=$(sed -n 's/^k3name="\(.*\)"$/\1/p' ${script})
	pinmux="pinmux/board/$1/$1-pinmux.dts"
	out="${tmp}/$1"
	mkdir -p ${out}

	if [ ! -f ${pinmux} ] ; then
		fail "${pinmux}: missing, run $1.sh first"
		return 1
	fi
	if ! compile src/arm64/ti/${k3name}.dts ${out}/board.dtb ; then
		fail "src/arm64/ti/${k3name}.dts: does not compile"
		head -5 ${out}/board.dtb.log
		return 1
	fi

	check_style ${pinmux}
	check_pinmux

	overlays=0
	for overlay in pinmux/board/$1/*-pwm-*.dtso ; do
		[ -f ${overlay} ] || continue
		overlays=$((overlays + 1))
		check_style ${overlay}
		check_overlay ${overlay}
	done

	if [ ${errors} -gt 0 ] ; then
		echo "$1: ${errors} errors"
		return 1
	fi
	echo "$1: ok, $(wc -l < ${out}/labels) nodes and ${overlays} overlays"
}

boards="$*"
if [ $# -eq 0 ] ; then
	boards=$(grep -l '^source .*lib/board.sh' pinmux/*.sh | xargs -n1 basename -s .sh)
fi

#all boards at the same time, but print the results one after another
for board in ${boards} ; do
	( check_board ${board} > ${tmp}/${board}.result 2>&1 ; echo $? > ${tmp}/${board}.rc ) &
done
wait

result=0
for board in ${boards} ; do
	cat ${tmp}/${board}.result
	[ "x$(cat ${tmp}/${board}.rc)" = "x0" ] || result=1
done
exit ${result}
