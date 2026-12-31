needs: jq installed

Generate the files in `board/`, from any directory:

    ./pocketbeagle2.sh

Overlays which are not generated anymore are removed, and at the end it lists the
signals it has no rule for.

Check the style of the generated files, and that they compile and apply to the
device tree of the board (needs dtc and cpp):

    ./check.sh
    ./check.sh pocketbeagle2

## Add a new board

1. Copy the script of the board with the closest SoC, for example
   `pocketbeagle2.sh` to `newboard.sh`. All settings are described at the top of
   `lib/board.sh`.

2. Set `board` to the name of the script without `.sh`, and `k3name` to the name of
   the board `.dts` in `src/arm64/ti/` without `.dts`. `check.sh` needs both.

3. For a new SoC, set `json_dir` and `json_file` to its directory and file in
   `dist/deviceData/` of SysConfig. The first run downloads it. Do not commit the
   `*.json`, the license does not allow it.

4. Set `package_id`, this lists the packages of the SoC. The name has to match the
   package in the datasheet:

       jq -r '.packages | to_entries[] | "\(.key) \(.value.name)"' AM62x.json

5. Set the `*_iopad` macros from `src/arm64/ti/k3-pinctrl.h`, and the `*_pmx`
   labels from the `pinctrl@` nodes in the `.dtsi` files of the SoC.

6. Set `pwm_nodes` and `pwm_overlays`, only with labels that exist in the device
   tree of the board. For a first run both can be empty.

7. List the balls from the schematic, one `pin` line for each:

       pin P1_02_E18 E18 P1_02
       pin P1_02_AA19 AA19 P1_02
       pin P2_36 C13

   Two balls on the same header pin need their own label, and the same name. With
   `pin_disable="enable"` each node of one ball disables the other one. Only leave
   this off when the board has switches to select the ball, like `bbbw2.sh`.

8. Run the script. Look at the list of signals without a rule, and add the ones you
   need to `find_pin` in `lib/pinmux.sh`.

9. Compare a few register offsets in the generated file with the datasheet, then run
   `./check.sh newboard`. The board `.dts` has to include a
   `<k3name>-pinmux.dtsi`, the generated file is tested in place of it.
