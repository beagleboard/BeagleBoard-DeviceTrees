#!/bin/bash

board="beagley_ai"
board_url="https://beagley-ai.org/"
k3name="k3-am67a-beagley-ai"

json_dir="J722S_TDA4VEN_TDA4AEN_AM67"
json_file="J722S_TDA4VEN_TDA4AEN_AM67.json"
package_id="ID_0"

main_iopad="J722S_IOPAD"
main_pmx="main_pmx0"
mcu_iopad="J722S_MCU_IOPAD"
mcu_pmx="mcu_pmx0"

pwm_nodes="ecap0 ecap1 ecap2 epwm0 epwm1"
pwm_overlays="ecap0:23100000 ecap1:23110000 ecap2:23120000 epwm0:23000000 epwm1:23010000 epwm2:23020000"
pin_disable="enable"

source "$(dirname "$0")/lib/board.sh"

board_start

#I2C pairs, both can be used at the same time. Each has a group with both pins.
#Bus         SCL           SDA           Notes
#mcu_i2c0    hat_05 (B13)  hat_03 (E11)  on by default in the .dts, i2c1 in Linux
#main_i2c4   hat_15 (R27)  hat_22 (P21)  off by default
#hat_27 and hat_28 are wkup_i2c0, the bus of the PMIC (0x30), an EEPROM (0x50) and the RTC
#(0x68). Any other use of these pins breaks the board, so they have no nodes here. Only
#wkup_i2c0_pins_default in the .dts sets them.

#UART pairs, RX and TX as seen from the SoC. Each has a group with both pins.
#Bus         RX            TX            Shared with
#main_uart1  hat_10 (C27)  hat_08 (F24)  SPI2, EHRPWM0
#main_uart6  hat_36 (A25)  hat_11 (A26)  SPI2, ECAP1, ECAP2, UART1 CTSn and RTSn
#main_uart6  hat_07 (W26)  hat_11 (A26)  SPI2, ECAP2, UART1 RTSn
#wkup_uart0  hat_26 (B3)   hat_18 (C8)   -
#main_uart6 is used by BLE, on other balls (L21, M26), it can only be used here without BLE.
#wkup_uart0 is reserved for the Device Manager firmware. The debug console is main_uart0, it is
#not on the header.

#SPI buses. Each has a group with CLK, one chip select, D0 and D1. The driver reads on D0 and
#writes on D1, an overlay can swap this with ti,pindir-d0-out-d1-in.
#Bus        CLK           CS            D0            D1            Shared with
#mcu_spi0   hat_23 (A9)   hat_24 (C12)  hat_19 (B12)  hat_21 (C11)  -
#main_spi2  hat_08 (F24)  hat_10 (C27)  hat_36 (A25)  hat_11 (A26)  UART1, UART6, EHRPWM0, ECAP1, ECAP2
#mcu_spi0 is on the SPI0 pins of a Raspberry Pi, these need ti,pindir-d0-out-d1-in. Both use CS0.
#More chip selects: mcu_spi0 CS2 on hat_26 (B3), but this is wkup_uart0, main_spi2 CS1 on
#hat_12 (D25), CS2 on hat_40 (B25) and CS3 on hat_35 (C26).

#1: 3v3
#2: 5V power
pin hat_03 E11  GPIO2
#4: 5V power
pin hat_05 B13  GPIO3
#6: GND
pin hat_07 W26  GPIO4
pin hat_08 F24  GPIO14
#9: GND
pin hat_10 C27  GPIO15
pin hat_11 A26  GPIO17
pin hat_12 D25  GPIO18
pin hat_13 N22  GPIO27
#14: GND
pin hat_15 R27  GPIO22
pin hat_16 B5   GPIO23
#17: 3v3
pin hat_18 C8   GPIO24
pin hat_19 B12  GPIO10
#20: GND
pin hat_21 C11  GPIO9
pin hat_22 P21  GPIO25
pin hat_23 A9   GPIO11
pin hat_24 C12  GPIO8
#25: GND
pin hat_26 B3   GPIO7
#hat_27: D11, WKUP_I2C0_SDA of the PMIC, do not add this, see above
#hat_28: B9, WKUP_I2C0_SCL of the PMIC, do not add this, see above
pin hat_29 B20  GPIO5
#30: GND
pin hat_31 D20  GPIO6
pin hat_32 C20  GPIO12
pin hat_33 E19  GPIO13
#34: GND
pin hat_35 C26  GPIO19
pin hat_36 A25  GPIO16
pin hat_37 P26  GPIO26
pin hat_38 F23  GPIO20
#39: GND
pin hat_40 B25  GPIO21

pin_group hat_03_hat_05_mcu_i2c0 hat_05_i2c hat_03_i2c
pin_group hat_15_hat_22_i2c4 hat_15_i2c hat_22_i2c

pin_group hat_08_hat_10_uart1 hat_08_uart1_txd hat_10_uart1_rxd
pin_group hat_11_hat_36_uart6 hat_11_uart6_txd hat_36_uart6_rxd
pin_group hat_07_hat_11_uart6 hat_07_uart6_rxd hat_11_uart6_txd
pin_group hat_18_hat_26_wkup_uart0 hat_18_wkup_uart0_txd hat_26_wkup_uart0_rxd

pin_group hat_mcu_spi0 hat_23_mcu_spi0_clk hat_24_mcu_spi0_cs0 hat_19_mcu_spi0_d0 hat_21_mcu_spi0_d1
pin_group hat_spi2 hat_08_spi2_clk hat_10_spi2_cs0 hat_36_spi2_d0 hat_11_spi2_d1

board_finish
