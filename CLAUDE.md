# Notes for Claude

## Branches

- Every branch (`v6.18.x`, `v7.5.x`, ...) follows one kernel release and lives on
  its own. Never merge one into another or open a pull request between them.
- The default branch on the server is only for end users. It is not the "main"
  branch, whatever git or an app says. Work stays on the checked out branch.
- To stop tools from suggesting such a merge, set the default in the local clone:
  `git remote set-head origin <branch>`

## Commits

This repository is not the mainline kernel, but it is mainline for
beagleboard.org.

- Commit only when asked, with Robert's `Signed-off-by` (`git commit -s`) and
  one commit per board.
- Patches for the mainline kernel are different: do not add a `Signed-off-by`
  there, Robert reviews them and adds it. See
  `Documentation/process/coding-assistants.rst` in the kernel.

## Syncing with linux-next

- Each branch follows one kernel release (`v7.5.x` is for v7.5). Do not merge
  device trees from linux-next or mainline into it between the previous release
  and `-rc1`, wait until `-rc1` is tagged. This includes single changes.
- A difference from linux-next during that time is expected, not a missed sync.
- See `merge.md` for the commands. Local additions that were moved to a
  `*-pinmux.dtsi` must not be merged back into the `.dts` or SoC files.

## Boards maintained by Robert Nelson

Robert is the maintainer of these boards in `src/arm64/ti/` and sends the
changes to mainline:

- `k3-j721e-beagleboneai64`
- `k3-am67a-beagley-ai`
- `k3-am62-pocketbeagle2`
- `k3-am625-beagleplay`
- `k3-am6254-boneblack-wireless2`

Coding style can be fixed in these with `dt_fix_style`, also where that makes
the file differ from the current mainline copy:

```
make dt_fix_style DTBS=src/arm64/ti/<board>.dtb
```

Robert also tests this board, but is not its maintainer:

- `k3-am625-sancloud-bbe-2`: `k3-am6254-boneblack-wireless2` was forked from this
  design, so compare the two when one has a problem. The prototype does not boot
  yet (December 2026), leave its GPIO and pinmux settings alone until it does.

`tools/check-boards.sh` runs `dtbs_check` and `dt_check_style` on all of these.
Its `-f` option only runs `dt_fix_style` on the maintained boards.

Ask before changing the style of any other board. Files synced from mainline
should stay easy to compare with it.

## Coding style

- `make dt_check_style` has to be clean in `relaxed` mode, `strict` is a hint.
- Leave `pinctrl-single,pins = <` blocks indented by one extra tab. `strict`
  asks to align them after the `<`, but the TI files in mainline do not.
- `*-pinmux.dtsi` files are local only and never go to mainline. Local additions
  like `base_dtb` belong there, not in the `.dts`.
- `Bindings/` is an unmodified copy from the stable kernel branch `linux-7.3.y`,
  only change it with `tools/sync-linux-stable.sh`. Do not sync it from
  linux-next on this branch.
- `tools/dt-check-style` is an unmodified copy from linux-next, picked from the
  newest version branch.
