# palimPC1512 0.1.0

This is the first version of palimPC1512, and it is experimental. It recreates the Amstrad PC1512 of 1986 on SiDi and MiSTer boards.

## What it has

- 8086 at 8 MHz, 512 or 640 KiB of RAM.
- The video of the PC1512, with its 640x200 mode of 16 colours, on a colour or a monochrome monitor.
- Floppy drive A: of 360 KiB, and an optional B: of 720 or 360 KiB.
- Optional hard disk of 10 or 20 MB.
- Keyboard, mouse, clock and speaker. The settings and the clock are kept in a file.
- Optional AdLib, 2 MB of EMS and the sounds of the drives.
- Only on the MiSTer: optional 8087, Sound Blaster 2.0 and MPU-401 in UART mode.

## What you need

The core comes without ROMs. You supply the BIOS and the character generator. To use a hard disk you also need the ROM of its controller, and for the Sound Blaster the image of its DSP. [SETUP.md](SETUP.md) gives the names, the sizes and where each file goes. The package has blank hard disk images and a blank settings file.

## Known limits

### Disks

Do not change a floppy disk while a copy is running. DOS may not notice and go on writing to the new disk, as would presumably happen on a real PC1512. In a test with a build that kept the drive empty for 3 seconds, it happened in 2 changes of 12. Once the PC has finished, you can change the disk and then wait about 5 seconds, because the drive stays empty for 4. If DOS gives an error in the middle of a copy, put the old disk back, wait again and answer Retry. If you answer Abort with the new disk in the drive, DOS can damage its directory.

Changing or removing the image of C: restarts the PC. If the SD card stops for more than about two seconds, DOS may show a disk error. Choose Retry: the core keeps working and does not need to be loaded again. On the SiDi this has only been simulated.

With `Disk timing` at `Fast` you hear the motor of the floppy drive, but not the steps of the head.

### ROM files

The core accepts the BIOS file by its size and cannot tell a damaged one. On the SiDi the same goes for the ROM of the hard disk controller and the character generator.

### Keyboard, memory and speed

Ctrl+Alt+Del only works with the Del key of the numeric keypad, because the Amstrad keyboard has another delete key.

A restart that keeps the power on does not clear the page registers of the EMS board. It is not known what the boards of the time did.

On the MiSTer, two CPU tests of TOPBENCH take 6 to 7 % longer than on a real PC1512.

The core is not cycle-exact, and the 8087 is not complete. Some small details follow what programs expect, because no document has been found that describes them. Both boards pass the timing checks of their build, which is not the same as a test on the board: the [README](../README.md) says what has been tried.

## Bitstreams

Builds of 30 December 2026. SHA-256:

- SiDi: `fe797d7b3887bd69f41afd3f1c2d68ce3983ae79476bf3983f0d0e73b42e4c5c`
- MiSTer: `35b8ca2d572d7367697080146b6a0cb87eef6f63fec9c39870af84396cbd186d`

License: GPL-3.0-or-later; the parts by other authors keep theirs, listed in [NOTICE.md](../NOTICE.md). It is not affiliated with Amstrad.
