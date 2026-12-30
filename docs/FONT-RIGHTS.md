# Character ROM and generated bitstreams

The wrapper `rtl/pc1512_font_rom.sv` and the runtime store
`rtl/pc1512_runtime_font.sv` license reader/loader logic. They do not license
the character designs or ROM contents supplied to that logic.

The locally tested input is the Amstrad PC1512 character ROM `40045.ic127`:
8,192 bytes, SHA-256
`096b603d33160dfadbddfa0e32dcaf33b57b6aea98ee9fc8effa0e59723e57bb`.
It has four quadrants of 256 eight-row glyphs. The private preservation record
identifies it as `firmware-metadata-chargen-40045`, with distribution
`local-only`. Matching MAME metadata and an archive download identify bytes;
they are not grants of redistribution rights.

No original ROM, dictionary or glyph bitmap is in this curated repository.
The [runtime loader](RUNTIME-FONT.md) receives the user's file after FPGA
configuration. `tools/prepare.py` does not accept a font, and neither
synthesis nor RBF generation embeds it. Tests use their own patterns, with an
optional local font supplied only as runtime test data. Hashes identify the
input; they do not grant permission to redistribute the underlying glyphs.

Cliff Lawson's [1999 Amstrad ROM permission message](https://groups.google.com/g/comp.sys.amstrad.8bit/c/HtpBU2Bzv_U/m/HhNDSU3MksAJ)
answers questions about Sinclair Spectrum ROMs and extends the statement to
CPC material, noting other rights holders. It does not identify the PC1512
40045 character ROM or authorize an FPGA bitstream embedding it. His
[general Amstrad PC notes](https://www.freetimeweb.nl/home/computer/alt/lawsons-amstrad-computer_site/web.ukonline.co.uk/cliff.lawson/general.htm)
also provide no such grant. We therefore do not extend those statements to
this input. This is a limit of the evidence reviewed, not a claim that no
permission could exist elsewhere.

Source and RBF preparation keep the character data out. The user provides it
separately, like the system BIOS. A distribution must not add the font to a
release ZIP or embed it in a build without appropriate rights. No replacement
font or redistribution grant is introduced.
