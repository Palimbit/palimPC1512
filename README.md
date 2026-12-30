# palimPC1512

An FPGA recreation of the Amstrad PC1512, the PC-compatible that Amstrad
launched in 1986 with an 8086 at 8 MHz. It runs on the SiDi board and on
MiSTer, and is written in SystemVerilog.

**License: [GPL-3.0-or-later](LICENSE).** It is free software, and anything
built from it has to be distributed with its source under the same terms.
Some parts come from other authors and keep their own licenses and credits;
see [License](#license).

Core by rtzor, [palimbit.com](https://palimbit.com). This project is not
affiliated with or endorsed by Amstrad.

## Status

The core starts the original Amstrad BIOS and MS-DOS 3.20 from a floppy disk
or from the hard disk. You can format disks, copy files and keep your settings
from one day to the next. It is still an experimental first version, so keep a
copy of any disk image you care about before you let the PC write to it.

You supply the BIOS, the character generator and the ROM of the hard disk
controller yourself. [First start](#first-start) says where each file goes.

Both bitstreams build from this repository and pass their timing checks, with
one exception on the SiDi that is explained under [Building](#building).

## What has been tried

The bitstreams of version 0.1.0 were built on 30 December 2026, and
[RELEASE.json](RELEASE.json) gives their SHA-256. They differ from the builds
of 28 December in these things:

- After you change a floppy image the drive stays empty for 4 seconds instead
  of 4.5.
- On the MiSTer the HDMI clock is tied to the PLL output that the framework
  reprograms.
- Port 64h reads 00h, which Windows 2.03 needs to start.
- After a shift the CPU leaves the auxiliary carry flag as the chip does.

Most of the longer tests below were made with earlier builds.

**0.1.0 on the MiSTer.** This build started from the hard disk, opened Windows
2.03 with the pointer following the mouse, and went back to DOS. `CHKDSK C:`
found no errors, a game ran as far as the start of play, and the
About page showed `Version 0.1.0` and `Build 261230`. Each check was made once
and judged from screenshots.

**Changing disks during a copy, build with 3 seconds.** The image in B: was
changed 12 times in the middle of a copy, each time for a clean disk. DOS gave
an error in 10 of them. In the other 2 it reported the copy as good, although
the last part of the file was on the new disk, whose directory had been
overwritten. DOS was reading drive A: at that moment and did not look at B:
while it was empty. A real PC1512 would presumably do the same, but this has
not been measured on one.

**Earlier builds on the MiSTer, 25 to 27 December.** Disks of 360 and 720 KiB
were formatted and copied to, copies on the hard disk were compared, and the
PC kept its settings in a file and took the date and the time from the MiSTer.
Reset and Ctrl+Alt+Del worked while a program was reading the hard disk, and
also while a note of the AdLib was sounding. The speed was compared with a
real PC1512 by means of TOPBENCH; the figures are in [What is and is not
covered](#what-is-and-is-not-covered).

The disk images were also changed at bad moments. The image of B: was swapped
12 times in the middle of a copy: DOS gave an error every time, and once the
old disk was back in the drive, Retry finished the copy. Changing or removing
the image of C: restarted the PC. In another test the SD card stopped
answering. The image of C: was removed while DOS was copying to it, and
afterwards both Reset and Ctrl+Alt+Del started the PC from A:. With the MiSTer
program stopped for three seconds, the BIOS gave one error and the reads after
it were good, on A: and on C:. A file of 500,001 bytes copied on the hard disk
matched the original. On the SiDi the card that stops answering has only been
simulated, and without the BIOS.

**On the SiDi.** The author has tried the bitstream of version 0.1.0 on their own
SiDi, and it works well. There is no list of the individual checks, so none is
given here.
Earlier revisions ran on the board.

## Version

Version 0.1.0, experimental. [RELEASE.json](RELEASE.json) lists the version
and commit of each Palimbit component the core is built from, and the pinned
revisions of the parts by other authors. The menus show the
build date (the `v` line and the last line of the About page), and the About
page also shows the version number.

## How it was made

This core's own code was written with the help of generative AI, through
coding agents directed by the author. The author decides the design, supplies
the documentation and tests the core on the boards. The third-party components
are the work of their authors.

The tests in this repository and in its components are the evidence that it
works.

## Experimental, no warranty

Treat this as an experimental project for retrocomputing and learning. It is
not ready for production use and is not meant for commercial, industrial or
safety-related designs.

As the GPL says, it comes with no warranty of any kind. If you use it, you do
so at your own risk, and the author accepts no responsibility for the results.

## What it emulates

- 8086 CPU at 8 MHz.
- 512 KiB of RAM, or 640 KiB as a menu option.
- The PC1512 video system, with colour (PC-CM) and monochrome (PC-MM) monitor
  modes and the alternative character sets and languages of the machine.
- Floppy drive A, 360 KiB (160 to 360 KiB images), and optional drive B,
  720 KiB or 360 KiB.
- Optional 10 or 20 MB hard disk on an XT controller.
- Amstrad keyboard, mouse and joystick, serial port, parallel port and
  real-time clock with CMOS memory, kept in a settings file.
- PC speaker and an optional AdLib-compatible sound card. On MiSTer the
  sound card is AdLib, None or a Sound Blaster 2.0 (its DSP needs a firmware
  image you supply; IRQ 7 by default, DMA 1); the FM chip is one OPL2 for
  both. An optional MPU-401 MIDI interface in UART mode at 330h, IRQ 3,
  sends MIDI through the MiSTer UART (MidiLink). The default map has no
  conflict: hard disk IRQ 5/DMA 3, Sound Blaster IRQ 7/DMA 1, MPU-401 IRQ 3.
- Optional 2 MB EMS memory board.
- On MiSTer only, an optional 8087 numeric coprocessor in the main board
  socket (menu Machine, 8087; No, an empty socket, is the default). The
  SiDi has no 8087.
- Optional floppy and hard disk drive sounds: A: and a 360K B: sound like a
  5.25-inch drive, a 720K B: like a 3.5-inch drive.

The hard disk controller is an IBM/Xebec-compatible XT card, not the original
Amstrad one.

## What you need to supply

The BIOS, the character generator and any disk images belong to their owners
and are not in this repository, nor inside the bitstreams. You load them when
the core starts:

- the 16 KiB system BIOS,
- the 8 KiB character generator ROM,
- optionally the ROM of the hard disk controller, and your disk images.

[docs/SETUP.md](docs/SETUP.md) gives the file names each board expects, and
[docs/RUNTIME-FONT.md](docs/RUNTIME-FONT.md) explains how the character
generator is loaded.

## First start

- SiDi: put `PC1512.ROM` and the other ROM files in the root of the SD card.
  The firmware also mounts `PC1512.HD0` (A:), `PC1512.HD1` (B:),
  `PC1512.HD2` (C:) and `PC1512.HD3` (settings) from the root by itself.
- MiSTer: put the core in `_Computer` and `boot.rom` and the other ROM files
  in `games/PC1512`. Choose the disk images from the menu.
- With a floppy in A:, the PC starts from A:, not from the hard disk.
- A blank hard disk image does not start until it has been prepared with
  `FDISK` and `FORMAT C: /S`.

The file names, and what to check if the PC does not start, are in
[docs/SETUP.md](docs/SETUP.md).

## Components

The core uses seven Palimbit components as Git submodules under `vendor/`:

<!-- component table: tools/component_table.py -->
| Component | What it provides | Version | Commit | Boards | License |
| --- | --- | --- | --- | --- | --- |
| `palim8086` | The 8086 CPU | 0.1.0 | [`afc9178`](https://github.com/Palimbit/palim8086/commit/afc9178a5bd7d0e6b453bccfd64c6071e28b2ca4) | both | GPL-3.0-or-later |
| `palim8087` | The 8087 numeric coprocessor in the optional socket | 0.1.0 | [`77f7bfb`](https://github.com/Palimbit/palim8087/commit/77f7bfb6dd7917fd8ece4e2d34d33ac4489cb193) | MiSTer | GPL-3.0-or-later |
| `palimPCPeripherals` | Interrupt, DMA, timer, serial, clock and floppy controller chips; Amstrad keyboard and mouse; the MPU-401 in UART mode (MiSTer only) | 0.1.0 | [`6cfdd3c`](https://github.com/Palimbit/palimPCPeripherals/commit/6cfdd3c5e23a7458c8e527e6a772bb90eeedb6b1) | both | GPL-3.0-or-later |
| `palimXT-HDC` | The XT hard disk controller | 0.1.0 | [`1d00ef4`](https://github.com/Palimbit/palimXT-HDC/commit/1d00ef424a4477dfce4fe6587e10e1e13398c173) | both | GPL-3.0-or-later |
| `palimEMS` | The EMS memory board | 0.1.0 | [`4c299a7`](https://github.com/Palimbit/palimEMS/commit/4c299a706e89db40f6e3a275a9992d652771229a) | both | GPL-3.0-or-later |
| `palimDriveSound` | The drive sounds | 0.1.0 | [`aec9dc4`](https://github.com/Palimbit/palimDriveSound/commit/aec9dc4f02ed7804a20afb3c1e27d2898df11af4) | both | GPL-3.0-or-later |
| `palimSoundBlaster` | The Sound Blaster DSP microcontroller wiring and its image store | 0.1.0 | [`af4c8fe`](https://github.com/Palimbit/palimSoundBlaster/commit/af4c8fecbf0b654da15167659b2f675abcc5afd9) | MiSTer | GPL-3.0-or-later |

Parts by other authors:

| Part | Author | Revision | Boards | License |
| --- | --- | --- | --- | --- |
| JTOPL2 | Jose Tejada Gomez | [`7ac0c81`](https://github.com/jotego/jtopl/commit/7ac0c819ad274e208206f2acccbbde80aa06ed1a) | both | GPL-3.0-or-later |
| JT8051 | Jose Tejada Gomez | [`f64dbe2`](https://github.com/jotego/jtcores/commit/f64dbe2fd4a93df954d74248bf65b4abe8d97a57) | MiSTer | GPL-3.0-or-later |
| RetroDriveSounds, the floppy drive sounds | Andres del Campo | [`88a3fd4`](https://github.com/andresdelcampo/RetroDriveSounds/commit/88a3fd41050bc7c0f8f9c3240f3a97146d786e4a) | both | CC-BY-4.0 |
| IBMulator, the hard disk sound | Marco Bortolin | [`48b5bb7`](https://github.com/barotto/IBMulator/commit/48b5bb7a4733672e6fbc5c8b0e3b945ed5659e27) | both | GPL-3.0-or-later |
| MiSTer framework | Alexey Melnikov (Sorgelig) and the other authors named in each file | [`5dda373`](https://github.com/MiSTer-devel/Template_MiSTer/commit/5dda37366d02b04b8448da7b322235c1831af811) | MiSTer | GPL, [per file](docs/MISTER-LICENSES.md) |
<!-- end of component table -->

Fetch them with:

```sh
git submodule update --init
```

The components are compiled unchanged. In the release repository the
submodules point to the released components; in the development repository,
to their `-dev` repositories.

## Building

Everything that is compiled is listed in `config/build-inputs.json` and comes
from this repository or its submodules. No other file is needed, and no ROM
is read during the build.

You need Python 3.10 or later and Intel Quartus Prime Lite 21.1.

```sh
python tools/prepare.py sidi --output build/sidi
python tools/build.py build/sidi --quartus-bin /path/to/quartus/bin64
python tools/prepare.py mister --output build/mister
python tools/build.py build/mister --quartus-bin /path/to/quartus/bin64
```

The menu shows the date of the build. To repeat an earlier one, add its date to
`tools/build.py`, for example `--date 261230`.

`prepare.py` checks every source against its recorded hash and copies it into
a new directory. `build.py` runs synthesis, fitting and timing analysis there
and, only if timing passes, writes the bitstream. Next to it, it writes
`PC1512_README.txt`, the user notes from `dist/README.txt` for that board,
with the build date and the full third-party credits; ship it with the
bitstream. Nothing is written to a board or to an SD card.

`python tools/prepare.py sidi --verify-only` checks the sources without
building.

On the SiDi one timing path is covered by an exception instead of being
closed: the SPI data output towards the microcontroller of the board. With
the worst-case figures of that microcontroller it misses setup, so the build
checks a limit on the pin delay instead.
[docs/sidi-spi-miso-exception.md](docs/sidi-spi-miso-exception.md) explains
the exception and its limits.

If you want to change the core, read [CONTRIBUTING.md](CONTRIBUTING.md) first.

## Testing

The repository has simulations of the character generator loader, of the
board interfaces and of the video output. They need Verilator 5 and, for
`tools/test_font_primitive.py` only, Icarus Verilog and the Intel simulation
model of `altsyncram`. Each test writes into a new directory under `build/`.

```sh
python tools/test_prepare.py
python tools/check_release.py
python tools/test_runtime_font.py --output build/font --verilator /path/to/verilator
python tools/test_font_hosts.py --output build/sidi-common --verilator /path/to/verilator --suite sidi-common
python tools/test_font_hosts.py --output build/sidi-font --verilator /path/to/verilator --suite sidi-font
python tools/test_font_hosts.py --output build/mister-common --verilator /path/to/verilator --suite mister-common
python tools/test_font_path.py --output build/font-path --verilator /path/to/verilator
python tools/test_sidi_video.py --output build/sidi-video --verilator /path/to/verilator
python tools/test_mister_analog.py --output build/analog --verilator /path/to/verilator
python tools/test_mister_sound.py --output build/sound --verilator /path/to/verilator
python tools/test_dma_verify.py --output build/dma-verify --verilator /path/to/verilator
python tools/test_ndp_socket.py --output build/ndp --verilator /path/to/verilator
python tools/test_reset_stop.py --output build/reset --verilator /path/to/verilator
python tools/test_slow_card.py --output build/slow-card --verilator /path/to/verilator
```

`test_font_hosts.py` runs the SiDi management (menu, loaders, disks, NVR) or
the MiSTer `hps_io` host side with the font store; `test_font_path.py`
compares the character path clock for clock with a reference revision;
`test_sidi_video.py` and `test_mister_analog.py` check the line buffer at
15 kHz and 31 kHz.

`test_mister_sound.py` runs the MiSTer sound cards on the expansion bus: the
port decode of the AdLib and the Sound Blaster on the one OPL2, the DSP image
store, and the DSP microcontroller running a small test program written by
the tool (not the DSP firmware) through the reset answer, one DMA byte, the
DAC and the interrupt (IRQ 7 by default). A monitor fails the run if the card
ever requests DMA outside channel 1, and a channel 3 cycle must pass on to the
bus while the card has a request pending.

`test_dma_verify.py` runs floppy sector reads through the 8237A,
the DMA byte bridge and the floppy controller, in write mode and in verify
mode (42h, INT 13h function 04h, which the MS-DOS FORMAT command uses). A
verify has to take every byte from the
controller, end normally and write nothing to memory. The same bench has to
fail on a copy of the bridge that ends a verify without the device cycle.
The bench then runs the sequence of FORMAT: a track formatted with the
sector IDs read from memory, its nine sectors verified with EOT = 0 in the
command, as MS-DOS 3.20 does, and the same sectors written and read back.

`test_slow_card.py` runs
the disk module of each board with a card that takes 1.15 s to give a sector,
and takes C: out during a read and during a write while the host stops for one
second, as the MiSTer menu does. The request has to wait for its sector or for
the change of its image, and the images of the other drives have to stay in. A
transfer that breaks the protocol fails its request, and a restart of the PC or
a mounted image clears the fault. On the SiDi, 48 more cases move a sector after
the disk controller has given it up, or after its image has changed: no other
request may take it. The same benches have to fail on copies that give the
request up after a second, never clear the fault, or take a sector that was not
asked for. It needs no ROM.

`python tools/test_port_sweep.py --output build/<new> --verilator <dir>` runs a
small program on the whole machine that reads the 1,024 I/O ports and writes to
those without a device, byte by byte and then with words at even and odd ports,
also where the two bytes belong to different devices. It has to end, and no port
may raise the fault of the core. Then a forced error of the bus has to raise it, and a reset has to clear
it. The value that a real machine gives when a program reads port 64h is not
documented or measured: this core gives 00h, because Windows 2.03 waits there
until bit 1 is clear. It is a functional simulation, without the BIOS.

`python tools/test_reset_in_flight.py --output build/<new> --verilator <dir>`
joins the disk module of each board with the real floppy and disk controllers
and the arbiter of the core. It resets the PC, or the controller alone, at 192
moments of a sector being read or written on A: and C:, and also lets the card
answer after the time limit of the controller. Both drives have to work
afterwards, and every sector of the images has to hold its data. A copy that
forgets the pending request at the reset has to fail. It is a functional
simulation, without the BIOS.

`test_reset_stop.py` runs
the CPU of each board through a small program and stops it at 1,200
consecutive clocks (held, as in a menu Reset, with the ROM loader at work),
and in warm and cold resets. The 8288 has to stay in step with the CPU, every
write that reaches memory has to be one the CPU made, and the program has to
start again from FFFF0h. The same bench has to fail on a copy whose CPU is
stopped by `run_enable` before its reset. It needs no ROM.

`python tools/test_settings.py --board sidi --output build/settings
--verilator /path/to/verilator`, and the same with `--board mister`, runs the
whole machine with the settings file of the clock chip, on a small test ROM of
this repository (`sim/settings/settings_guest.asm`; it needs NASM). The CPU
has to find the settings of the file at its first instruction, a change has to
reach the file once, Reset must keep it, and the core has to find it when it
starts again; blank, damaged and foreign files must leave the factory
settings, and drive B has to follow the menu. The clock chip runs faster than
real. `--control NAME` breaks one line of the RTL in a copy, and the bench
then has to fail for that reason (`--control list` names them). `--bios` does
the same with your own ROM file and the clock at its real speed: the BIOS has
to take the time from the file, keep its settings and notice a wrong checksum
of its own.

`test_ndp_socket.py` runs the 8086 and the 8087 socket of the MiSTer build on
a zero-wait-state memory: a short program stores 8087 results to even and odd
addresses, loads an operand the 8087 reads itself, waits with FWAIT and reads
a result back with the CPU; the same program with the socket empty must leave
memory untouched and cause no 8087 bus cycle. It then runs the two on the
machine's CPU bus adapter with a slow memory port, so that every cycle takes
wait states, with the direct READY path of conventional RAM reads on and off:
FNINIT and FNSTCW without WAIT must store the control word to an odd address,
and an empty socket must leave it unchanged. Before that the program does
I/O, a string move, the ROS loop that loads the CRTC and the ROS 8087 probe.
A second set runs with a slow memory port, DMA requests on RQ/GT0 and a
timer interrupt, so that code fetches are still on the bus when the CPU
flushes its queue. The SDRAM controller is not included.

`python tools/check_lint.py` lints the RTL of both boards with Verilator
`-Wall`, as each one is synthesized, and fails on any warning. It also checks
that no module instance leaves an input unconnected. The waivers are in
`tools/lint.vlt` and in commented `lint_off` regions of the RTL; code by other
authors and the components are not linted here.

The components carry their own tests in their repositories.

`tools/boot_mister.py` simulates the whole MiSTer machine with your own BIOS,
character generator and a DOS system disk. The files go in through the
framework's `hps_io` as on the board; the test waits for the `A>` prompt,
types `DIR` and compares the listing with the directory of the disk.

```sh
python tools/boot_mister.py --warm --bios bios.bin --font font.bin --disk dos.img     --output build/boot --verilator /path/to/verilator
```

`--warm` makes the BIOS skip its memory test, as after Ctrl-Alt-Del; the run
then takes about 600 million clock cycles, which is a long simulation. Without
it the memory test alone takes over a thousand million.
[verification/boot-simulation-20261120.json](verification/boot-simulation-20261120.json)
records the run that was made. Your files are read where they are and are not
copied.

## What is and is not covered

- The SiDi fit uses about 90% of the logic elements of the FPGA and meets
  timing by a small margin that depends on the placement seed. Small changes
  can make it stop meeting timing; the latest record,
  [verification/build-20261230.json](verification/build-20261230.json),
  has the figures, and the earlier `verification/build-*.json` files list
  the seeds that were tried.
- On SiDi the loaders accept the BIOS, the hard disk ROM and the character
  generator by size, without reading them back. A corrupted file is not
  detected. On the MiSTer the BIOS and the hard disk ROM are read back from
  memory and a CRC is compared with what was received. That catches a bad
  write to memory, not a wrong or damaged BIOS file of the right size; the
  hard disk ROM must also have a correct checksum of its own.
- Passing timing analysis is not the same as being tested on a board.
- The core is not cycle-exact with a real PC1512. On a MiSTer, with the factory
  settings, two CPU tests of TOPBENCH take 6 to 7 % longer than in the entry of
  a real PC1512 of the program's list; its video memory test takes 1.2 % longer.
- With "Video memory speed" in "Original", each CPU access to video memory
  lasts at least 300 clocks of 48 MHz, 6.25 us. The wait was adjusted with
  TOPBENCH against that same entry, so the small difference in the video
  memory test is not an independent proof of fidelity. The technical
  documentation used here gives no written reason for the figure of 300.
- On the MiSTer the picture is read from the same SDRAM as the programs. In a
  simulation of the whole machine in 640x200 with 16 colours, eight programs
  that load the memory heavily left at least 11.8 % of the time free. An
  artificial load, heavier than any of them, did lose picture data. Transfers
  from a real hard disk and the SiDi were not part of that simulation.
- The CPU skips its READY latch on conventional RAM reads, through its
  `ready_direct` input, which shortens those reads.

## License

Copyright (c) 2026 rtzor (Palimbit) for the project's own work.

palimPC1512 is released under the
[GNU General Public License, version 3 or later](LICENSE)
(GPL-3.0-or-later).

Parts written by other people keep their licenses:

| Part | Author and source | License |
| --- | --- | --- |
| AdLib sound chip core (`rtl/jtopl*.v`) | Jose Tejada Gomez, [jtopl](https://github.com/jotego/jtopl) | GPL-3.0-or-later |
| 8051 microcontroller core of the Sound Blaster DSP (`rtl/jt8051`) | Jose Tejada Gomez, [jtcores](https://github.com/jotego/jtcores) | GPL-3.0-or-later |
| MiSTer framework (`boards/mister/sys`) | Alexey Melnikov (Sorgelig) and the other authors named in each file, [Template_MiSTer](https://github.com/MiSTer-devel/Template_MiSTer) | GPL, per file; see below |
| Floppy drive recordings (in `palimDriveSound`) | Andrés del Campo, [RetroDriveSounds](https://github.com/andresdelcampo/RetroDriveSounds) | CC-BY-4.0 |
| Hard disk recording (in `palimDriveSound`) | Marco Bortolin, [IBMulator](https://github.com/barotto/IBMulator) | GPL-3.0-or-later |

The MiSTer framework is the standard one that every MiSTer core includes. Its
files carry different notices: some say GPL-3.0-or-later, some
GPL-2.0-or-later, one LGPL-3.0-or-later, and some only refer to the GPL
version 2 text of the project. [docs/MISTER-LICENSES.md](docs/MISTER-LICENSES.md)
lists them file by file, together with the PLL and other blocks generated by
the Intel tools. They are distributed here with their original notices.
One file is modified, `f2sdram_safe_terminator.sv`; that document says how.

[NOTICE.md](NOTICE.md) and [docs/LICENSING.md](docs/LICENSING.md) have the
details. If you distribute a bitstream, you have to offer the source it was
built from under these terms and keep the credits.

## Project history

The core was developed privately from October 2026 in the repository
`palimPC1512-dev`, whose history keeps the earlier revisions, their work logs
and tools. This tree is the cleaned-up source prepared in November 2026.
Records under `verification/` and `LICENSES/` written before 20 November 2026
describe earlier revisions and use the names the components had then.

The repository `palimPC1512` receives the versions that are released.
