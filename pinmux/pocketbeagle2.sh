#!/bin/bash

board="pocketbeagle2"
board_url="https://openbeagle.org/"
k3name="k3-am62-pocketbeagle2"

json_dir="AM62x"
json_file="AM62x.json"
package_id="ID_1"

main_iopad="AM62X_IOPAD"
main_pmx="main_pmx0"
mcu_iopad="AM62X_MCU_IOPAD"
mcu_pmx="mcu_pmx0"

pwm_nodes="ecap0 ecap1 ecap2 epwm0 epwm1"
pwm_overlays="ecap0:23100000 ecap1:23110000 ecap2:23120000 epwm0:23000000 epwm1:23010000 epwm2:23020000"
pin_disable="enable"

source "$(dirname "$0")/lib/board.sh"

board_start

#I2C pairs, all three can be used at the same time. Each has a group with both pins.
#Bus         SCL          SDA          Shared with
#main_i2c2   P1_28 (K22)  P1_26 (K24)  MCU_MCAN0 (B3, D6), on by default in the .dts
#main_i2c1   P1_36 (B17)  P1_33 (A17)  EHRPWM2, P1_36 is a PWM by default in the .dts
#main_i2c3   P2_09 (A15)  P2_11 (B15)  MCU_MCAN1 (D4, E5)
#The balls of MCU_MCAN0 and 1 are in the mcu domain, so the groups can not disable them.

#UART pairs, RX and TX as seen from the SoC, UART0 and UART2 to 5 can be used at the same time.
#Each has a group with both pins. All pins with an LCD signal are PRU0 and PRU1 pins too.
#Bus         RX           TX           Shared with
#main_uart0  P1_32 (D14)  P1_30 (E14)  SPI2, EHRPWM2, UART0 is on by default in the .dts
#main_uart1  P1_06 (E19)  P1_08 (A20)  SPI2, EHRPWM0
#main_uart1  P1_36 (B17)  P1_33 (A17)  I2C1, EHRPWM2, P1_36 is a PWM by default in the .dts
#main_uart2  P2_02 (U22)  P2_04 (V24)  LCD
#main_uart2  P2_09 (A15)  P2_11 (B15)  I2C3
#main_uart3  P2_06 (W25)  P2_08 (W24)  LCD
#main_uart4  P1_28 (K22)  P1_26 (K24)  I2C2, this is on by default in the .dts
#main_uart4  P2_20 (Y25)  P1_20 (Y24)  LCD
#main_uart5  P2_05 (C15)  P2_07 (E15)  MCAN0
#main_uart5  P2_24 (Y23)  P2_33 (AA25) LCD
#main_uart6  P1_10 (B19)  P1_12 (A19)  SPI2, UART1 CTSn and RTSn
#main_uart6  P2_18 (V21)  P2_35 (W21)  LCD
#main_uart1 is reserved for the TIFS firmware. main_uart6 is the debug console, on other balls
#(J23, J25), move the console before using it here.
#TODO: MCU_UART0 on P2_05 (B5) and P2_07 (A5) has no nodes, there is no rule for it in
#lib/pinmux.sh.

#CAN pairs, all three can be used at the same time. Each has a group with both pins, and needs a
#CAN transceiver.
#Bus         RX           TX           Shared with
#main_mcan0  P2_07 (E15)  P2_05 (C15)  UART5, MCU_UART0 (A5, B5)
#mcu_mcan0   P1_28 (B3)   P1_26 (D6)   I2C2 (K22, K24), this is on by default in the .dts, UART4
#mcu_mcan1   P2_09 (D4)   P2_11 (E5)   I2C3 and UART2 (A15, B15)
#The balls of I2C2, I2C3, UART2 and UART4 are in the main domain, so the groups of mcu_mcan0 and 1
#can not disable them, turn these off first. The same goes for MCU_UART0 and main_mcan0.

#SPI buses. Each has a group with CLK, one chip select, D0 and D1. The driver reads on D0 and
#writes on D1, an overlay can swap this with ti,pindir-d0-out-d1-in.
#Bus        CLK          CS           D0           D1           Notes
#main_spi0  P2_29 (A14)  P2_31 (A13)  P2_27 (B13)  P2_25 (B14)  CS0, this is on by default in the .dts
#main_spi2  P1_08 (A20)  P1_06 (E19)  P1_10 (B19)  P1_12 (A19)  CS0, shared with UART1 and UART6
#More chip selects: main_spi0 CS1 on P2_36 (C13), CS2 on P2_09 (A15) and CS3 on P2_11 (B15),
#main_spi2 CS1 on P1_36 (B17) or P2_01 (B20), CS2 on P2_03 (B18) and CS3 on P1_04 (D20).

#P1_01: VIN_5V
pin P1_02_E18    E18  P1_02
pin P1_02_AA19   AA19 P1_02
pin USB1_DRVVBUS F18  USB1.DRVVBUS
pin P1_04_D20    D20  P1_04
pin P1_04_Y18    Y18  P1_04
pin USB1_VBUS    AB10 USB1.VBUS
pin P1_06_E19    E19  P1_06
pin P1_06_AD18   AD18 P1_06
#P1_07: VIN.USB
pin P1_08        A20
#P1_09: USB1.D-
pin P1_10_A18    A18  P1_10
pin P1_10_B19    B19  P1_10
#P1_11: USB1.D+
pin P1_12_A19    A19  P1_12
pin P1_12_AE18   AE18 P1_12
pin USB1_ID      N20  USB1.ID
#P1_14: VIN_3V3
#P1_15: GND
#P1_16: GND
#P1_17: AIN.VREF-
#P1_18: AIN.VREF+
pin P1_19        AD22
pin P1_20        Y24
pin P1_21        AE22
#P1_22: GND
pin P1_23        AC21
#P1_24: VOUT
pin P1_25        AB20
pin P1_26_D6     D6   P1_26
pin P1_26_K24    K24  P1_26
pin P1_27        AE23
pin P1_28_B3     B3   P1_28
pin P1_28_K22    K22  P1_28
pin P1_29        Y20
pin P1_30        E14
pin P1_31        Y22
pin P1_32        D14
pin P1_33_A17    A17  P1_33
pin P1_33_AA23   AA23 P1_33
pin P1_34        AD23
pin P1_35        AE21
pin P1_36_V20    V20  P1_36
pin P1_36_B17    B17  P1_36
pin P2_01_AD24   AD24 P2_01
pin P2_01_B20    B20  P2_01
pin P2_02        U22
pin P2_03_AB22   AB22 P2_03
pin P2_03_B18    B18  P2_03
pin P2_04        V24
pin P2_05_B5     B5   P2_05
pin P2_05_C15    C15  P2_05
pin P2_06        W25
pin P2_07_A5     A5   P2_07
pin P2_07_E15    E15  P2_07
pin P2_08        W24
pin P2_09_A15    A15  P2_09
pin P2_09_D4     D4   P2_09
pin P2_10        AD21
pin P2_11_B15    B15  P2_11
pin P2_11_E5     E5   P2_11
#P2_12: PWR.BTN
#P2_13: VOUT
#P2_14: BAT.VIN
#P2_15: GND
#P2_16: BAT.TEMP
pin P2_17        AC24
pin P2_18        V21
pin P2_19        AC20
pin P2_20        Y25
#P2_21: GND
pin P2_22        AC25
#P2_23: VDD_3V3
pin P2_24        Y23
pin P2_25        B14
#P2_26: RESET#
pin P2_27        B13
pin P2_28        AB24
pin P2_29_A14    A14  P2_29
pin P2_29_M22    M22  P2_29
pin P2_30        AA24
pin P2_31_A13    A13  P2_31
pin P2_31_AA18   AA18 P2_31
pin P2_32        AB25
pin P2_33        AA25
pin P2_34        AA21
pin P2_35        W21
pin P2_36        C13

pin_group P1_26_P1_28_i2c2 P1_28_K22_i2c P1_26_K24_i2c
pin_group P1_33_P1_36_i2c1 P1_36_B17_i2c P1_33_A17_i2c
pin_group P2_09_P2_11_i2c3 P2_09_A15_i2c P2_11_B15_i2c

pin_group P1_30_P1_32_uart0 P1_30_uart0_txd P1_32_uart0_rxd
pin_group P1_06_P1_08_uart1 P1_06_E19_uart1_rxd P1_08_uart1_txd
pin_group P1_33_P1_36_uart1 P1_33_A17_uart1_txd P1_36_B17_uart1_rxd
pin_group P2_02_P2_04_uart2 P2_02_uart2_rxd P2_04_uart2_txd
pin_group P2_09_P2_11_uart2 P2_09_A15_uart2_rxd P2_11_B15_uart2_txd
pin_group P2_06_P2_08_uart3 P2_06_uart3_rxd P2_08_uart3_txd
pin_group P1_26_P1_28_uart4 P1_26_K24_uart4_txd P1_28_K22_uart4_rxd
pin_group P1_20_P2_20_uart4 P1_20_uart4_txd P2_20_uart4_rxd
pin_group P2_05_P2_07_uart5 P2_05_C15_uart5_rxd P2_07_E15_uart5_txd
pin_group P2_24_P2_33_uart5 P2_24_uart5_rxd P2_33_uart5_txd
pin_group P1_10_P1_12_uart6 P1_10_B19_uart6_rxd P1_12_A19_uart6_txd
pin_group P2_18_P2_35_uart6 P2_18_uart6_rxd P2_35_uart6_txd

pin_group P2_05_P2_07_mcan0 P2_05_C15_mcan0_tx P2_07_E15_mcan0_rx
pin_group P1_26_P1_28_mcu_mcan0 P1_26_D6_mcu_mcan0_tx P1_28_B3_mcu_mcan0_rx
pin_group P2_09_P2_11_mcu_mcan1 P2_09_D4_mcu_mcan1_rx P2_11_E5_mcu_mcan1_tx

pin_group P2_spi0 P2_29_A14_spi0_clk P2_31_A13_spi0_cs0 P2_27_spi0_d0 P2_25_spi0_d1
pin_group P1_spi2 P1_08_spi2_clk P1_06_E19_spi2_cs0 P1_10_B19_spi2_d0 P1_12_A19_spi2_d1

board_finish
