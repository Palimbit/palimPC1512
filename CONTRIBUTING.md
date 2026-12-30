# Contributing to palimPC1512

## Source files

The core has to build from this repository and its submodules alone.
`config/build-inputs.json` lists every compiled file with its hash, and
`tools/prepare.py` and `tools/build.py` work from that list. When you change
RTL, change the file in the repository and update its hash in that file.
Do not depend on a file that only exists in a build directory.

Components are compiled unchanged. A change to a component belongs in the
repository of that component.

## Files that are not in the repository

The BIOS, the character generator, option ROMs and disks belong to each user. Do not add
them to the repository or embed them in a bitstream.

## Tests

Run `tools/check_lint.py` and the simulations after changing RTL.
Say separately what was simulated, what was checked in fit and timing, and what
was tried on a real board, because one does not prove the others.

The SiDi has very little room left. After any change to the RTL, build both
boards again and compare area and timing with the record in `verification/`.

## Licenses

The project's own files are GPL-3.0-or-later, copyright rtzor (Palimbit). Files
by other authors keep their license, headers and credits. Do not edit the
notices in `boards/mister/sys` or `rtl/jtopl*.v`.
