#!/bin/bash

#cat ${json_file} | jq '.devicePins'
#cat ${json_file} | jq '.useCases'
#cat ${json_file} | jq '.packages .'$package_id' .packagePin[202] .devicePinID'

echo_both () {
#	echo "$msg"
	echo "$msg" >> ${file}.dts
}

echo_label () {
	msg="	/* ${pcbpin}                ${label_info} */" ; echo_both ; msg="" ; echo_both
}

echo_label_analog () {
	msg="	/* ${pcbpin} (${ball})  ${label_info} */" ; echo_both ; msg="" ; echo_both
}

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

echo_pwm_prefix () {
	echo "// SPDX-License-Identifier: GPL-2.0-only OR MIT" > ${pwm_overlay_file}
	echo "/*" >> ${pwm_overlay_file}
	echo " * DT Overlay for ${sch} connections within the expansion header." >> ${pwm_overlay_file}
	echo " *" >> ${pwm_overlay_file}
	echo " * Copyright (C) $(date +%Y) OpenBeagle BeagleBoard.org Foundation" >> ${pwm_overlay_file}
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

# echo_pinmux_node <suffix> <pin config>
#
# Write one pinctrl node for the current ball and mode of find_pin, the suffix is
# for variants of the same mode (pu, pd) and can be empty.
echo_pinmux_node () {
	signal="${interface}"
	if [ ! "x${mode_a}" = "x0" ] ; then
		signal="${interface}.${name_a}"
	fi

	echo "	${label}_${typeu}${1:+_$1}: ${labela}-${type}${1:+-$1}-pins {" >> ${file}-${core}-pinmux.txt
	echo "		pinctrl-single,pins = <" >> ${file}-${core}-pinmux.txt
	echo "			${iopad}(${cro_aa}, $2, ${mode_a}) /* (${found_ball_a}) ${signal} */" >> ${file}-${core}-pinmux.txt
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
		unset export_dts
		unset export_pwm_overlay
		unset pwm_dts

		echo "Testing [${name_a}]"
		case "${name_a}" in
		AUDIO*|CP_*|EHRPWM_TZn_IN*|GPMC*|MAIN*|TRC*|VOUT0_EXTPCLKIN)
			unset print_dts
		;;
		I2C*)
			PIN_a="PIN_INPUT_PULLUP"
			type="i2c"
		;;
		ECAP0_IN_APWM_OUT)
			PIN_a="PIN_OUTPUT"
			type="pwm-ecap"
			pwm_node="ecap0"
			pwm_address="23100000"
			pwm_export="0"
			pwm_dts="enable"
			export_pwm_overlay="enable"
		;;
		ECAP1_IN_APWM_OUT)
			PIN_a="PIN_OUTPUT"
			type="pwm-ecap"
			pwm_node="ecap1"
			pwm_address="23110000"
			pwm_export="0"
			pwm_dts="enable"
			export_pwm_overlay="enable"
		;;
		ECAP2_IN_APWM_OUT)
			PIN_a="PIN_OUTPUT"
			type="pwm-ecap"
			pwm_node="ecap2"
			pwm_address="23120000"
			pwm_export="0"
			pwm_dts="enable"
			export_pwm_overlay="enable"
		;;
		EHRPWM0_A|EHRPWM0_B)
			PIN_a="PIN_OUTPUT"
			type="pwm"
			pwm_node="epwm0"
			pwm_dts="enable"
			if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
				pwm_address="23000000"
			else
				pwm_address="3000000"
			fi
			pwm_export="0"
			if [ "x${name_a}" = "xEHRPWM0_B" ] ; then
				pwm_export="1"
			fi
			export_pwm_overlay="enable"
		;;
		EHRPWM1_A|EHRPWM1_B)
			PIN_a="PIN_OUTPUT"
			type="pwm"
			pwm_node="epwm1"
			pwm_dts="enable"
			if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
				pwm_address="23010000"
			else
				pwm_address="3010000"
			fi
			pwm_export="0"
			if [ "x${name_a}" = "xEHRPWM1_B" ] ; then
				pwm_export="1"
			fi
			export_pwm_overlay="enable"
		;;
		EHRPWM2_A|EHRPWM2_B)
			PIN_a="PIN_OUTPUT"
			type="pwm"
			pwm_node="epwm2"
			pwm_dts="enable"
			if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
				pwm_address="23020000"
			else
				pwm_address="3020000"
			fi
			pwm_export="0"
			if [ "x${name_a}" = "xEHRPWM2_B" ] ; then
				pwm_export="1"
			fi
			export_pwm_overlay="enable"
		;;
		EQEP0_*|EQEP1_*)
			type="eqep"
			export_dts="enable"
		;;
		EQEP2*)
			unset print_dts
		;;
		GPIO*)
			type="gpio"
			export_dts="enable"
			if [ ! "x${offset}" = "x" ] ; then
				pinoffset="$(echo ${cro_a} | sed 's/^..//' || true)"
				hexvalue=$(bc <<< "obase=16; ibase=16; $pinoffset")
				hexoffset=$(bc <<< "obase=16; ibase=16; $hexvalue-$offset")
				register_count=$(bc <<< "obase=10; ibase=16; $hexoffset/4")
				number_pins=$(bc <<< "$number_pins + 1")
				echo "${register_count}, ${number_pins}, ${cro_a}, ${name_a}" >> ${file}-pins.csv
			fi
			;;
		MCASP*)
			type="audio"
		;;
		MCU_GPIO*)
			iopad="${mcu_iopad}"
			type="gpio"
			core="mcu"
			export_dts="enable"
			if [ ! "x${offset}" = "x" ] ; then
				pinoffset="$(echo ${cro_a} | sed 's/^..//' || true)"
				hexvalue=$(bc <<< "obase=16; ibase=16; $pinoffset")
				hexoffset=$(bc <<< "obase=16; ibase=16; $hexvalue-$offset")
				register_count=$(bc <<< "obase=10; ibase=16; $hexoffset/4")
				number_pins=$(bc <<< "$number_pins + 1")
				echo "${register_count}, ${number_pins}, ${cro_a}, ${name_a}" >> ${file}-pins.csv
			fi
		;;
		MCU_I2C*_S*|WKUP_I2C*_S*)
			iopad="${mcu_iopad}"
			PIN_a="PIN_INPUT_PULLUP"
			type="i2c"
			core="mcu"
		;;
		MCU_SPI*)
			#iopad="${mcu_iopad}"
			#type="spi"
			#core="mcu"
			unset print_dts
		;;
		MCU_TIMER*)
			#iopad="${mcu_iopad}"
			#PIN_a="PIN_OUTPUT"
			#type="pwm-timer"
			#core="mcu"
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
			export_dts="enable"
		;;
		PR*_PRU0_GPO*)
			type="pru0out"
			PIN_a="PIN_OUTPUT"
			export_dts="enable"
		;;
		PR*_PRU1_GPI*)
			type="pru1in"
			export_dts="enable"
		;;
		PR*_PRU1_GPO*)
			type="pru1out"
			PIN_a="PIN_OUTPUT"
			export_dts="enable"
		;;
		SPI0*)
			unset print_dts
		;;
		SPI2*)
			type="spi"
		;;
		UART*_TXD)
			PIN_a="PIN_OUTPUT"
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			export_dts="enable"
		;;
		UART*_RXD)
			type=$(echo ${name_a} | awk '{print tolower($0)}' | sed 's/_/-/g' || true)
			export_dts="enable"
		;;
		UART*_*TSn)
			unset print_dts
		;;
		WKUP_DMTIMER*|WKUP_TIMER_IO*)
			#iopad="${mcu_iopad}"
			#PIN_a="PIN_OUTPUT"
			#type="pwm-timer"
			#core="mcu"
			unset print_dts
		;;
		WKUP_GPIO*)
			iopad="${mcu_iopad}"
			type="gpio"
			core="mcu"
			export_dts="enable"
			if [ ! "x${offset}" = "x" ] ; then
				pinoffset="$(echo ${cro_a} | sed 's/^..//' || true)"
				hexvalue=$(bc <<< "obase=16; ibase=16; $pinoffset")
				hexoffset=$(bc <<< "obase=16; ibase=16; $hexvalue-$offset")
				register_count=$(bc <<< "obase=10; ibase=16; $hexoffset/4")
				number_pins=$(bc <<< "$number_pins + 1")
				echo "${register_count}, ${number_pins}, ${cro_a}, ${name_a}" >> ${file}-pins.csv
			fi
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

		#pads without a pinmux register (USB, DDR, ...) have the offset "NOT FOUND"
		if [ "x${print_dts}" = "xenable" ] && [ ! "x${type}" = "x" ] && [[ ! "${cro_a}" =~ ^0x[0-9A-Fa-f]+$ ]] ; then
			echo "error: ${label}: ball [${ball}] ${name_a} has no register offset [${cro_a}]" >&2
			exit 1
		fi

		if [ "x${print_dts}" = "xenable" ] ; then
			echo "${name_a}"
			labela=$(echo ${label} | sed 's/_/-/g' || true)
			if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
				cro_aa="0x$(echo ${cro_a} | sed 's/^...//' || true)"
			else
				cro_aa="${cro_a}"
			fi
			typeu=$(echo ${type} | sed 's/-/_/g' || true)
			gpio_sch=$(echo ${sch} | awk '{print tolower($0)}' || true)

			if [ "x${export_pwm_overlay}" = "xenable" ] ; then
				k3gpio=$(echo ${sch} | awk '{print tolower($0)}' || true)
				if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
					pwm_overlay_prefix="k3-am67a-beagley-ai-pwm-${pwm_node}-${k3gpio}"
				else
					pwm_overlay_prefix="k3-j721e-beagleboneai64-pwm-${pwm_node}-${k3gpio}"
				fi
				pwm_overlay_file="${k3file}-pwm-${pwm_node}-${k3gpio}.dts"
				echo_pwm_prefix
				echo "		${pwm_overlay_prefix}.kernel = __TIMESTAMP__;" >> ${pwm_overlay_file}
				if [ "x${json_dir}" = "xJ722S_TDA4VEN_TDA4AEN_AM67" ] ; then
					echo "		${labela}.${pwm_address}.pwm = \"${pwm_overlay_prefix}.${pwm_address}.${pwm_export}.${sch}\";" >> ${pwm_overlay_file}
				fi
				echo "		${gpio_sch}.${pwm_address}.pwm = \"${pwm_overlay_prefix}.${pwm_address}.${pwm_export}.${sch}\";" >> ${pwm_overlay_file}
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
				echo "		>;" >> ${pwm_overlay_file}
				echo "	};" >> ${pwm_overlay_file}
				echo "};" >> ${pwm_overlay_file}
				echo "" >> ${pwm_overlay_file}
				echo "&${pwm_node} {" >> ${pwm_overlay_file}
				echo "	pinctrl-names = \"default\";" >> ${pwm_overlay_file}
				echo "	pinctrl-0 = <&${label}_${typeu}>;" >> ${pwm_overlay_file}
				echo "	status = \"okay\";" >> ${pwm_overlay_file}
				echo "};" >> ${pwm_overlay_file}
			fi

			if [ ! "x${type}" = "x" ] ; then
				echo_pinmux_node "" "${PIN_a}"
				if [ "x${type}" = "xgpio" ] && [ "x${gpio_pulls}" = "xenable" ] ; then
					echo_pinmux_node "pu" "PIN_INPUT_PULLUP"
					echo_pinmux_node "pd" "PIN_INPUT_PULLDOWN"
				fi
			fi
		fi
	done
}

mark_hole () {
	register_count=$(bc <<< "$register_count + 1")
	register=$(bc <<< "obase=16; ibase=10; $register_count*4")
	register=$(bc <<< "obase=16; ibase=16; $register+$offset")
	echo "${register_count}, 0, 0x${register}, HOLE" >> ${file}-pins.csv
}

found_hole () {
	#pinctrl-single,gpio-range = pin base, nr pins & gpio function
	echo "<&main_pmx0_range ${pinctrl_single_pin_base} ${number_pins} PIN_GPIO_RANGE_IOPAD>," >> ${file}-pins-gpio-main-a.txt

	#    gpio-ranges = <&foo 0 20 10>, <&bar 10 50 20>;
	#
	#This means:
	#- pins 20..29 on pin controller "foo" is mapped to GPIO line 0..9 and
	#- pins 50..69 on pin controller "bar" is mapped to GPIO line 10..29
	echo "<&main_pmx0 ${gpio_ranges_line_start} ${pinctrl_single_pin_base} ${number_pins}>," >> ${file}-pins-gpio-main-b.txt

	pinctrl_single_pin_base=$(bc <<< "$pinctrl_single_pin_base + $number_pins + 1")
	gpio_ranges_line_start=$(bc <<< "$gpio_ranges_line_start + $number_pins")
	number_holes=$(bc <<< "$number_holes + 1")
	number_pins=0
}

found_hole_mcu () {
	#pinctrl-single,gpio-range = pin base, nr pins & gpio function
	echo "<&mcu_pmx_range ${pinctrl_single_pin_base} ${number_pins} PIN_GPIO_RANGE_IOPAD>," >> ${file}-pins-gpio-mcu-a.txt

	#    gpio-ranges = <&foo 0 20 10>, <&bar 10 50 20>;
	#
	#This means:
	#- pins 20..29 on pin controller "foo" is mapped to GPIO line 0..9 and
	#- pins 50..69 on pin controller "bar" is mapped to GPIO line 10..29
	echo "<&mcu_pmx0 ${gpio_ranges_line_start} ${pinctrl_single_pin_base} ${number_pins}>," >> ${file}-pins-gpio-mcu-b.txt

	pinctrl_single_pin_base=$(bc <<< "$pinctrl_single_pin_base + $number_pins + 1")
	gpio_ranges_line_start=$(bc <<< "$gpio_ranges_line_start + $number_pins")
	number_holes=$(bc <<< "$number_holes + 1")
	number_pins=0
}

found_hole_wkup () {
	#pinctrl-single,gpio-range = pin base, nr pins & gpio function
	echo "<&wkup_pmx_range ${pinctrl_single_pin_base} ${number_pins} PIN_GPIO_RANGE_IOPAD>," >> ${file}-pins-gpio-mcu-a.txt

	#    gpio-ranges = <&foo 0 20 10>, <&bar 10 50 20>;
	#
	#This means:
	#- pins 20..29 on pin controller "foo" is mapped to GPIO line 0..9 and
	#- pins 50..69 on pin controller "bar" is mapped to GPIO line 10..29
	echo "<&wkup_pmx0 ${gpio_ranges_line_start} ${pinctrl_single_pin_base} ${number_pins}>," >> ${file}-pins-gpio-mcu-b.txt

	pinctrl_single_pin_base=$(bc <<< "$pinctrl_single_pin_base + $number_pins + 1")
	gpio_ranges_line_start=$(bc <<< "$gpio_ranges_line_start + $number_pins")
	number_holes=$(bc <<< "$number_holes + 1")
	number_pins=0
}

reset_gpio () {
	if [ -f ${file}-pins-gpio-main-a.txt ] ; then
		rm ${file}-pins-gpio-main-a.txt || true
	fi
	if [ -f ${file}-pins-gpio-main-b.txt ] ; then
		rm ${file}-pins-gpio-main-b.txt || true
	fi
	if [ -f ${file}-pins-gpio-mcu-a.txt ] ; then
		rm ${file}-pins-gpio-mcu-a.txt || true
	fi
	if [ -f ${file}-pins-gpio-mcu-b.txt ] ; then
		rm ${file}-pins-gpio-mcu-b.txt || true
	fi
}

finalize_gpio () {
	echo "# main_gpio" > ${file}-pins-gpio.txt
	cat ${file}-pins-gpio-main-a.txt >> ${file}-pins-gpio.txt
	echo "" >> ${file}-pins-gpio.txt
	cat ${file}-pins-gpio-main-b.txt >> ${file}-pins-gpio.txt
	echo "" >> ${file}-pins-gpio.txt
	echo "# mcu_gpio" >> ${file}-pins-gpio.txt
	cat ${file}-pins-gpio-mcu-a.txt >> ${file}-pins-gpio.txt
	echo "" >> ${file}-pins-gpio.txt
	cat ${file}-pins-gpio-mcu-b.txt >> ${file}-pins-gpio.txt
	echo "" >> ${file}-pins-gpio.txt
	reset_gpio
}

if [ ! -f ${json_file} ] ; then
	$(dirname "$0")/lib/get_json_pkg.sh ${json_dir} ${json_file}
fi

#stop here, before the board script overwrites anything in ./board/
if ! jq -e --arg pkg "${package_id}" '.packages[$pkg].packagePin | length > 0' "${json_file}" > /dev/null ; then
	echo "error: ${json_file} is missing, or has no package ${package_id}" >&2
	exit 1
fi
#
