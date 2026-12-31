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
pwm_overlays="epwm0:3000000 epwm2:3020000 epwm4:3040000 epwm5:3050000"
pin_disable="enable"

source "$(dirname "$0")/lib/board.sh"

board_start

#I2C pairs, all three can be used at the same time. Each has a group with both pins.
#Bus         SCL           SDA           Notes
#main_i2c2   P9_19A (W5)   P9_20A (W6)   on by default in the .dts
#main_i2c4   P9_24A (Y5)   P9_26A (Y1)   on by default in the .dts, shared with UART2
#main_i2c6   P9_17B (AA3)  P9_18B (Y2)   on by default in the .dts, SCL is also on P9_22B (U29)
#main_i2c3 is on P8_13 (V27) and P9_21B (U28) too, but the .dts uses it on other balls (T26,
#T25), so it has no group.

#UART pairs, RX and TX as seen from the SoC, UART1, 2, 3, 5, 6 and 8 can be used at the same
#time. Each has a group with both pins.
#Bus         RX             TX             Notes
#main_uart0  P9_11 (AC23)   P9_13 (AG22)   debug console, see below
#main_uart1  P8_17 (AF22)   P8_18 (AJ23)
#main_uart2  P9_26A (Y1)    P9_24A (Y5)    shared with I2C4, this is on by default in the .dts
#main_uart2  P8_22 (AH23)   P8_34 (AD22)
#main_uart3  P9_12 (AE27)   P9_27A (AD26)  TX is also on P8_19 (V29) and P9_17A (AC21)
#main_uart5  P8_31B (AE29)  P8_32B (AD28)  RX is also on P8_35B (Y3)
#main_uart5  P8_38B (Y29)   P8_37A (Y27)   shared with EHRPWM5
#main_uart6  P9_14 (U27)    P9_16 (U24)    shared with EHRPWM2
#main_uart6  P8_26 (AC27)   P9_31B (AB26)
#main_uart8  P8_28 (Y24)    P8_29 (AA25)
#main_uart0 is the debug console on other balls (AB2, AB3), and shared with ATF. Move the console
#before using it here.
#main_uart4 on P9_37 and P9_38, and main_uart2 on P9_40 and P8_40 have no groups. P9_37, P9_38
#and P9_40 are analog pins, their ADC balls are in the wkup domain and can not be disabled.

#CAN pairs, all buses can be used at the same time. Each has a group with both pins, and needs a CAN
#transceiver.
#Bus          RX             TX             Notes
#main_mcan0   P9_19A (W5)    P9_20A (W6)    shared with I2C2, this is on by default in the .dts
#main_mcan2   P9_42A (AC2)   P9_27B (AB1)   shared with UART3 on P9_27
#main_mcan3   P9_25A (AC4)   P9_41 (AD5)
#main_mcan4   P8_38A (AJ20)  P8_36 (AE20)   shared with UART5 on P8_38
#main_mcan4   P9_24B (AJ24)  P9_26B (AF24)  shared with UART2 and I2C4, I2C4 is on by default
#main_mcan5   P8_07 (AD24)   P8_08 (AG24)   TX is also on P9_42B (AJ21)
#main_mcan6   P8_09 (AE24)   P8_10 (AC24)   also RX on P8_32A (AG21) and TX on P8_03 (AH21)
#main_mcan7   P8_06 (AG25)   P8_05 (AH25)   TX is also on P9_17A (AC21)
#main_mcan8   P8_23 (AB23)   P8_21 (AF21)   TX is also on P8_25 (AH26)
#main_mcan10  P9_29B (AB25)  P9_31B (AB26)  shared with UART6 on P9_31
#main_mcan11  P8_27 (AA28)   P8_40 (AA24)   shared with UART2 on P8_40
#main_mcan9 has no group, TX is only on the analog pin P9_33. main_mcan12 only has TX (P9_40).

#SPI buses. Each has a group with CLK, one chip select, D0 and D1. The driver reads on D0 and
#writes on D1, an overlay can swap this with ti,pindir-d0-out-d1-in.
#Bus        CLK           CS            D0            D1            Notes
#main_spi1  P9_26A (Y1)   P8_35B (Y3)   P9_24A (Y5)   P9_18B (Y2)   CS0, I2C4 and I2C6 are on by default
#main_spi2  P9_27B (AB1)  P9_42A (AC2)  P9_25A (AC4)  P9_41 (AD5)   CS0, shared with MCAN2 and MCAN3
#main_spi6  P9_22A (AC22) P9_17A (AC21) P9_21A (AJ22) P9_18A (AH22) CS0, I2C6 is on by default
#main_spi7  P9_31A (U3)   P9_28A (U2)   P9_30A (V6)   P9_29A (V5)   CS0
#main_spi1 and main_spi6 both need P9_18. More chip selects: main_spi2 CS3 on P9_28A (U2),
#main_spi6 CS1 on P9_23 (AG20), CS2 on P8_37B (AD21) and CS3 on P8_21 (AF21).
#main_spi0 has no CLK on the header and main_spi3 has no D1, so these have no group.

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
pin P8_31A AJ25 P8_31
pin P8_31B AE29 P8_31
pin P8_32A AG21 P8_32
pin P8_32B AD28 P8_32
pin P8_33A AH24 P8_33
pin P8_33B AA2  P8_33
pin P8_34  AD22
pin P8_35A AD23 P8_35
pin P8_35B Y3   P8_35
pin P8_36  AE20
pin P8_37A Y27  P8_37
pin P8_37B AD21 P8_37
pin P8_38A AJ20 P8_38
pin P8_38B Y29  P8_38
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
pin P9_17A AC21 P9_17
pin P9_17B AA3  P9_17
pin P9_18A AH22 P9_18
pin P9_18B Y2   P9_18
pin P9_19A W5   P9_19
pin P9_19B AF29 P9_19

pin P9_20A W6   P9_20
pin P9_20B AE25 P9_20
pin P9_21A AJ22 P9_21
pin P9_21B U28  P9_21
pin P9_22A AC22 P9_22
pin P9_22B U29  P9_22
pin P9_23  AG20
pin P9_24A Y5   P9_24
pin P9_24B AJ24 P9_24
pin P9_25A AC4  P9_25
pin P9_25B W26  P9_25
pin P9_26A Y1   P9_26
pin P9_26B AF24 P9_26
pin P9_27A AD26 P9_27
pin P9_27B AB1  P9_27
pin P9_28A U2   P9_28
pin P9_28B AF28 P9_28
pin P9_29A V5   P9_29
pin P9_29B AB25 P9_29

pin P9_30A V6   P9_30
pin P9_30B AE28 P9_30
pin P9_31A U3   P9_31
pin P9_31B AB26 P9_31

pin P9_33A K24  P9_33
pin P9_33B AC28 P9_33

pin P9_35A K29  P9_35
pin P9_35B AH27 P9_35
pin P9_36A K27  P9_36
pin P9_36B AH29 P9_36
pin P9_37A K28  P9_37
pin P9_37B AG28 P9_37
pin P9_38A L28  P9_38
pin P9_38B AG27 P9_38
pin P9_39A K25  P9_39
pin P9_39B AJ28 P9_39

pin P9_40A K26  P9_40
pin P9_40B AA26 P9_40
pin P9_41  AD5
pin P9_42A AC2  P9_42
pin P9_42B AJ21 P9_42

pin_group P9_19_P9_20_i2c2 P9_19A_i2c P9_20A_i2c
pin_group P9_24_P9_26_i2c4 P9_24A_i2c P9_26A_i2c
pin_group P9_17_P9_18_i2c6 P9_17B_i2c P9_18B_i2c

pin_group P9_11_P9_13_uart0 P9_11_uart0_rxd P9_13_uart0_txd
pin_group P8_17_P8_18_uart1 P8_17_uart1_rxd P8_18_uart1_txd
pin_group P9_24_P9_26_uart2 P9_24A_uart2_txd P9_26A_uart2_rxd
pin_group P8_22_P8_34_uart2 P8_22_uart2_rxd P8_34_uart2_txd
pin_group P9_12_P9_27_uart3 P9_12_uart3_rxd P9_27A_uart3_txd
pin_group P8_31_P8_32_uart5 P8_31B_uart5_rxd P8_32B_uart5_txd
pin_group P8_37_P8_38_uart5 P8_37A_uart5_txd P8_38B_uart5_rxd
pin_group P9_14_P9_16_uart6 P9_14_uart6_rxd P9_16_uart6_txd
pin_group P8_26_P9_31_uart6 P8_26_uart6_rxd P9_31B_uart6_txd
pin_group P8_28_P8_29_uart8 P8_28_uart8_rxd P8_29_uart8_txd

pin_group P9_19_P9_20_mcan0 P9_19A_mcan0_rx P9_20A_mcan0_tx
pin_group P9_27_P9_42_mcan2 P9_27B_mcan2_tx P9_42A_mcan2_rx
pin_group P9_25_P9_41_mcan3 P9_25A_mcan3_rx P9_41_mcan3_tx
pin_group P8_36_P8_38_mcan4 P8_36_mcan4_tx P8_38A_mcan4_rx
pin_group P9_24_P9_26_mcan4 P9_24B_mcan4_rx P9_26B_mcan4_tx
pin_group P8_07_P8_08_mcan5 P8_07_mcan5_rx P8_08_mcan5_tx
pin_group P8_09_P8_10_mcan6 P8_09_mcan6_rx P8_10_mcan6_tx
pin_group P8_05_P8_06_mcan7 P8_05_mcan7_tx P8_06_mcan7_rx
pin_group P8_21_P8_23_mcan8 P8_21_mcan8_tx P8_23_mcan8_rx
pin_group P9_29_P9_31_mcan10 P9_29B_mcan10_rx P9_31B_mcan10_tx
pin_group P8_27_P8_40_mcan11 P8_27_mcan11_rx P8_40_mcan11_tx

pin_group P8_P9_spi1 P9_26A_spi1_clk P8_35B_spi1_cs0 P9_24A_spi1_d0 P9_18B_spi1_d1
pin_group P9_spi2 P9_27B_spi2_clk P9_42A_spi2_cs0 P9_25A_spi2_d0 P9_41_spi2_d1
pin_group P9_spi6 P9_22A_spi6_clk P9_17A_spi6_cs0 P9_21A_spi6_d0 P9_18A_spi6_d1
pin_group P9_spi7 P9_31A_spi7_clk P9_28A_spi7_cs0 P9_30A_spi7_d0 P9_29A_spi7_d1

board_finish
