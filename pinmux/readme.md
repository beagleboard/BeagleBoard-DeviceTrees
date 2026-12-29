needs: jq installed

Generate the files in `board/`, run this in `pinmux/`:

    ./pocketbeagle2.sh

Check the style of the generated files, and that they compile and apply to the
device tree of the board (needs dtc and cpp):

    ./check.sh
    ./check.sh pocketbeagle2
