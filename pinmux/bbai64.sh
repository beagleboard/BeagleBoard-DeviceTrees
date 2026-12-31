#!/bin/bash

board="bbai64"
board_url="https://beagleboard.org/ai-64"
k3name="k3-j721e-beagleboneai64"

json_dir="J721E_DRA829_TDA4VM_AM752x"
json_file="J721E_DRA829_TDA4VM_AM752x.json"
package_id="ID_0"

main_iopad="J721E_IOPAD"
main_pmx="main_pmx0"
mcu_iopad="J721E_WKUP_IOPAD"
mcu_pmx="wkup_pmx0"

pwm_nodes=""
pwm_overlays="epwm0:3000000 epwm2:3020000"
gpio_pulls="enable"
pin_disable="enable"

source "$(dirname "$0")/lib/board.sh"

board_start

pin P8_03  AH21
pin P8_04  AC29
pin P8_05  AH25
pin P8_06  AG25
pin P8_07  AD24
pin P8_08  AG24
pin P8_09  AE24

pin P8_10  AC24
pin P8_11  AB24
pin P8_12  AH28
pin P8_13  V27
pin P8_14  AF27
pin P8_15  AB29
pin P8_16  AB28
pin P8_17  AF22
pin P8_18  AJ23
pin P8_19  V29

pin P8_20  AF26
pin P8_21  AF21
pin P8_22  AH23
pin P8_23  AB23
pin P8_24  AD20
pin P8_25  AH26
pin P8_26  AC27
pin P8_27  AA28
pin P8_28  Y24
pin P8_29  AA25

pin P8_30  AG26
pin P8_31A AJ25
pin P8_31B AE29
pin P8_32A AG21
pin P8_32B AD28
pin P8_33A AH24
pin P8_33B AA2
pin P8_34  AD22
pin P8_35A AD23
pin P8_35B Y3
pin P8_36  AE20
pin P8_37A Y27
pin P8_37B AD21
pin P8_38A AJ20
pin P8_38B Y29
pin P8_39  AC26

pin P8_40  AA24
pin P8_41  AD29
pin P8_42  AB27
pin P8_43  AD27
pin P8_44  AC25
pin P8_45  AG29
pin P8_46  Y25

pin P9_11  AC23
pin P9_12  AE27
pin P9_13  AG22
pin P9_14  U27
pin P9_15  AD25
pin P9_16  U24
pin P9_17A AC21
pin P9_17B AA3
pin P9_18A AH22
pin P9_18B Y2
pin P9_19A W5
pin P9_19B AF29

pin P9_20A W6
pin P9_20B AE25
pin P9_21A AJ22
pin P9_21B U28
pin P9_22A AC22
pin P9_22B U29
pin P9_23  AG20
pin P9_24A Y5
pin P9_24B AJ24
pin P9_25A AC4
pin P9_25B W26
pin P9_26A Y1
pin P9_26B AF24
pin P9_27A AD26
pin P9_27B AB1
pin P9_28A U2
pin P9_28B AF28
pin P9_29A V5
pin P9_29B AB25

pin P9_30A V6
pin P9_30B AE28
pin P9_31A U3
pin P9_31B AB26

pin P9_33A K24
pin P9_33B AC28

pin P9_35A K29
pin P9_35B AH27
pin P9_36A K27
pin P9_36B AH29
pin P9_37A K28
pin P9_37B AG28
pin P9_38A L28
pin P9_38B AG27
pin P9_39A K25
pin P9_39B AJ28

pin P9_40A K26
pin P9_40B AA26
pin P9_41  AD5
pin P9_42A AC2
pin P9_42B AJ21

board_finish
