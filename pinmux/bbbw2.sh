#!/bin/bash

board="bbbw2"
board_url="https://openbeagle.org/"
k3name="k3-am6254-boneblack-wireless2"

json_dir="AM62x"
json_file="AM62x.json"
package_id="ID_1"

main_iopad="AM62X_IOPAD"
main_pmx="main_pmx0"
mcu_iopad="AM62X_MCU_IOPAD"
mcu_pmx="mcu_pmx0"

#no pwm overlays for now
pwm_nodes=""
pwm_overlays=""
gpio_pulls="enable"

source "$(dirname "$0")/lib/board.sh"

board_start

#Header pins with two balls have an external switch (EXP_SW_SEL*), so only one of
#them is connected. The balls have no shared name here, to not get PIN_DISABLE.
#
#TODO: UART1 is used by the TIFS firmware, disable this or move it to another port
#like on PocketBeagle 2, before UART1_TXD on P8_13 (A20) can be used.

#P8_01: GND
pin P8_03        Y18
pin P8_05        AA18
pin P8_07_AD21   AD21
pin P8_07_B8     B8
pin P8_09_AC20   AC20
pin P8_09_C6     C6
pin P8_11        T25
pin P8_13_U25    U25
pin P8_13_A20    A20
pin P8_15        R24
#TODO: P8_17 and up, the even pins, P9

board_finish
