#!/bin/bash

# Look up one ball of ${package_id} in ${json_file}, with a single jq call.
#
# The SysConfig data links everything by id:
#   .packages[package_id].packagePin[] -> the entry with our "ball", has a devicePinID
#   .devicePins[devicePinID]           -> name of the pad
#   .pinCommonInfos[devicePinID]       -> register offset and the list of pin modes
#
# Prints one line for the pad, then one line for each pin mode. The fields are
# separated by the "unit separator" character, as some of them are empty.
# Any problem is an error, so we never continue with the data of another pin.
lookup_ball () {
	jq -r --arg pkg "${package_id}" --arg ball "${ball}" '
		def need($what): if . == null then error("ball \($ball): no \($what)") else . end;
		def fields: map(. // "" | tostring) | join("\u001f");

		. as $soc
		| (.packages[$pkg] | need("package \($pkg)")) as $package
		| [$package.packagePin | to_entries[] | select(.value.ball == $ball)] as $found
		| if ($found | length) != 1 then
			error("ball \($ball): found \($found | length) times in package \($pkg) (\($package.name))")
		  else . end
		| $found[0].value as $pin
		| ($soc.devicePins[$pin.devicePinID].name | need("devicePins name")) as $name
		| ($soc.pinCommonInfos[$pin.devicePinID] | need("pinCommonInfos")) as $info
		| ($info.pinModeInfo // []) as $modes
		| ([$found[0].key, $pin.devicePinID, $pin.ball, $pin.powerDomainID, $name,
		    $info.controlRegisterOffset, $info.pupdStateDuringHHV, $info.pupdStateAfterHHV] | fields),
		  ($modes[]
		    | [(.interfaceName | need("interfaceName")),
		       (.signalName | need("signalName") | gsub("\\["; "_") | gsub("\\]"; "")),
		       (.mode | need("mode")),
		       .ioDir] | fields)
	' "${json_file}"
}

# get_iopad_offset <controlRegisterOffset>, as used by the IOPAD macros, in lowercase
get_iopad_offset () {
	local offset="${1,,}"
	if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
		echo "0x${offset:3}"
	else
		echo "${offset}"
	fi
}

# get_shared_pins <core> <ball>...
#
# Print a PIN_DISABLE entry in gpio mode for each ball which is on the same header
# pin as the current one, so only one of them can drive the pin.
#
# A node can only have the pads of one pin controller, so a ball in the other
# domain (main or mcu) is left out.
get_shared_pins () {
	local core="$1" ball data line id name cro signal mode rest shared_core shared_iopad
	shift

	for ball in "$@" ; do
		data=$(lookup_ball) || return 1

		IFS=$'\x1f' read -r id id id id name cro rest <<< "${data%%$'\n'*}"

		shared_core=""
		while IFS=$'\x1f' read -r id signal mode rest ; do
			case "${signal}" in
			GPIO*)
				shared_core="main"
				shared_iopad="${main_iopad}"
				break
			;;
			MCU_GPIO*|WKUP_GPIO*)
				shared_core="mcu"
				shared_iopad="${mcu_iopad}"
				break
			;;
			esac
		done <<< "${data#*$'\n'}"

		if [ "x${shared_core}" = "x" ] ; then
			echo "error: ball [${ball}] shares a header pin, but has no gpio mode" >&2
			return 1
		fi

		if [ "x${shared_core}" = "x${core}" ] ; then
			echo "			${shared_iopad}($(get_iopad_offset ${cro}), PIN_DISABLE, ${mode}) /* (${ball}) ${name}.${signal} */"
		fi
	done
}

# Print the address of ${pwm_node} from the ${pwm_overlays} list of the board
# script, or nothing when it is not in there.
get_pwm_address () {
	for pwm_entry in ${pwm_overlays} ; do
		if [ "x${pwm_entry%%:*}" = "x${pwm_node}" ] ; then
			echo "${pwm_entry#*:}"
		fi
	done
}

echo_pwm_prefix () {
	#keep the year of an existing overlay, so it only changes when the pins do
	local year
	year=$(sed -n 's/^ \* Copyright (C) \([0-9]*\) .*/\1/p' ${pwm_overlay_file} 2> /dev/null)

	echo "// SPDX-License-Identifier: GPL-2.0-only OR MIT" > ${pwm_overlay_file}
	echo "/*" >> ${pwm_overlay_file}
	echo " * DT Overlay for ${sch} connections within the expansion header." >> ${pwm_overlay_file}
	echo " *" >> ${pwm_overlay_file}
	echo " * Copyright (C) ${year:-$(date +%Y)} OpenBeagle BeagleBoard.org Foundation" >> ${pwm_overlay_file}
	echo " */" >> ${pwm_overlay_file}
	echo "" >> ${pwm_overlay_file}
	echo "/dts-v1/;" >> ${pwm_overlay_file}
	echo "/plugin/;" >> ${pwm_overlay_file}
	echo "" >> ${pwm_overlay_file}
	echo "#include <dt-bindings/gpio/gpio.h>" >> ${pwm_overlay_file}
	echo "#include \"ti/k3-pinctrl.h\"" >> ${pwm_overlay_file}
	echo "" >> ${pwm_overlay_file}
	echo "/*" >> ${pwm_overlay_file}
	echo " * Helper to show loaded overlays under: /proc/device-tree/chosen/overlays/" >> ${pwm_overlay_file}
	echo "*/" >> ${pwm_overlay_file}
	echo "&{/chosen} {" >> ${pwm_overlay_file}
	echo "	overlays {" >> ${pwm_overlay_file}
}

# the other balls on this header pin, see get_shared_pins
echo_shared_pins () {
	if [ "x${core}" = "xmain" ] && [ ! "x${shared_main}" = "x" ] ; then
		echo "${shared_main}"
	fi
	if [ "x${core}" = "xmcu" ] && [ ! "x${shared_mcu}" = "x" ] ; then
		echo "${shared_mcu}"
	fi
}

# write one pinctrl node for the current ball and mode of find_pin
echo_pinmux_node () {
	signal="${interface}"
	if [ ! "x${mode_a}" = "x0" ] ; then
		signal="${interface}.${name_a}"
	fi

	echo "	${label}_${typeu}: ${labela}-${type}-pins {" >> ${file}-${core}-pinmux.txt
	echo "		pinctrl-single,pins = <" >> ${file}-${core}-pinmux.txt
	echo "			${iopad}(${cro_aa}, ${PIN_a}, ${mode_a}) /* (${found_ball_a}) ${signal} */" >> ${file}-${core}-pinmux.txt
	echo_shared_pins >> ${file}-${core}-pinmux.txt
	echo "		>;" >> ${file}-${core}-pinmux.txt
	echo "	};" >> ${file}-${core}-pinmux.txt
	echo "" >> ${file}-${core}-pinmux.txt
}

find_pin () {
	echo "##################"
	echo "${label}"
	echo "##################" >> ${file}-pins.txt
	echo "${label}" >> ${file}-pins.txt

	if ! pin_data=$(lookup_ball) ; then
		echo "error: ${label}: lookup of ball [${ball}] in ${json_file} failed" >&2
		exit 1
	fi
	mapfile -t pin_lines <<< "${pin_data}"

	IFS=$'\x1f' read -r number found_devicePinID_a found_ball_a found_powerDomainID_a PinID_a cro_a pupdStateDuringHHV_a pupdStateAfterHHV_a <<< "${pin_lines[0]}"

	echo "debug-${ball}-${found_ball_a}-${number}"
	echo "debug-${ball}-${found_ball_a}-${number}" >> ${file}-pins.txt
	echo "devicePinID_a=${found_devicePinID_a},ball_a=${found_ball_a},powerDomainID_a=${found_powerDomainID_a}"
	echo "devicePinID_a=${found_devicePinID_a},ball_a=${found_ball_a},powerDomainID_a=${found_powerDomainID_a}" >> ${file}-pins.txt
	echo "name_a=${PinID_a}" >> ${file}-pins.txt
	echo "controlRegisterOffset_a=${cro_a}" >> ${file}-pins.txt
	if [ ! "x${pupdStateDuringHHV_a}" = "x" ] ; then
		echo "pupdStateDuringHHV_a=${pupdStateDuringHHV_a}" >> ${file}-pins.txt
	fi
	if [ ! "x${pupdStateAfterHHV_a}" = "x" ] ; then
		echo "pupdStateAfterHHV_a=${pupdStateAfterHHV_a}" >> ${file}-pins.txt
	fi

	#set by generate_pin, empty without ${pin_disable} or when the ball is alone
	if ! shared_main=$(get_shared_pins main ${shared_balls}) || ! shared_mcu=$(get_shared_pins mcu ${shared_balls}) ; then
		echo "error: ${label}: lookup of the shared balls [${shared_balls}] failed" >&2
		exit 1
	fi

	#used in the comments, replaced by the mode 0 signal when there is one
	interface=${PinID_a}

	for pin_line in "${pin_lines[@]:1}"
	do
		IFS=$'\x1f' read -r interface_a name_a mode_a ioDir_a <<< "${pin_line}"
		echo ${label}:${interface_a}:${found_ball_a}:${name_a}:${mode_a}:${ioDir_a}: >> ${file}-pins.txt

		if [ "x${mode_a}" = "x0" ] ; then
			interface=${name_a}
		fi

		iopad="${main_iopad}"
		PIN_a="PIN_INPUT"
		unset type
		core="main"
		print_dts="enable"
		unset pwm_node

		echo "Testing [${name_a}]"
		case "${name_a}" in
		AUDIO*|CP_*|EHRPWM_TZn_IN*|GPMC*|MAIN*|MCASP*|TRC*)
			unset print_dts
		;;
		#only useful with many other pins and a driver: display, camera, ethernet, memory
		MDIO*|MMC*|OSPI*|RGMII*|RMII*|VOUT*|VPFE*|PRG*_RGMII*)
			unset print_dts
		;;
		#an overlay needs all pins of these together
		EQEP*)
			unset print_dts
		;;
		#analog inputs, the .dts of the board already sets all of these in one node
		MCU_ADC*)
			unset print_dts
		;;
		#internal functions of the PRU
		PR*_ECAP*|PR*_IEP*|PRG*_PWM*|PR*_UART*)
			unset print_dts
		;;
		#clocks, sync and trigger signals
		CLKOUT*|CPTS*|EHRPWM*_SOC*|EHRPWM*_SYNC*|EXT_REFCLK*|MCU_EXT_REFCLK*|MCU_OBSCLK*|MCU_SYSCLKOUT*|OBSCLK*|SYNC*_OUT|SYSCLKOUT*)
			unset print_dts
		;;
		#other buses, and the modem lines of the UARTs
		I3C*|MLB*|USB*|UART*_DCDn|UART*_DSRn|UART*_DTRn|UART*_RIn|WKUP_UART*_*TSn)
			unset print_dts
		;;
		I2C*)
			PIN_a="PIN_INPUT_PULLUP"
			type="i2c"
		;;
		ECAP[0-2]_IN_APWM_OUT)
			PIN_a="PIN_OUTPUT"
			type="pwm-ecap"
			pwm_node="ecap${name_a:4:1}"
			pwm_export="0"
		;;
		#PWM output of a main timer, with ti,omap-dmtimer-pwm, not tested yet. There is no
		#pwm_node, an overlay has to add the pwm and select the timer
		TIMER_IO[0-9])
			PIN_a="PIN_OUTPUT"
			type="pwm-timer"
		;;
		EHRPWM[0-5]_[AB])
			PIN_a="PIN_OUTPUT"
			type="pwm"
			pwm_node="epwm${name_a:6:1}"
			pwm_export="0"
			if [ "x${name_a: -1}" = "xB" ] ; then
				pwm_export="1"
			fi
		;;
		GPIO*)
			type="gpio"
			;;
		MCAN*_TX)
			PIN_a="PIN_OUTPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
		;;
		MCAN*_RX)
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
		;;
		MCU_MCAN*_TX)
			iopad="${mcu_iopad}"
			PIN_a="PIN_OUTPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			core="mcu"
		;;
		MCU_MCAN*_RX)
			iopad="${mcu_iopad}"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			core="mcu"
		;;
		MCU_GPIO*)
			iopad="${mcu_iopad}"
			type="gpio"
			core="mcu"
		;;
		MCU_I2C*_S*|WKUP_I2C*_S*)
			iopad="${mcu_iopad}"
			PIN_a="PIN_INPUT_PULLUP"
			type="i2c"
			core="mcu"
		;;
		#the direction of D0 and D1 is set in the driver, PIN_INPUT works for both
		SPI*_CS*)
			PIN_a="PIN_OUTPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
		;;
		SPI*)
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
		;;
		MCU_SPI*_CS*)
			iopad="${mcu_iopad}"
			PIN_a="PIN_OUTPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			core="mcu"
		;;
		MCU_SPI*)
			iopad="${mcu_iopad}"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			core="mcu"
		;;
		MCU_TIMER*)
			unset print_dts
		;;
		MCU_UART*_*TSn)
			unset print_dts
		;;
		OLDI0_*)
			unset print_dts
		;;
		PR*_PRU0_GPI*)
			type="pru0in"
		;;
		PR*_PRU0_GPO*)
			type="pru0out"
			PIN_a="PIN_OUTPUT"
		;;
		PR*_PRU1_GPI*)
			type="pru1in"
		;;
		PR*_PRU1_GPO*)
			type="pru1out"
			PIN_a="PIN_OUTPUT"
		;;
		UART*_TXD)
			PIN_a="PIN_OUTPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
		;;
		UART*_RXD)
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
		;;
		UART*_*TSn)
			unset print_dts
		;;
		WKUP_DMTIMER*|WKUP_TIMER_IO*)
			unset print_dts
		;;
		WKUP_GPIO*)
			iopad="${mcu_iopad}"
			type="gpio"
			core="mcu"
		;;
		WKUP_UART*_TXD)
			iopad="${mcu_iopad}"
			PIN_a="PIN_OUTPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			core="mcu"
		;;
		WKUP_UART*_RXD)
			iopad="${mcu_iopad}"
			PIN_a="PIN_INPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			core="mcu"
		;;
		esac

		#board_finish prints these, it is easy to miss one on a new board
		if [ "x${print_dts}" = "xenable" ] && [ "x${type}" = "x" ] ; then
			unknown_signals+=("${name_a}")
		fi

		#pads without a pinmux register (USB, DDR, ...) have the offset "NOT FOUND"
		if [ "x${print_dts}" = "xenable" ] && [ ! "x${type}" = "x" ] && [[ ! "${cro_a}" =~ ^0x[0-9A-Fa-f]+$ ]] ; then
			echo "error: ${label}: ball [${ball}] ${name_a} has no register offset [${cro_a}]" >&2
			exit 1
		fi

		if [ "x${print_dts}" = "xenable" ] ; then
			echo "${name_a}"
			#node names are lowercase with "-", only the label keeps the capitals
			labela=$(echo ${label,,} | sed 's/_/-/g' || true)
			cro_aa="$(get_iopad_offset ${cro_a})"
			typeu=$(echo ${type} | sed 's/-/_/g' || true)
			gpio_sch=$(echo ${sch} | awk '{print tolower($0)}' || true)

			#only for the pwm nodes listed by the board, the others have no label
			pwm_address=$(get_pwm_address)
			if [ ! "x${pwm_address}" = "x" ] ; then
				k3gpio=$(echo ${sch} | awk '{print tolower($0)}' || true)
				pwm_overlay_file="${k3file}-pwm-${pwm_node}-${k3gpio}.dtso"
				pwm_overlay_prefix="$(basename ${pwm_overlay_file} .dtso)"
				echo_pwm_prefix
				written_overlays+=("${pwm_overlay_file}")
				#this is the file name of the overlay, so keep any "_" in it
				echo "		${pwm_overlay_prefix}.kernel = __TIMESTAMP__;" >> ${pwm_overlay_file}
				#other property names only have lowercase, digits and "-", the overlays
				#in src/ still have the older names with "." and "_"
				if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
					echo "		${labela}-${pwm_address}-pwm = \"${pwm_overlay_prefix}.${pwm_address}.${pwm_export}.${sch}\";" >> ${pwm_overlay_file}
				fi
				echo "		${gpio_sch//_/-}-${pwm_address}-pwm = \"${pwm_overlay_prefix}.${pwm_address}.${pwm_export}.${sch}\";" >> ${pwm_overlay_file}
				echo "	};" >> ${pwm_overlay_file}
				echo "};" >> ${pwm_overlay_file}
				echo "" >> ${pwm_overlay_file}
				echo "&main_pmx0 {" >> ${pwm_overlay_file}
				echo "	${label}_${typeu}: ${labela}-${type}-pins {" >> ${pwm_overlay_file}
				echo "		pinctrl-single,pins = <" >> ${pwm_overlay_file}
				if [ "x${mode_a}" = "x0" ] ; then
					echo "			${iopad}(${cro_aa}, ${PIN_a}, ${mode_a}) /* (${found_ball_a}) ${interface} */" >> ${pwm_overlay_file}
				else
					echo "			${iopad}(${cro_aa}, ${PIN_a}, ${mode_a}) /* (${found_ball_a}) ${interface}.${name_a} */" >> ${pwm_overlay_file}
				fi
				echo_shared_pins >> ${pwm_overlay_file}
				echo "		>;" >> ${pwm_overlay_file}
				echo "	};" >> ${pwm_overlay_file}
				echo "};" >> ${pwm_overlay_file}
				echo "" >> ${pwm_overlay_file}
				echo "&${pwm_node} {" >> ${pwm_overlay_file}
				echo "	pinctrl-0 = <&${label}_${typeu}>;" >> ${pwm_overlay_file}
				echo "	pinctrl-names = \"default\";" >> ${pwm_overlay_file}
				echo "" >> ${pwm_overlay_file}
				echo "	status = \"okay\";" >> ${pwm_overlay_file}
				echo "};" >> ${pwm_overlay_file}
			fi

			if [ ! "x${type}" = "x" ] ; then
				echo_pinmux_node
			fi
		fi
	done
}

if [ ! -f ${json_file} ] ; then
	./lib/get_json_pkg.sh ${json_dir} ${json_file}
fi

#stop here, before the board script overwrites anything in ./board/
if ! jq -e --arg pkg "${package_id}" '.packages[$pkg].packagePin | length > 0' "${json_file}" > /dev/null ; then
	echo "error: ${json_file} is missing, or has no package ${package_id}" >&2
	exit 1
fi
