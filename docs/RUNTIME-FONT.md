# User-supplied character ROM

The PC1512 character ROM is a separate 8 KiB device, not part of the 16 KiB
system BIOS. The original `40045.ic127` data must be supplied by the user.
This core loads it into FPGA RAM after configuration; neither synthesis nor
RBF generation reads the ROM or a compressed derivative of it.

## Files and menus

| Board | System BIOS | Character ROM | HD option ROM |
| --- | --- | --- | --- |
| SiDi | PC1512.ROM, 16 KiB | PC1512.R04, exactly 8 KiB | PC1512.R03, 4 KiB |
| MiSTer, games/PC1512 | boot.rom, 16 KiB | boot1.rom, exactly 8 KiB | Drives / HD controller ROM, 4 KiB |

The raw character file contains four consecutive banks of 256 characters,
eight bytes per character, with the original byte/bit order unchanged. Do not
concatenate it with the BIOS or interleave it with an odd/even BIOS dump.
Changing a filename does not convert its contents.

SiDi has one `Load BIOS` and one `Load font` entry under Machine and one
`HD controller ROM` entry under Drives. Select the character file through
**Load font**, not either ROM entry. The preserved reference
MiST firmware `96a5bf2d551d2dec14057cc45f592be8e6a76dd9` searches the core's
`.ROM` and `.R01`..`.R06` files, so `.R04` is the automatic font slot. Directory
search order and the autoload behaviour of the ATH231214 firmware still need
confirming on a board; manual loading uses the same unchanged firmware API.
The FPGA accepts the full byte indices 4 and the ordinal alias 6; high-bit
aliases are not accepted. Existing BIOS indices 0/1/2 and HD indices 3/5 retain
their separate checks and destinations.

The manual SiDi font picker filters `*.ROM`: for that route name the user's
8 KiB file `FONT.ROM`. `PC1512.R04` is its automatic-loader filename. Those
are byte-identical user file naming choices, not a conversion or a supplied ROM.

MiSTer's manual entry is **Machine / Load font**, ioctl index 4. Stock Main's
`boot1.rom` is index 64 (`[15:6]=1`, `[5:0]=0`), so that full index is also
accepted for this one target. Index 1 is not substituted for it. See the
[official hps_io interface](https://mister-devel.github.io/MkDocs_MiSTer/developer/hps_io/).
The transport tests exercise both manual and automatic encodings; they do not
execute Main/ARM firmware or prove physical filesystem loading.

With an SD boot, provide the user's files at those locations. With a temporary
JTAG configuration the host may not run its cold autoload sequence: use the
menu to load Font and BIOS. Either loading order is supported. Mount A before
the BIOS's disk boot. No ARM firmware change is needed.

## Transfer and reset contract

The payload must contain exactly 8,192 ordered bytes. SiDi supplies bytes;
MiSTer supplies little-endian 16-bit words. With load verification (see
below) the font RAM performs a CRC32 readback over all bytes and only then
asserts `font_ready`. Short, oversized, misaddressed, aborted or
target-changing transfers leave it invalid, and so does corrupted data when
verification is on. A complete retry replaces the whole font and can recover
validity.

At cold reset the font is invalid and visible glyph bits are zero. The CPU
requires both verified BIOS and font, plus the existing initialization/reset
conditions. The menu and video service clocks continue independently. Loading
the font resets/holds the guest while the transfer/readback completes; it does
not overwrite the system or HD ROM. An ordinary warm reset retains the font.

The character store uses eight uninitialized 4,096 x 2-bit FPGA RAM planes,
with no `$readmemh`, MIF or built-in glyph data. Loader writes, readback and
glyph reads all use the rising service edge: a glyph read takes its address
at the dot that starts a character, and the read port holds that glyph for
the rest of the character. `tools/test_font_path.py` checks that the visible
glyph timing matches the earlier falling-edge read clock for clock.

The synthesis path uses explicit `altsyncram` port geometry to prevent automatic
RAM merging/duplication. These are authored interface instances; the Intel
implementation and simulator models are separately installed tools, not copied
into this repository. The portable test model has the same visible contract.
The installed vendor model is also tested in both device-family profiles,
including a negative control that adds an unwanted output cycle.

## Source, rights and tests

The wrapper and the runtime loader/store are GPL-3.0-or-later, copyright
rtzor (Palimbit). User ROM
contents remain under their own rights; they are not supplied or relicensed.
The original font must not enter source archives, RBF assets or release ZIPs.

Tests cover both bus widths, every bank/character/row, missing/short/long/bad
address/abort/retry/reset cases, a deliberately corrupted RAM write, SiDi's
actual SPI endpoint, MiSTer's decoded transport, and the retained management
bank. The original local font can additionally be read as external test data;
it is never linked into the simulator or FPGA image. BIOS/DOS execution and a
new physical-board boot are separate checks, not implied by these results.

The directed SiDi test also sends the font immediately after the BIOS, while
SDRAM readback is still active. The font has an independent byte counter and
BRAM transfer path, so correctness does not depend on an artificial host delay.
[verification/runtime-font-validation.json](../verification/runtime-font-validation.json)
records the qualification of the runtime font, with the resources, board
gates, report hashes and negative controls of that revision.

## Load verification as a build option

With load verification a CRC of the transfer is compared with a CRC read back
from the memory before the machine is released. It is a build option, the
macro `PC1512_LOAD_VERIFY`. The MiSTer build has it on. The SiDi build has it
off to save about 390 logic elements: the BIOS, the hard disk ROM and the font
are then accepted when their size and order are right, and corrupted data is
not detected. Define the macro in `boards/sidi/pc1512.qsf` to get the
verifying loaders back, for instance to diagnose a board. The current fit and
timing figures are in the latest `verification/build-*.json` record. Cold
autoload, POST and DOS with the separate font file remain checks on a board.
