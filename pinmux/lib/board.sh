#!/bin/bash

# Shared by the board scripts (bbai64.sh, beagley_ai.sh, pocketbeagle2.sh).
#
# A board script sets these, sources this file, then calls board_start, "pin" for
# each ball on the headers, and board_finish:
#
#   board        name of the board, used for ./board/${board}/${board}-*
#   board_url    home page, for the header of the generated file
#   k3name       name of the board .dts, used as prefix of the generated overlays
#   json_dir     directory and file of the SoC in SysConfig, see get_json_pkg.sh
#   json_file
#   package_id   package of the SoC in the json file, see .packages
#   main_iopad   pinctrl macro and node of the main domain
#   main_pmx
#   mcu_iopad    pinctrl macro and node of the mcu/wakeup domain
#   mcu_pmx
#   pwm_nodes    pwm nodes to enable at the end of the generated file
#   pwm_overlays "<label>:<address>" of each pwm to generate overlays for, the label
#                has to exist in the device tree of the board
#   pin_disable  "enable" adds a PIN_DISABLE entry for the other balls on the same header
#                pin to each node, not needed when the board has switches for them

#the json file and ./board/ are next to the board script
cd "$(dirname "$0")" || exit 1

source ./lib/pinmux.sh

file="./board/${board}/${board}"
k3file="./board/${board}/${k3name}"

board_start () {
	mkdir -p ./board/${board}/ || exit 1

	echo "" > ${file}-pins.txt

	cat > ${file}-pinmux.txt <<-EOF
	// SPDX-License-Identifier: GPL-2.0-only OR MIT
	/*
	 * ${board_url}
	 */

	#include <dt-bindings/gpio/gpio.h>

	EOF

	#only the nodes, board_finish sorts them and adds the rest
	: > ${file}-main-pinmux.txt
	: > ${file}-mcu-pinmux.txt
}

# pin <label> <ball> [name]
#
# label: prefix of the node labels, only letters, digits and "_", has to be unique,
#        so a header pin with two balls needs the ball in it
# name:  what the pin is called on the board, used for the overlays, default: label
#        balls with the same name share a header pin, with ${pin_disable} each node
#        of one of them disables the others
pin () {
	if [[ ! "$1" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] ; then
		echo "error: [$1] is not a valid device tree label" >&2
		exit 1
	fi

	pin_labels+=("$1")
	pin_balls+=("$2")
	pin_names+=("${3:-$1}")
}

# pin_group <label> <node label>...
#
# One node with the pads of other generated nodes, for pins which are always used
# together. It replaces these nodes, but they can be in more than one group. Only the
# RX nodes of the UARTs are kept, for a receiver which does not need TX. A CAN or
# SPI pin is never useful alone, it only gets a node in a group. The pads have to be in
# the same domain (main or mcu).
pin_group () {
	if [[ ! "$1" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] ; then
		echo "error: [$1] is not a valid device tree label" >&2
		exit 1
	fi

	pin_groups+=("$*")
}

# generate one group, called when the nodes of all pins are written
generate_group () {
	local group="$1" core member pads all_pads
	shift

	for core in main mcu ; do
		if grep -q "^	$1: " ${file}-${core}-pinmux.txt ; then
			break
		fi
	done

	for member in "$@" ; do
		pads=$(sed -n "/^	${member}: /,/^	};/{/IOPAD(/p}" ${file}-${core}-pinmux.txt)
		if [ "x${pads}" = "x" ] ; then
			echo "error: ${group}: no node ${member} in the ${core} domain" >&2
			exit 1
		fi
		all_pads+="${pads}"$'\n'
	done

	{
		echo "	${group}: $(echo ${group,,} | sed 's/_/-/g')-pins {"
		echo "		pinctrl-single,pins = <"
		echo -n "${all_pads}"
		echo "		>;"
		echo "	};"
		echo ""
	} >> ${file}-${core}-pinmux.txt
}

# remove the nodes which are in a group, but not RX, called when all groups are written
remove_grouped_nodes () {
	local group member

	for group in "${pin_groups[@]}" ; do
		for member in ${group#* } ; do
			[[ "${member}" == *_rxd ]] && continue
			sed -i "/^	${member}: /,/^$/d" ${file}-main-pinmux.txt ${file}-mcu-pinmux.txt
		done
	done

	#the CAN and SPI pins which are not in a group
	sed -i "/^	[A-Za-z0-9_]*_mcan[0-9]*_[rt]x: /,/^$/d" ${file}-main-pinmux.txt ${file}-mcu-pinmux.txt
	sed -i "/^	[A-Za-z0-9_]*_spi[0-9]*_\(clk\|cs[0-9]\|d[0-9]\): /,/^$/d" ${file}-main-pinmux.txt ${file}-mcu-pinmux.txt
}

# generate one pin, called when all pins are known, to find the shared ones
generate_pin () {
	label="${pin_labels[$1]}"
	ball="${pin_balls[$1]}"
	sch="${pin_names[$1]}"

	shared_balls=""
	if [ "x${pin_disable}" = "xenable" ] ; then
		for other in "${!pin_labels[@]}" ; do
			if [ ! "x${other}" = "x$1" ] && [ "x${pin_names[${other}]}" = "x${sch}" ] ; then
				shared_balls="${shared_balls} ${pin_balls[${other}]}"
			fi
		done
	fi

	find_pin
}

# sort_nodes <file>
#
# Print the nodes sorted by name, numbers by value (2 before 10), this is the order
# "dt-check-style --mode strict" wants. The nodes are separated by a blank line.
sort_nodes () {
	awk 'BEGIN { RS = "" } {
		name = $2
		key = ""
		while (match(name, /[0-9]+/)) {
			key = key substr(name, 1, RSTART - 1) sprintf("\001%010d", substr(name, RSTART, RLENGTH))
			name = substr(name, RSTART + RLENGTH)
		}
		gsub(/\n/, "\002")
		print key name "\003" $0
	}' "$1" | LC_ALL=C sort -s -t $'\003' -k1,1 | cut -d $'\003' -f2- | sed '$!G' | tr '\002' '\n'
}

# remove overlays from an earlier run, which are not generated anymore
remove_old_overlays () {
	for overlay in ${k3file}-pwm-*.dtso ; do
		if [ -f "${overlay}" ] && [[ ! " ${written_overlays[*]} " == *" ${overlay} "* ]] ; then
			echo "removed old overlay: ${overlay}"
			rm "${overlay}"
		fi
	done
}

# list the signals without a rule in find_pin, as "<count> <kind of signal>"
print_unknown_signals () {
	if [ ${#unknown_signals[@]} -eq 0 ] ; then
		return
	fi
	echo "no nodes for these ${#unknown_signals[@]} signals, there is no rule for them in lib/pinmux.sh:"
	printf '%s\n' "${unknown_signals[@]}" | sed -E 's/^(((MCU|WKUP|PRG?)[0-9]*_)?(I3C|[A-Z]+)).*/\1/' | sort | uniq -c | sort -k1,1nr -k2
}

board_finish () {
	for pin_index in "${!pin_labels[@]}" ; do
		generate_pin ${pin_index}
	done
	for group in "${pin_groups[@]}" ; do
		generate_group ${group}
	done

	repeated=$(grep -ohP '^\t\K\w+(?=: )' ${file}-main-pinmux.txt ${file}-mcu-pinmux.txt | sort | uniq -d)
	if [ ! "x${repeated}" = "x" ] ; then
		echo "error: repeated labels:" ${repeated} >&2
		exit 1
	fi

	remove_grouped_nodes

	{
		cat ${file}-pinmux.txt
		echo "&${main_pmx} {"
		sort_nodes ${file}-main-pinmux.txt
		echo "};"
		echo ""
		echo "&${mcu_pmx} {"
		sort_nodes ${file}-mcu-pinmux.txt
		echo "};"
	} > ${file}-pinmux.dts

	for node in ${pwm_nodes} ; do
		printf "\n&${node} {\n\tstatus = \"okay\";\n};\n" >> ${file}-pinmux.dts
	done

	rm ${file}-pinmux.txt ${file}-main-pinmux.txt ${file}-mcu-pinmux.txt

	remove_old_overlays
	print_unknown_signals
}
