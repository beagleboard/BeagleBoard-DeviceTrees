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
#   gpio_pulls   "enable" adds pull-up (_pu) and pull-down (_pd) nodes for each gpio

source $(dirname "$0")/lib/pinmux.sh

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

	echo "&${main_pmx} {" > ${file}-main-pinmux.txt

	echo "};" > ${file}-mcu-pinmux.txt
	echo "" >> ${file}-mcu-pinmux.txt
	echo "&${mcu_pmx} {" >> ${file}-mcu-pinmux.txt
}

# pin <label> <ball> [name]
#
# label: prefix of the node labels, has to be unique, so a header pin with two
#        balls needs the ball in it
# name:  what the pin is called on the board, used for the overlays, default: label
pin () {
	label="$1"
	ball="$2"
	sch="${3:-$1}"
	find_pin
}

board_finish () {
	cat ${file}-pinmux.txt ${file}-main-pinmux.txt ${file}-mcu-pinmux.txt > ${file}-pinmux.dts
	echo "};" >> ${file}-pinmux.dts
	echo "" >> ${file}-pinmux.dts

	separator=""
	for node in ${pwm_nodes} ; do
		printf "${separator}&${node} {\n\tstatus = \"okay\";\n};\n" >> ${file}-pinmux.dts
		separator="\n"
	done

	rm ${file}-pinmux.txt ${file}-main-pinmux.txt ${file}-mcu-pinmux.txt
}
