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

source "$(dirname "$0")/lib/board.sh"

board_start

#Header pins with two or three balls have an external switch (EXP_SW_SEL*), so only one of
#them is connected.
#
#TODO: UART1 is used by the TIFS firmware, disable this or move it to another port
#like on PocketBeagle 2, before UART1_TXD on P8_13 (A20) can be used.

#Some header pins are shared with HDMI, these are marked "HDMI pin". They can only be used
#with HDMI off. HDMI is on by default. EXP_SW_SEL13 switches them all at once.

#Names of the switches, <side A>_<side B>_SELx for EXP_SW_SELx. Side A is low, side B is high.
#A 16 bit LCD needs all LCD16_* on side A, a 24 bit LCD also needs LCD24_*.
#SEL  Name               Side A                     Side B
#1    GPIO_PRU1_SEL1     GPIO                       PRU1, RGMII2, McASP2
#2    LCD16_WKUP_SEL2    LCD, PRU0, PRU1, UART6     WKUP_UART0
#3    LCD24_PWM0_SEL3    LCD, PRU0, UART5           EHRPWM0, MCU_MCAN1_TX
#4    GPIO_GND_SEL4      GPIO                       GND
#5    I2C2_CAN0_SEL5     I2C2, PRU0, UART4          MCU_MCAN0
#6    LCD16_PRU0_SEL6    LCD, PRU0, PRU1            PRU0, MCASP1_AXR3
#7    SPI1_PRU0_SEL7     SPI1, UART6, MCU_MCAN1_RX  PRU0, McASP1
#8    SPI0_I2C1_SEL8     SPI0, EHRPWM1              I2C1, UART6, SPI2
#9    PRU_SPI1CS1_SEL9   PRU0, PRU1                 SPI1_CS1
#10   PRU_AFSR_SEL10     PRU0, PRU1                 MCASP1_AFSR
#11   SERIAL_PRU_SEL11   UART5, MCAN0 or I2C0       PRU0, PRU1
#12   UART5_I2C0_SEL12   UART5, MCAN0               I2C0
#13   HDMI_HEADER_SEL13  HDMI audio                 header

#Switches, EXP_SW_SEL1 to 13 are P00 to P07 and P10 to P14 of the PCA9535. Unused channels
#are not listed. The chips are:
#TMUX1574RSVR:       4 channels, EN is grounded
#TMUX121NKGR:        2 channels
#SN74LVC1G3157DSFR:  1 channel ("-"), side A is B1 and side B is B2
#
#One ball, to HDMI or to the header:
#SEL  Chip           Channel  Ball  Side A              Side B
#13   TMUX1574       1        B20   HDMI_MCASP0_ACLKX   P8_26 (through side A of SEL4)
#13   TMUX1574       2        D20   HDMI_MCASP0_AFSX    P9_23
#13   TMUX1574       3        E18   HDMI_MCASP0_AXR0    P9_16
#13   TMUX1574       4        B18   HDMI_MCASP0_AXR1    P9_14
#
#One header pin, to one of its balls:
#SEL  Chip           Channel  Header  Side A  Side B
#1    TMUX121        1        P8_07   B8      AD21
#1    TMUX121        2        P8_09   C6      AC20
#2    TMUX121        1        P8_37   V21     C5      (C5 has a 3.3V pull-up)
#2    TMUX121        2        P8_38   W21     B4
#3    TMUX121        1        P8_13   U25     A20
#3    TMUX121        2        P8_19   U24     E19
#3    SN74LVC1G3157  -        P9_15   C13     E5      (E5 has a 3.3V pull-up for CAN)
#4    TMUX121        1        P8_18   V25     GND
#4    TMUX121        2        P8_26   B20     GND     (B20 comes from side B of SEL13)
#5    TMUX121        1        P9_19   K22     B3
#5    TMUX121        2        P9_20   K24     D6      (D6 has a 3.3V pull-up for CAN)
#6    SN74LVC1G3157  -        P8_33   AA24    P25
#7    TMUX1574       1        P9_28   J23     L23     (J23 has a 3.3V pull-up)
#7    TMUX1574       3        P9_30   H25     L25
#7    TMUX1574       4        P9_31   J25     M24
#7    SN74LVC1G3157  -        P9_12   D4      E24
#8    TMUX1574       1        P9_21   B13     A19     (A19 has a 3.3V pull-up)
#8    TMUX1574       2        P9_22   A14     B19
#8    TMUX1574       3        P9_17   A13     B17
#8    TMUX1574       4        P9_18   B14     A17
#9    SN74LVC1G3157  -        P9_42   M25     H21     (not together with SEL10 on B)
#10   SN74LVC1G3157  -        P9_27   P22     H21     (not together with SEL9 on B)
#11   SN74LVC1G3157  -        P9_24   E15/B16 P24     (SEL12 selects E15 or B16)
#12   TMUX121        1        P9_24   E15     B16     (E15 has a 3.3V pull-up)
#12   TMUX121        2        P9_26   C15     A16

#I2C pairs, all three can be used at the same time. Each has a group with both pins.
#Bus         SCL          SDA          Switches            Not usable then
#main_i2c2   P9_19 (K22)  P9_20 (K24)  SEL5=A              MCU_MCAN0
#main_i2c1   P9_17 (B17)  P9_18 (A17)  SEL8=B              SPI0, EHRPWM1 on P9_21/22
#main_i2c0   P9_24 (B16)  P9_26 (A16)  SEL11=A, SEL12=B    UART5 and MCAN0 on P9_24/26
#main_i2c0 is shared with the HDMI bridge at 0x4c, use the other two first.

#UART pairs, RX and TX as seen from the SoC, UART2 to 6 can be used at the same time. Each has
#a group with both pins. LCD16 is used by any LCD, LCD24 only by a 24 bit one.
#Bus         RX            TX            Switches          Shared with
#main_uart1  P9_17 (B17)   P9_18 (A17)   SEL8=B            I2C1, SPI0
#main_uart1  P8_19 (E19)   P8_13 (A20)   SEL3=B            EHRPWM0, LCD24
#main_uart2  P8_15 (R24)   P8_16 (R25)   -                 LCD24
#main_uart2  P8_45 (U22)   P8_46 (V24)   -                 LCD16
#main_uart3  P8_11 (T25)   P8_12 (R21)   -                 LCD24
#main_uart3  P8_43 (W25)   P8_44 (W24)   -                 LCD16
#main_uart4  P9_11 (A23)   P9_13 (B23)   -
#main_uart4  P9_19 (K22)   P9_20 (K24)   SEL5=A            I2C2
#main_uart4  P8_17 (T22)   P8_14 (T24)   -                 LCD24
#main_uart4  P8_41 (Y25)   P8_42 (Y24)   -                 LCD16
#main_uart5  P9_26 (C15)   P9_24 (E15)   SEL11=A, SEL12=A  MCAN0
#main_uart5  P9_42 (H21)   P9_12 (E24)   SEL7=B, SEL9=B    SPI1
#main_uart5  P9_27 (H21)   P9_12 (E24)   SEL7=B, SEL10=B   SPI1
#main_uart5  P8_13 (U25)   P8_19 (U24)   SEL3=A            LCD24
#main_uart5  P8_39 (Y23)   P8_40 (AA25)  -                 LCD16
#main_uart6  P9_22 (B19)   P9_21 (A19)   SEL8=B            SPI0
#main_uart6  P9_28 (J23)   P9_31 (J25)   SEL7=A            SPI1
#main_uart6  P8_37 (V21)   P8_38 (W21)   SEL2=A            LCD16
#main_uart6  P8_18 (V25)   P9_25 (K25)   SEL4=A            - (see the RC table)
#wkup_uart0  P8_38 (B4)    P8_37 (C5)    SEL2=B            LCD16
#main_uart1 is reserved for the TIFS firmware. wkup_uart0 is used by the Device Manager firmware
#on PocketBeagle 2, check this before using it.

#CAN pairs, all three can be used at the same time. Each has a group with both pins, and needs a
#CAN transceiver.
#Bus         RX           TX           Switches           Not usable then
#main_mcan0  P9_24 (E15)  P9_26 (C15)  SEL11=A, SEL12=A   UART5 and I2C0 on P9_24/26
#mcu_mcan0   P9_19 (B3)   P9_20 (D6)   SEL5=B             I2C2, UART4 on P9_19/20
#mcu_mcan1   P9_12 (D4)   P9_15 (E5)   SEL7=A, SEL3=B     UART5 on P9_12, LCD24

#SPI buses. Each has a group with CLK, one chip select, D0 and D1. The driver reads on D0 and
#writes on D1, an overlay can swap this with ti,pindir-d0-out-d1-in.
#Bus        CLK          CS           D0           D1           Switches  Not usable then
#main_spi0  P9_22 (A14)  P9_17 (A13)  P9_21 (B13)  P9_18 (B14)  SEL8=A    I2C1, SPI2, UART1 on P9_17/18
#main_spi1  P9_31 (J25)  P9_28 (J23)  P9_30 (H25)  P9_29 (J22)  SEL7=A    UART6 on P9_28/31
#main_spi2  P9_18 (A17)  P9_17 (B17)  P9_22 (B19)  P9_21 (A19)  SEL8=B    SPI0, I2C1, UART1 on P9_17/18
#These use CS0, only main_spi2 uses CS1. More chip selects: main_spi0 CS1 on P9_15 (C13, SEL3=A),
#main_spi1 CS1 on P9_42 (H21, SEL9=B) or P9_27 (H21, SEL10=B).

#RC receiver inputs, for example for ArduPilot. The PocketBeagle 2 cape uses PR0_ECAP0, the PRU
#firmware has to decode the pulses there. Do not connect a receiver with a 5V signal.
#Input       Pin           Mode  Switches  Notes
#main_uart6  P8_18 (V25)   3     SEL4=A    CRSF/ELRS, SBUS needs an inverter, TX is on P9_25
#PR0_ECAP0   P8_07 (AD21)  5     SEL1=B    PPM, SBUS
#PR0_ECAP0   P8_28 (AC24)  8     -         PPM, SBUS, shared with LCD16 (VOUT0_PCLK)
#PR0_ECAP0   P9_16 (E18)   1     SEL13=B   PPM, SBUS, HDMI pin
#TODO: PR0_ECAP0 has no nodes, there is no rule for it in lib/pinmux.sh.

#P8_01: GND
pin P8_03        Y18
pin P8_05        AA18
pin P8_07_AD21   AD21 P8_07
pin P8_07_B8     B8   P8_07
pin P8_09_AC20   AC20 P8_09
pin P8_09_C6     C6   P8_09
pin P8_11        T25
pin P8_13_U25    U25  P8_13
pin P8_13_A20    A20  P8_13
pin P8_15        R24
pin P8_17        T22
pin P8_19_U24    U24  P8_19
pin P8_19_E19    E19  P8_19
pin P8_21        AA19
pin P8_23        AE21
#TODO: AB22 is P8_25 in the schematic, but the board .dts uses it as MDIO0_MDIO for the
#Ethernet PHY (mdio0_pins_default), fix this before P8_25 is used.
pin P8_25        AB22
pin P8_27        AC25
pin P8_29        AB24
pin P8_31        Y22
pin P8_33_AA24   AA24 P8_33
pin P8_33_P25    P25  P8_33
pin P8_35        AB25
pin P8_37_V21    V21  P8_37
pin P8_37_C5     C5   P8_37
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
#P8_18 is only connected to V25 with SEL4 on side A, side B is GND.
pin P8_18        V25
pin P8_20        AD22
pin P8_22        AD23
#TODO: AD24 is also MDIO0_MDC for the Ethernet PHY in the board .dts, same as P8_25.
pin P8_24        AD24
#HDMI pin, see above: B20 is HDMI_MCASP0_ACLKX. Also needs SEL4 on side A, side B is GND.
pin P8_26        B20
pin P8_28        AC24
pin P8_30        Y20
pin P8_32        AA21
pin P8_34        AA23
pin P8_36        V20
pin P8_38_W21    W21  P8_38
pin P8_38_B4     B4   P8_38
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
pin P9_15_E5     E5   P9_15
pin P9_15_C13    C13  P9_15
pin P9_17_A13    A13  P9_17
pin P9_17_B17    B17  P9_17
pin P9_19_K22    K22  P9_19
pin P9_19_B3     B3   P9_19
pin P9_21_B13    B13  P9_21
pin P9_21_A19    A19  P9_21
#HDMI pin, see above: D20 is HDMI_MCASP0_AFSX, WS_SPDIF of the HDMI bridge (IT6263).
pin P9_23        D20
pin P9_25        K25
#H21 is also on P9_42, only use it on one of them at a time.
pin P9_27_P22    P22  P9_27
pin P9_27_H21    H21  P9_27
pin P9_29        J22
pin P9_31_J25    J25  P9_31
pin P9_31_M24    M24  P9_31

#The analog pins go to an MSPM0L1105, its Zephyr firmware emulates an I2C ADC for Linux. It
#is on mcu_i2c0 (D10 SDA, A8 SCL), like the PCA9535 of the EXP_SW_SEL* switches.
#TODO: the I2C address is not verified yet, and the .dts has no node for it.
#
#Header  Input  Schematic  MSPM0
#P9_39:  AIN0   ADC_CH0    PA26 (A1)
#P9_40:  AIN1   ADC_CH1    PA25 (A2)
#P9_37:  AIN2   ADC_CH2    PA24 (A3)
#P9_38:  AIN3   ADC_CH3    PA22 (A4)
#P9_33:  AIN4   ADC_CH4    PA20 (A6)
#P9_36:  AIN5   ADC_CH5    PA16 (A8)
#P9_35:  AIN6   ADC_CH6    PA15 (A9)
#P9_32:  AIN7   ADC_CH7    PA18 (A7), also BSL_invoke of its bootloader

pin P9_41        A18
#P9_43: GND
#P9_45: GND

#P9_02: GND
#P9_04: VDD_3V3
#P9_06: VDD_5V
#P9_08: SYS_5V
#P9_10: PMIC_RSTOUT, nRSTOUT of the PMIC (TPS6521903RHBR)
pin P9_12_D4     D4   P9_12
pin P9_12_E24    E24  P9_12
#HDMI pin, see above: B18 is HDMI_MCASP0_AXR1.
pin P9_14        B18
#HDMI pin, see above: E18 is HDMI_MCASP0_AXR0.
pin P9_16        E18
pin P9_18_B14    B14  P9_18
pin P9_18_A17    A17  P9_18
pin P9_20_K24    K24  P9_20
pin P9_20_D6     D6   P9_20
pin P9_22_A14    A14  P9_22
pin P9_22_B19    B19  P9_22
#B16 is the I2C0_SCL of the HDMI bridge (main_i2c0 in the .dts), any other mode of it breaks
#HDMI.
pin P9_24_E15    E15  P9_24
pin P9_24_B16    B16  P9_24
pin P9_24_P24    P24  P9_24
#A16 is the I2C0_SDA of the HDMI bridge, same as B16 on P9_24.
pin P9_26_C15    C15  P9_26
pin P9_26_A16    A16  P9_26
pin P9_28_J23    J23  P9_28
pin P9_28_L23    L23  P9_28
pin P9_30_H25    H25  P9_30
pin P9_30_L25    L25  P9_30
#P9_32: AIN7, see the MSPM0L1105 table above (VDD_ADC on the BeagleBone Black)
#P9_34: GND
#P9_36: AIN5, see the MSPM0L1105 table above
#P9_38: AIN3, see the MSPM0L1105 table above
#P9_40: AIN1, see the MSPM0L1105 table above
#H21 goes to P9_27 and P9_42, only use it on one of them at a time.
pin P9_42_M25    M25  P9_42
pin P9_42_H21    H21  P9_42
#P9_44: GND
#P9_46: GND

pin_group P9_17_P9_18_i2c1 P9_17_B17_i2c P9_18_A17_i2c
pin_group P9_19_P9_20_i2c2 P9_19_K22_i2c P9_20_K24_i2c
pin_group P9_24_P9_26_i2c0 P9_24_B16_i2c P9_26_A16_i2c

pin_group P9_17_P9_18_uart1 P9_17_B17_uart1_rxd P9_18_A17_uart1_txd
pin_group P8_13_P8_19_uart1 P8_13_A20_uart1_txd P8_19_E19_uart1_rxd
pin_group P8_15_P8_16_uart2 P8_15_uart2_rxd P8_16_uart2_txd
pin_group P8_45_P8_46_uart2 P8_45_uart2_rxd P8_46_uart2_txd
pin_group P8_11_P8_12_uart3 P8_11_uart3_rxd P8_12_uart3_txd
pin_group P8_43_P8_44_uart3 P8_43_uart3_rxd P8_44_uart3_txd
pin_group P9_11_P9_13_uart4 P9_11_uart4_rxd P9_13_uart4_txd
pin_group P9_19_P9_20_uart4 P9_19_K22_uart4_rxd P9_20_K24_uart4_txd
pin_group P8_14_P8_17_uart4 P8_14_uart4_txd P8_17_uart4_rxd
pin_group P8_41_P8_42_uart4 P8_41_uart4_rxd P8_42_uart4_txd
pin_group P9_24_P9_26_uart5 P9_24_E15_uart5_txd P9_26_C15_uart5_rxd
pin_group P9_12_P9_42_uart5 P9_12_E24_uart5_txd P9_42_H21_uart5_rxd
pin_group P9_12_P9_27_uart5 P9_12_E24_uart5_txd P9_27_H21_uart5_rxd
pin_group P8_13_P8_19_uart5 P8_13_U25_uart5_rxd P8_19_U24_uart5_txd
pin_group P8_39_P8_40_uart5 P8_39_uart5_rxd P8_40_uart5_txd
pin_group P9_21_P9_22_uart6 P9_21_A19_uart6_txd P9_22_B19_uart6_rxd
pin_group P9_28_P9_31_uart6 P9_28_J23_uart6_rxd P9_31_J25_uart6_txd
pin_group P8_37_P8_38_uart6 P8_37_V21_uart6_rxd P8_38_W21_uart6_txd
pin_group P8_18_P9_25_uart6 P8_18_uart6_rxd P9_25_uart6_txd
pin_group P8_37_P8_38_wkup_uart0 P8_37_C5_wkup_uart0_txd P8_38_B4_wkup_uart0_rxd

pin_group P9_24_P9_26_mcan0 P9_24_E15_mcan0_rx P9_26_C15_mcan0_tx
pin_group P9_19_P9_20_mcu_mcan0 P9_19_B3_mcu_mcan0_rx P9_20_D6_mcu_mcan0_tx
pin_group P9_12_P9_15_mcu_mcan1 P9_12_D4_mcu_mcan1_rx P9_15_E5_mcu_mcan1_tx

pin_group P9_spi0 P9_22_A14_spi0_clk P9_17_A13_spi0_cs0 P9_21_B13_spi0_d0 P9_18_B14_spi0_d1
pin_group P9_spi1 P9_31_J25_spi1_clk P9_28_J23_spi1_cs0 P9_30_H25_spi1_d0 P9_29_spi1_d1
pin_group P9_spi2 P9_18_A17_spi2_clk P9_17_B17_spi2_cs1 P9_22_B19_spi2_d0 P9_21_A19_spi2_d1

board_finish
