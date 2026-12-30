PC1512 core for @BOARD@
Build @BUILD_DATE@

Amstrad PC1512 FPGA core. Core by rtzor, palimbit.com.


WHAT IT IS

An FPGA recreation of the Amstrad PC1512, the 8086 PC-compatible from 1986,
written in SystemVerilog: an 8086 CPU at 8 MHz, 512 KiB of RAM or 640 KiB as
an option, the PC1512 video with colour (PC-CM) and monochrome (PC-MM)
monitor modes, a 360 KiB floppy drive A: and an optional drive B: (720 or
360 KiB), an optional 10 or 20 MB hard disk on an IBM/Xebec-compatible XT
controller, Amstrad keyboard and mouse, real-time clock, PC speaker, an
optional AdLib-compatible sound card, an optional 2 MB EMS board and optional
drive sounds.
[MiSTer] On MiSTer the sound card can also be a Sound Blaster 2.0, and an
[MiSTer] 8087 can be fitted in the main board socket.
This project is not affiliated with or endorsed by Amstrad.

The third-party components are the work of their authors.

Treat this as an experimental project for retrocomputing and learning. It is
not ready for production use and is not meant for commercial, industrial or
safety-related designs. As the GPL says, it comes with no warranty of any
kind. If you use it, you do so at your own risk, and the author accepts no
responsibility for the results.


FILES YOU SUPPLY

The BIOS, the character generator and any disk images belong to their owners.
They are not in this core and not inside the bitstream; obtain them yourself
under their own terms. The blank hard disk images described below are the
only disk images that come with the core.

- The 16 KiB PC1512 system BIOS, as one linear image (not separate odd and
  even chip dumps).
- The 8 KiB character generator ROM.
- Optional: the 4 KiB ROM of the IBM/Xebec-compatible hard disk controller.
- Floppy images: raw 160, 180, 320 or 360 KiB for A:; for B:, 720 KiB in
  the 720K drive or 360 KiB in the 360K drive.
- Optional: a raw 10 or 20 MB hard disk image (HDF, HD2 or IMG).
[MiSTer] - For the Sound Blaster: the 4096-byte program image of its DSP, version
[MiSTer]   2.02 (Creative) or 2.01, as a raw binary (not Intel HEX).

[SiDi] On the SiDi the core is PC1512.RBF and its directory is PC1512. Name
[SiDi] the BIOS PC1512.ROM, the character generator PC1512.R04 and the hard
[SiDi] disk controller ROM PC1512.R03, or load them from the menu.
[MiSTer] On MiSTer the core goes in _Computer. Put the BIOS in
[MiSTer] games/PC1512/boot.rom and the character generator in
[MiSTer] games/PC1512/boot1.rom, or load them from the menu. The Sound Blaster
[MiSTer] DSP image goes in games/PC1512/boot2.rom, or load it with Audio / Load
[MiSTer] DSP firmware (for example a file named SB_DSP.ROM).

A hard disk needs three things: the HD controller enabled in the menu, its
ROM, and a mounted image. Check the write protection before a write you
intend, and use a disposable image for partition and format tests.


FIRST START

[SiDi] Put the ROM files in the root of the SD card. The firmware loads them
[SiDi] when the core starts:
[SiDi] - PC1512.ROM: system BIOS, 16 KiB
[SiDi] - PC1512.R04: character generator, 8 KiB
[SiDi] - PC1512.R03: hard disk controller ROM, 4 KiB
[SiDi] It also mounts these images by itself, from the root only: PC1512.HD0
[SiDi] (A:), PC1512.HD1 (B:), PC1512.HD2 (C:) and PC1512.HD3 (settings).
[MiSTer] Put the core in _Computer and these files in games/PC1512:
[MiSTer] - boot.rom: system BIOS, 16 KiB
[MiSTer] - boot1.rom: character generator, 8 KiB
[MiSTer] - boot2.rom, optional: Sound Blaster DSP image, 4 KiB
[MiSTer] The hard disk controller ROM is not loaded by itself: choose it with
[MiSTer] Drives / HD controller ROM each time the core starts.
[MiSTer] Choose the disk images from the menu each time the core starts. If
[MiSTer] there is a boot.vhd in that folder, MiSTer mounts it in A: by itself
[MiSTer] and the PC starts from it. Rename it to start from C:.

- With a floppy in A:, the PC starts from A:. To start from the hard disk,
  take the image out of A: (Backspace on its menu line) and choose Reset.
- A blank hard disk image does not start until it has been prepared (see
  below): the BIOS asks for a system disk.
- With the controller fitted and no hard disk image, the BIOS can show 1701.
  The PC still starts from A:.
- Without the controller ROM the PC starts as if it had no hard disk.

If the PC does not start from C:, check that A: is empty, that the
controller is enabled and its ROM (4,096 bytes) loaded, that the image is
10,653,696 or 21,411,840 bytes, and that it holds a system (start from a
floppy and type DIR C:). Choose Reset after each change. The core shows no
message when it rejects a ROM or an image; only the LED of the board signals
it.


BLANK HARD DISK IMAGES

These come with the core, in the folder blank-disks of the package and in
dist/blank-disks of the source.
Each zip holds one raw hard disk image whose bytes are all zero, so it
contains no software:

- PC1512_blank_10MB.zip: PC1512_blank_10MB.hdf, 10,653,696 bytes,
  306 cylinders, 4 heads, 17 sectors per track.
- PC1512_blank_20MB.zip: PC1512_blank_20MB.hdf, 21,411,840 bytes,
  615 cylinders, 4 heads, 17 sectors per track.

Unzip it and mount the .hdf file as Hard disk C:.
[SiDi] Named PC1512.HD2, it is mounted by the firmware when the core starts.
Turn Drives / HD controller on and provide its ROM.
Set Drives / Protect C to Off: with On, the default, nothing can be
written to it. Start DOS from a floppy in A:, run FDISK to create the
primary DOS partition, restart from the floppy and run FORMAT C: /S. The
hard disk then starts DOS by itself.


SETTINGS FILE

The PC keeps the date, the time and its settings in a file of 512 bytes, as
the real one did with batteries. PC1512_blank_settings.zip, which comes with
the core, holds a blank one: PC1512.nvr.
[SiDi] Name it PC1512.HD3 and it is mounted by the firmware when the core
[SiDi] starts, or choose it with Machine / Settings file.
[MiSTer] Choose it once with Machine / Settings file; MiSTer mounts it again
[MiSTer] each time the core starts.
Mounting it restarts the PC. Without a file, or with a blank or damaged one,
the PC starts with the factory settings. A change is written to the file one
to two seconds later: wait two seconds before loading another core.
[MiSTer] The clock starts with the date and the time of the MiSTer, not with
[MiSTer] those in the file.
[SiDi]
[SiDi] The options of the menu are another matter: Save settings keeps them in
[SiDi] PC1512.CFG, in the root of the card. PC1512_SiDi_menu_settings.zip holds
[SiDi] one with the default options. Copy it to the root of the card only if
[SiDi] there is no PC1512.CFG yet: it would replace the options you have saved.
[SiDi] With a USB clock that the firmware supports, the clock starts with its
[SiDi] date and time. Without one it goes on from the time in the file, not
[SiDi] from the real time.


MENU

- Main: Floppy A 360K, Floppy B, Hard disk C:, Reset. A: takes 160 to 360 KiB
  images, B: 720 KiB images in the 720K drive and 360 KiB images in the 360K
  drive, C: a 10 or 20 MB image (HDF, HD2 or IMG).
[MiSTer]   The menu shows Floppy B 720K or Floppy B 360K, as Drive B is set,
[MiSTer]   and neither while it is Off; Hard disk C: is hidden while the HD
[MiSTer]   controller is Off.
[SiDi] - Machine: Load BIOS, Load font, RAM, Language, Charset, Monitor, EMS 2
[SiDi]   MB, Video memory speed, Settings file.
[MiSTer] - Machine: Load BIOS, Load font, RAM, 8087, Language, Charset,
[MiSTer]   Monitor, EMS 2 MB, Video memory speed, Settings file.
- Drives: Drive B, HD controller, Protect A, Protect B, Protect C, Disk
  timing, HD controller ROM.
[SiDi] - Audio: AdLib, Speaker, Drive sounds, Floppy volume, HD volume. With
[SiDi]   drive sounds on, A: and a 360K B: sound like a 5.25-inch drive and
[SiDi]   a 720K B: like a 3.5-inch drive.
[MiSTer] - Audio: Speaker, Sound card, SB port, SB IRQ, SB DSP version, Load
[MiSTer]   DSP firmware, MPU-401 330h, Drive sounds, Floppy volume, HD
[MiSTer]   volume. With drive sounds on, A: and a 360K B: sound like a
[MiSTer]   5.25-inch drive and a 720K B: like a 3.5-inch drive.
- About: credits, license and build date, and the version number in
  builds from the release repository.

[SiDi] Changing RAM, Language, EMS 2 MB, Drive B, HD controller or Disk
[SiDi] timing restarts the PC;
[MiSTer] Changing RAM, 8087, Language, EMS 2 MB, Drive B, HD controller or
[MiSTer] Disk timing restarts the PC;
so do loading any file from the menu and mounting a hard
disk image. The other options apply at once.

Video memory speed: Original keeps the PC1512's wait states on every CPU
access to the display memory (the video RAM is shared with the picture, so
each access waits several microseconds). Fast removes them: display memory is
then about as fast as main memory, and programs that draw a lot run faster.

[MiSTer] Sound card: AdLib (the OPL2 FM chip at 388h), None or Sound Blaster
[MiSTer] (a Sound Blaster 2.0: the DSP at the SB port, 220h or 240h, the same
[MiSTer] OPL2 at port+8 and at 388h, 8-bit DMA and the IRQ of the menu). The
[MiSTer] Sound Blaster has no C/MS chips. All sound settings apply at once.
[MiSTer] SB IRQ: 7 (default), 5 or 3. The Sound Blaster always uses DMA
[MiSTer] channel 1. The default map has no conflict: hard disk controller IRQ 5
[MiSTer] and DMA 3, Sound Blaster IRQ 7 and DMA 1, MPU-401 IRQ 3. IRQ 7 is also
[MiSTer] the printer port's, but it only uses it when a program enables printer
[MiSTer] interrupts (few do); such a program shares IRQ 7 with the Sound
[MiSTer] Blaster. IRQ 5 is the hard disk controller's. In DOS set
[MiSTer] SET BLASTER=A220 I7 D1 T3 to match the default menu.
[MiSTer] The DSP runs the firmware image you load, kept until the core is
[MiSTer] reloaded. Choose its version in SB DSP version before loading it: the
[MiSTer] image is checked against that version's CRC and refused otherwise.
[MiSTer] Without an accepted image the DSP never answers and programs find no
[MiSTer] Sound Blaster, but the FM ports still work.
[MiSTer] MPU-401 330h: an MPU-401 MIDI interface in UART mode (no intelligent
[MiSTer] mode) at 330h-331h, IRQ 3. While it is On, the MiSTer UART carries
[MiSTer] MIDI instead of the serial port: set UART mode to MIDI (MidiLink) in
[MiSTer] the MiSTer menu. With IRQ 3 also chosen for the Sound Blaster, the two
[MiSTer] share it; keep 7 for the Sound Blaster.

Disk timing: Original keeps the timing of the real floppy and hard disk
drives. Fast removes the mechanical waits: the floppy controller seeks at
once and passes each byte without waiting 32 microseconds for the disk; the
hard disk controller skips seek, head settling, rotation, sector time and
command overhead. The data are the same. The delays the BIOS makes in
software (motor start, head settling) stay, and with drive sounds on the
floppy seeks are silent in Fast.

Drive B: 720K (the default) is an 80-cylinder 3.5-inch drive, 360K a
40-cylinder 5.25-inch drive, Off no second drive. An image of the other
drive's size is not taken as a disk in B:. With Off the controller finds
no drive B: it never sees track 0 on it.

The floppy controller sees both drives as always ready: its READY input is
held high, as on the PC1512 main board with link LK8 open. An empty drive is
reported when a program tries to read it.


VIDEO

The PC1512 makes 15.7 kHz video, 200 lines at 60 Hz, for its own monitors and
for TVs and RGB monitors. For a VGA monitor the core sends every line twice
(31.5 kHz, 400 lines, the same 60 Hz frame). The core menu has no line rate
option: the analog output always takes the rate the board asks for:
[SiDi] scandoubler_disable in the firmware's mist.ini (set: 15 kHz,
[SiDi] otherwise 31 kHz). At 15 kHz the HS pin carries composite sync unless
[SiDi] mist.ini sets csync_disable. The SiDi core has no scaler.
[MiSTer] forced_scandoubler in MiSTer.ini (set: 31 kHz, otherwise 15 kHz).
[MiSTer] The rate applies to the analog (VGA) output and to Direct Video.
[MiSTer] HDMI always goes through the MiSTer scaler and gives the same 4:3
[MiSTer] picture at either rate; its resolution and filters are set in
[MiSTer] MiSTer.ini or the System menu, not in the core menu.


LICENSE

Copyright (c) 2026 rtzor (Palimbit).

This core is free software, released under the GNU General Public License,
version 3 or later (GPL-3.0-or-later): https://www.gnu.org/licenses/gpl-3.0
If you distribute this bitstream, you have to offer its source under the same
terms and keep these credits. The source of this version, with its
components, is in PC1512_0.1.0_source.zip, next to this package, and in
https://github.com/Palimbit/palimPC1512, tag v0.1.0.


PALIMBIT COMPONENTS

By rtzor (Palimbit), GPL-3.0-or-later:
- palim8086 0.1.0
[MiSTer] - palim8087 0.1.0
- palimPCPeripherals 0.1.0
- palimXT-HDC 0.1.0
- palimEMS 0.1.0
- palimDriveSound 0.1.0
[MiSTer] - palimSoundBlaster 0.1.0


THIRD-PARTY COMPONENTS

JTOPL2, the AdLib sound chip core
  By Jose Tejada Gomez (Jotego), https://github.com/jotego/jtopl
  License: GNU GPL version 3 or later (GPL-3.0-or-later).

[MiSTer] JT8051, the 8051 core of the Sound Blaster DSP
[MiSTer]   By Jose Tejada Gomez (Jotego), https://github.com/jotego/jtcores
[MiSTer]   License: GNU GPL version 3 or later (GPL-3.0-or-later).
[MiSTer]   The DSP firmware is not included; you supply it.
[MiSTer]
[MiSTer] MPU-401 in UART mode
[MiSTer]   palim_mpu401_uart of palimPCPeripherals, by rtzor (Palimbit),
[MiSTer]   GPL-3.0-or-later.

Floppy drive sounds
  Derived from "RetroDriveSounds" by Andres del Campo,
  https://github.com/andresdelcampo/RetroDriveSounds (revision 88a3fd4).
  License: Creative Commons Attribution 4.0 International (CC BY 4.0),
  https://creativecommons.org/licenses/by/4.0/
  - 5.25-inch set: recordings of a Panasonic JU-475-5 drive.
  - 3.5-inch set: recordings of an Alps DF354H148F, a 1.44 MB drive, not of
    a 720 KB drive.
  The recordings were modified: cropped, filtered, resampled to 12 kHz and
  quantized. The author does not endorse this core.

Hard disk sound
  Derived from the generic drive_seek.wav of IBMulator by Marco Bortolin,
  https://github.com/barotto/IBMulator (revision 48b5bb7).
  License: GNU GPL version 3 or later (GPL-3.0-or-later).
  The recording was modified: trimmed, filtered, resampled and quantized.

[MiSTer] MiSTer framework
[MiSTer]   Template_MiSTer by Alexey Melnikov (Sorgelig) and contributors,
[MiSTer]   https://github.com/MiSTer-devel/Template_MiSTer
[MiSTer]   License: GNU GPL, version 2 or 3 as each file states; one file is
[MiSTer]   LGPL-3.0-or-later and one carries a permissive notice. Each file
[MiSTer]   keeps its own notice in the source.
