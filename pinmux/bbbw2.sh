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

#Some header pins are shared with HDMI, these are marked "HDMI pin". They can only be used
#with HDMI off. HDMI is on by default.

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
pin P8_17        T22
pin P8_19_U24    U24
pin P8_19_E19    E19
pin P8_21        AA19
pin P8_23        AE21
#TODO: AB22 is P8_25 in the schematic, but the board .dts uses it as MDIO0_MDIO for the
#Ethernet PHY (mdio0_pins_default), fix this before P8_25 is used.
pin P8_25        AB22
pin P8_27        AC25
pin P8_29        AB24
pin P8_31        Y22
pin P8_33_AA24   AA24
pin P8_33_P25    P25
pin P8_35        AB25
pin P8_37_V21    V21
pin P8_37_C5     C5
pin P8_39        Y23
pin P8_41        Y25
pin P8_43        W25
pin P8_45        U22

#P8_02: GND
pin P8_04        AE23
pin P8_06        AB20
pin P8_08        AC21
pin P8_10        AE22
pin P8_12        R21
pin P8_14        T24
pin P8_16        R25
pin P8_18        V25
pin P8_20        AD22
pin P8_22        AD23
#TODO: AD24 is also MDIO0_MDC for the Ethernet PHY in the board .dts, same as P8_25.
pin P8_24        AD24
pin P8_26        B20
pin P8_28        AC24
pin P8_30        Y20
pin P8_32        AA21
pin P8_34        AA23
pin P8_36        V20
pin P8_38_W21    W21
pin P8_38_B4     B4
pin P8_40        AA25
pin P8_42        Y24
pin P8_44        W24
pin P8_46        V24

#P9_01: GND
#P9_03: VDD_3V3
#P9_05: VDD_5V
#P9_07: SYS_5V
#P9_09: PWR_BTN, EN/PB/VSENSE of the PMIC (TPS6521903RHBR)
#A23 and B23 are 1.8V (VDDSHV6, shared with the WiFi), a PCA9306 shifts both to 3.3V on
#the header.
pin P9_11        A23
pin P9_13        B23
pin P9_15_E5     E5
pin P9_15_C13    C13
pin P9_17_A13    A13
pin P9_17_B17    B17
pin P9_19_K22    K22
pin P9_19_B3     B3
pin P9_21_B13    B13
pin P9_21_A19    A19
#D20 goes through a TMUX1574 (EXP_SW_SEL13), to the header or to the HDMI bridge (IT6263
#WS_SPDIF, as HDMI_MCASP0_AFSX): HDMI pin, see above.
pin P9_23        D20
pin P9_25        K25
pin P9_27_P22    P22
pin P9_27_H21    H21
pin P9_29        J22
pin P9_31_J25    J25
pin P9_31_M24    M24

#The analog pins go to an MSPM0L1105, its Zephyr firmware emulates an I2C ADC for Linux. It
#is on mcu_i2c0 (D10 SDA, A8 SCL), like the PCA9535 of the EXP_SW_SEL* switches.
#TODO: the I2C address is not verified yet, and the .dts has no node for it.
#
#Header  Input  Schematic  MSPM0
#P9_33:  AIN4   ADC_CH4    PA20 (A6)
#P9_35:  AIN6   ADC_CH6    PA15 (A9)
#P9_37:  AIN2   ADC_CH2    PA24 (A3)
#P9_39:  AIN0   ADC_CH0    PA26 (A1)

pin P9_41        A18
#P9_43: GND
#P9_45: GND
#TODO: the even pins of P9

board_finish
