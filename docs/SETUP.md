# External files and first boot

This repository supplies source, not an original Amstrad BIOS, character ROM,
disk, HD option ROM or a redistributable binary containing those assets.
Obtain the required files separately under their own terms.

## Where the files go

**SiDi.** Put these files in the root of the SD card. The firmware loads
them when the core starts:

- `PC1512.ROM`: system BIOS, 16 KiB
- `PC1512.R04`: character generator, 8 KiB
- `PC1512.R03`: hard disk controller ROM, 4 KiB

The firmware tries each ROM name in the current folder first and then in the
root, so an old copy in another folder can be the one it loads. It also
mounts these disk images by itself, from the root only:

- `PC1512.HD0`: A:
- `PC1512.HD1`: B:
- `PC1512.HD2`: the hard disk, C:
- `PC1512.HD3`: the settings file

**MiSTer.** Put `PC1512.rbf` in `_Computer` and these files in
`games/PC1512`:

- `boot.rom`: system BIOS, 16 KiB
- `boot1.rom`: character generator, 8 KiB
- `boot2.rom`, optional: Sound Blaster DSP image, 4 KiB

The hard disk controller ROM is not loaded by itself: choose it with Drives
/ HD controller ROM each time the core starts.

Choose the disk images from the core menu each time the core starts. If there
is a `boot.vhd` in that folder, MiSTer mounts it in A: by itself and the PC
starts from it. Rename it to start from C:.

## What to expect at the first start

- With a floppy in A:, the PC starts from A:. To start from the hard disk,
  take the floppy image out of A: (Backspace on its menu line) and choose
  Reset.
- A blank hard disk image does not start. The BIOS asks for a system disk
  until the image has been prepared with `FDISK` and `FORMAT C: /S` (see
  below).
- With the controller fitted and no hard disk image, the BIOS can show
  `1701`. The PC still starts from A:.
- Without the controller ROM the PC starts as if it had no hard disk.

## If the PC does not start from C:

1. Check that A: is empty.
2. Check the controller: set Drives / HD controller to On, with its ROM
   loaded. The ROM file is 4,096 bytes.
3. Check the image: 10,653,696 or 21,411,840 bytes. The core does not mount
   any other size.
4. Check that the image holds a system. Start DOS from a floppy and type
   `DIR C:`.
5. Choose Reset after each change.

The core shows no message on the screen when it rejects a hard disk
controller ROM or a disk image; only the LED of the board signals it.

## SiDi

Use the short ID `PC1512`: the compiled core is named `PC1512.RBF` and its
machine directory is `PC1512`. The BIOS loader expects the linear/interleaved
16 KiB PC1512 system BIOS, not separate odd/even chip dumps. A filename change
does not convert chip dumps into the correct byte order.

The retained firmware contract searches `PC1512.ROM` for automatic system ROM
loading. The validated 4 KiB IBM/Xebec option ROM can be staged as `PC1512.R03`
for that firmware's auxiliary-ROM auto slot. The actual user-supplied ROM files
are not included here. Firmware-dependent search locations and saved filenames
must be checked on the installed ARM firmware; do not assume persistence.

The user supplies the separate 8 KiB character file as `PC1512.R04`, or loads
it through **Machine / Load font**. The menu has one `Load BIOS` and one
`Load font` entry under Machine and one `HD controller ROM` entry under
Drives, with independent targets. The CPU waits for both BIOS
and font verification (on SiDi the loaders check size only; see the load
verification option). See [runtime loading](RUNTIME-FONT.md) for the
firmware reference and physical-autoload limits. Mount A before
loading/reloading the BIOS for a floppy boot. A accepts raw single-sided
160/180 KiB and double-sided 320/360 KiB images; optional B takes 720 KiB images
as the 720K drive and 360 KiB images as the 360K drive (Drives / Drive B). The menu
uses `IMG` for floppy selection and `HDF` or `HD2` for the HD. Renaming is
appropriate only for already compatible raw sector images, not container formats.

An optional hard disk requires all three: enable the HD controller, provide its
option ROM, and mount a compatible HD image. Check the write-protect setting
before any intended write; use a disposable image for partition/format tests.
The emulated IBM/Xebec-compatible expansion is not an original Amstrad SASI card.

The stock ARM firmware is used unchanged. This source preparation does not
require firmware installation, flash programming or a hardware programming step.

## MiSTer

Keep the ID `PC1512`: `_Computer/PC1512.rbf` and `games/PC1512/boot.rom` are the
core and system ROM locations. The display name is Amstrad PC1512, with
rtzor and palimbit.com credits. Use the core menu for A/B/HD, the HD controller
ROM and the machine and audio settings. HDMI and scaler options
remain in the MiSTer system menu. Supply the separate character file as
`games/PC1512/boot1.rom`, or use Machine / Load font. The MiSTer build runs
the SDRAM at 48 MHz, the SiDi build at 96 MHz.

## Blank hard disk images

`dist/blank-disks` holds empty hard disk images, zipped, one raw image in
each:

- `PC1512_blank_10MB.zip`: `PC1512_blank_10MB.hdf`, 10,653,696 bytes, 306
  cylinders, 4 heads, 17 sectors per track.
- `PC1512_blank_20MB.zip`: `PC1512_blank_20MB.hdf`, 21,411,840 bytes, 615
  cylinders, 4 heads, 17 sectors per track.

Every byte is zero, so they hold no software and nobody else's copyright,
and they are published with the core. These are the sizes the core mounts.
The build copies them next to the bitstream, and
`tools/make_blank_disks.py --check` verifies that each holds one image of
the right size, all zeros, and that the zip is the one the script makes. It also
checks the zip with the menu settings for the SiDi, described below.

1. Unzip the image. On the SiDi, name it `PC1512.HD2` and the firmware
   mounts it when the core starts (where it looks depends on the firmware,
   as for the ROM files), or choose it with Hard disk C:. On MiSTer, choose
   it with Hard disk C:.
2. Turn Drives / HD controller on and provide its ROM (see above).
3. Set Drives / Protect C to Off. With On, the default, nothing can be
   written to the image.
4. Start DOS from a floppy in A:, run `FDISK` to create the primary DOS
   partition, restart from the floppy and run `FORMAT C: /S`. The hard disk
   then starts DOS by itself.

## Settings file

The clock chip of the real machine keeps the date, the time and the settings
of the PC with batteries. The core keeps them in a file of 512 bytes, Machine /
Settings file (image slot 3). `dist/blank-disks/PC1512_blank_settings.zip` holds
a blank one, `PC1512.nvr`, all zeros.

- SiDi: name it `PC1512.HD3` and the firmware mounts it when the core starts, as
  it does with the hard disk image, or choose it from the menu.
- MiSTer: choose it once from the menu; MiSTer mounts the same file each time
  the core starts. A file `games/PC1512/boot3.vhd` is mounted without choosing it.

The PC restarts when a file is mounted, and its processor waits until the file
has been read. A blank file, one of another size, one of another machine or a
damaged one (it has a check byte) is not used: the PC starts with the factory
settings, and a file of 512 bytes is then written with the first change.
Without a file everything works as before and nothing is kept when the core is
loaded again. Reset never loses the settings.

The core writes the file one to two seconds after the PC last changed a setting,
the date or the time, so wait two seconds before loading another core.
The BIOS writes the date and the time to bytes 14-19 of the chip every 14
seconds; that alone is not written to the card. It goes with the next change.
The first time that the board gives after loading the core sets the clock, with
or without a file, and the later ones are ignored: a date or a time set in DOS
stays until the core is loaded again. A MiSTer gives the time when it loads the
core. A SiDi gives it only with a USB clock that its firmware supports; without
one the clock goes on from the time in the file, which does not know how long
the core was not running.
Drive B in the menu decides whether the settings say that there is a drive B,
also after loading a file that says otherwise.
The three Amstrad cores use the same format, `rtl/storage/palim_battery_rtc.sv`
of `palimPCPeripherals`, each with its own place in the file.

The options of the menu are not in that file. On the SiDi, Save settings keeps
them in `PC1512.CFG`, in the root of the card.
`dist/blank-disks/PC1512_SiDi_menu_settings.zip` holds one with the default options,
the same as starting without the file. Copy it to the root of the card only if
there is no `PC1512.CFG` yet: it would replace the options you have saved. On
MiSTer the options go to `config/PC1512.CFG`, and this zip is not used.

## Restarting from the keyboard

To restart from the keyboard, press Ctrl+Alt with the Del key of the numeric
keypad. The other Del key acts as the delete key of the Amstrad keyboard and
does not restart the machine. Without a numeric keypad, use Reset in the menu.

## Menu

Both boards have the same menu and the same status bits, so a saved setting
means the same on either board, except the sound cards of the Audio page,
which only MiSTer has. Changing an option marked "resets" restarts
the PC at once; the other options apply immediately.

| Page | Option | Values (first is the default) | Status bits | |
| --- | --- | --- | --- | --- |
| main | Floppy A 360K, Floppy B, Hard disk C: | image files (C: HDF, HD2 or IMG) | | MiSTer shows Floppy B 720K or Floppy B 360K (two entries for image slot 1, H0 and H2) as Drive B is set, neither while it is Off, and hides C: while HD controller is Off; SiDi shows Floppy B |
| Machine | Load BIOS, Load font | ROM files | | |
| Machine | Settings file | NVR file, 512 bytes (SiDi also HD3) | | resets; image slot 3 |
| Machine | RAM | 512 KB, 640 KB | 11 | resets |
| Machine | 8087 | No, Yes | 28 | MiSTer; resets; an 8087 in the main board socket |
| Machine | Language | English, German, French, Spanish, Danish, Swedish, Italian, Diagnostic | 6-4 | resets |
| Machine | Charset | Default, Alt1, Alt2, Alt3 | 3-2 | |
| Machine | Monitor | PC-CM, PC-MM | 20 | |
| Machine | EMS 2 MB | Off, On | 14 | resets |
| Machine | Video memory speed | Original, Fast | 23 | |
| Drives | Drive B | 720K, 360K, Off | 27-26 | resets; 3 is read as Off |
| Drives | HD controller | Off, On | 7 | resets |
| Drives | Protect A, Protect B, Protect C | On, Off | 1, 21, 22 | |
| Drives | Disk timing | Original, Fast | 13 | resets |
| Drives | HD controller ROM | ROM file | | |
| Audio | AdLib, Speaker | On, Off | 8, 10 | SiDi |
| Audio | Speaker | On, Off | 10 | MiSTer |
| Audio | Sound card | AdLib, None, Sound Blaster | 33-32 | MiSTer; AdLib: OPL2 at 388h; Sound Blaster 2.0: DSP at the SB port, OPL2 at port+8 and 388h |
| Audio | SB port | 220h, 240h | 34 | MiSTer |
| Audio | SB IRQ | 7, 5, 3 | 36-35 | MiSTer; IRQ 5 is also the HD controller's, IRQ 7 the printer port's when a program enables its interrupt; DMA is always channel 1 |
| Audio | SB DSP version | 2.02, 2.01 | 39 | MiSTer; the CRC-32 the loaded image must have |
| Audio | Load DSP firmware | ROM or BIN file, 4096 bytes | | MiSTer; also `games/PC1512/boot2.rom` |
| Audio | MPU-401 330h | Off, On | 38 | MiSTer; UART mode, IRQ 3; the MiSTer UART carries MIDI (MidiLink) while On |
| Audio | Drive sounds | Off, On | 15 | A: and a 360K B: play the 5.25-inch set, a 720K B: the 3.5-inch set |
| Audio | Floppy volume, HD volume | Normal, High, Low, Off | 17-16, 19-18 | |
| About | credits, license, third-party components, build date | | | |
| main | Reset | | 0 | |

Bits 9 and 29-31 are unused, and 40 and above on MiSTer; MiSTer does not use
bit 8, and SiDi does not use bit 28. Bits 12 and 25-24 are reserved and not read; the line rate is always
the board's setting. On MiSTer bit 37 is reserved too: the Sound Blaster is
fixed on DMA channel 1, and channel 3 is the HD controller's. The 765A READY
input is always held high, as on the main board with LK8 open.

**Video memory speed** Original holds every CPU access to display memory for
the PC1512 wait states (`VIDEO_MIN_SERVICE` in `rtl/pc1512_cpu_bus48.sv`);
Fast ends it as soon as the byte transfer completes. Each bus cycle takes the
setting when it starts, so it can change at any time.

**Drive B** sets the second drive of the main board, taken at reset like the
other options that restart the PC. 720K is an 80-cylinder, two-sided,
9-sector drive (737,280-byte images); 360K a 40-cylinder one with the same
tracks (368,640-byte images, the first 720 sectors of the 720K layout). An
image of the other size is not a disk for that drive: drive B then reads as
empty. Off is a machine sold with one drive: the floppy controller
(`palim_fdc765`, input `no_drive`) never sees TRACK 00 on unit 1, so
RECALIBRATE of drive B ends with ST0 71h after 77 step pulses, and the drive
count in the NVR (byte 35 bit 6) is cleared. READY stays high for drive B in
all three settings, because the 765A RDY input is held high for both units
(Technical Reference 1.12.1 item 4; R171, LK8 open). The NVR records only
whether drive B is fitted, not its type. Commands that create diskettes, such
as FORMAT, take the drive's parameters from DOS: the Technical Reference
describes `DRIVPARM` in CONFIG.SYS for this (MS-DOS part, section 2.5, form
factor 0 for 360 KB, 2 for 720 KB). On a MiSTer, `FORMAT B: /S` of MS-DOS 3.20
formatted a disk in a 720K drive B and `CHKDSK` found no errors in it.

**Disk timing** is decoded and taken at reset (`disk_fast`), for the floppy
and fixed disk controllers.

**Line rate.** The menu has no line rate option. The PC1512 VDU produces
15.7 kHz lines, 200 picture lines at 60 Hz; for a VGA monitor the core sends
every line twice (31.5 kHz, 400 lines, the same 60 Hz frame). The analog
output always takes the rate the board's host asks for: on MiSTer, `forced_scandoubler` in
`MiSTer.ini` (set: 31 kHz, otherwise 15 kHz); on SiDi, `scandoubler_disable`
in the firmware's `mist.ini` (set: 15 kHz, otherwise 31 kHz). On MiSTer the
same raster also goes to Direct Video and, through the scaler, to HDMI, whose
picture stays 4:3 in both modes; HDMI and scaler settings are in the MiSTer
system menu. On both boards the video leaves through a line buffer at
28.636 MHz, twice the dot clock, from an integer PLL: 15 kHz sends each line
once with a pixel every second clock, 31 kHz sends it twice with a pixel every
clock, so every pixel has the same width at either rate. Vertical sync lasts
16 lines at 15 kHz, as the VDU's, and 2 lines at 31 kHz. On SiDi, 15 kHz
carries composite sync (the exclusive OR of horizontal and vertical sync, as
the VDU's composite output) on the HS pin, or separate sync when `mist.ini`
sets `csync_disable`; 31 kHz always has separate sync. The SiDi core has no
scaler.

The About page shows the credits, the license, the third-party components in
the build and the build date (and, in the release repository, the version
number). The text is in `rtl/pc1512_about.vh` for both boards; each board
names the third-party modules compiled in its own build. The MiSTer About
page, like every MiSTer menu page, holds at most 15 rows: on a page whose
only selectable entry is Back, a longer page puts Back below the 16-row OSD
and the MiSTer menu hangs. `tools/prepare.py` checks the rows of every page
(`tools/menu_rows.py`) and stops the build if one is longer.
`PC1512_README.txt`, which the build writes next to the bitstream, has the
full credits and licenses and the port and interrupt settings. On SiDi the text lines of the About page are entries that
pulse status bit 31, which nothing uses, because the MiST firmware shows
neither the text of a `-` line nor the version entry. The SiDi menu string
must stay below 1024 bytes.

## Review before release

The character ROM is an external **runtime** input. It is not compiled into
the RBF and must not be included in the source/release package. Check each board's cold ROM load, POST,
DOS boot, directory/file access, image changes, menu and audio on the intended
hardware before declaring a release. Source/standalone simulation, synthesis,
place/route timing and physical behavior are separate validation layers.
