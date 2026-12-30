// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
// About page of the menu (page 4), the same text on both boards. Before use
// the board defines PC1512_ABOUT_LINE, the start of one text line in its menu
// syntax, PC1512_ABOUT_BLANK, an empty line of that page,
// PC1512_ABOUT_BOARD, its name, and PC1512_ABOUT_THIRD_PARTY, the
// third-party modules compiled in its build, and includes build_id.v. The
// board places, in this order: HEAD, SOUNDS, its own framework line, README
// and TAIL. Lines hold at most 28 characters and no comma, which
// ends the text in both menus. The MiSTer page holds at most
// 15 rows: with more, Back falls below the 16-row OSD and the menu hangs
// (tools/menu_rows.py checks it). The SiDi menu string must stay below 1024
// bytes. The README next to the RBF carries the full credits, licenses and
// the port and interrupt settings.
`define PC1512_ABOUT_HEAD \
 `PC1512_ABOUT_LINE,"PC1512 for ",`PC1512_ABOUT_BOARD,";", \
 `PC1512_ABOUT_LINE,"Core by rtzor;", \
 `PC1512_ABOUT_LINE,"palimbit.com;", \
 `PC1512_ABOUT_LINE,"GPL-3.0-or-later;", \
 `PC1512_ABOUT_LINE,"Version 0.1.0;", \
 `PC1512_ABOUT_BLANK, \
 `PC1512_ABOUT_LINE,"Third-party components:;", \
 `PC1512_ABOUT_LINE,`PC1512_ABOUT_THIRD_PARTY,";"
`define PC1512_ABOUT_SOUNDS \
 `PC1512_ABOUT_LINE,"Sounds: del Campo/Bortolin;"
`define PC1512_ABOUT_README \
 `PC1512_ABOUT_LINE,"More in README;"
`define PC1512_ABOUT_TAIL \
 `PC1512_ABOUT_BLANK, \
 `PC1512_ABOUT_LINE,"Build ",`BUILD_DATE,";"
