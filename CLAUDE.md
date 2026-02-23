# BBC Micro Demo Project

A self-contained project for creating BBC Micro demoscene-style visual effects
in 6502 assembly, assembled with beebasm and tested via jsbeeb MCP tools.

## Build Commands

- `make` — assemble all `src/*.asm` → `build/*.ssd`
- `make build/X.ssd` — assemble a single demo
- `make clean` — remove build directory

## Project Conventions

- Every `.asm` file must end with `SAVE "Code", start, end, entry`
- Use `ORG &1100` (safely above PAGE in most modes)
- Zero-page variables: use `&70`–`&8F` (safe from OS/BASIC)
- The disc is built with `-boot Code -opt 3` so it auto-runs on SHIFT+BREAK

## BeebAsm Syntax Reference

### Labels and Variables
```
.label          \ define a label at current PC
label = expr    \ assign a variable (can reassign)
```

### Directives
```
ORG &addr       \ set assembly origin
EQUB n          \ emit byte
EQUW n          \ emit 16-bit word (little-endian)
EQUS "text"     \ emit string bytes
SKIP n          \ reserve n bytes (advance PC)
ALIGN n         \ align PC to n-byte boundary
INCLUDE "file"  \ include another source file
```

### Expressions
```
LO(expr)        \ low byte
HI(expr)        \ high byte
SIN(x)          \ sine (x in radians), returns float
COS(x)          \ cosine
SQR(x)          \ square root
ABS(x)          \ absolute value
INT(x)          \ truncate to integer
PI              \ 3.14159...
```

### FOR/NEXT Loops (assembly-time)
```
FOR i, start, end [, step]
    EQUB INT(127 * SIN(i * PI * 2 / 256) + 128)
NEXT
```
Note: the loop variable takes values from `start` to `end` **inclusive**.

### SAVE
```
SAVE "filename", start, end [, entry [, reload]]
```
- `start` = first byte address
- `end` = address after last byte (i.e. P% at the end)
- `entry` = execution address (usually same as start)

## BBC Micro Screen Modes

| Mode | Resolution | Colours | Screen start | Screen size | Bytes/char-row |
|------|-----------|---------|-------------|-------------|----------------|
| 0    | 640×256   | 2       | &3000       | &5000 (20K) | 640            |
| 1    | 320×256   | 4       | &3000       | &5000 (20K) | 640            |
| 2    | 160×256   | 16      | &3000       | &5000 (20K) | 640            |
| 3    | 640×250   | 2 (text)| &4000       | &4000 (16K) | 640            |
| 4    | 320×256   | 2       | &5800       | &2800 (10K) | 320            |
| 5    | 160×256   | 4       | &5800       | &2800 (10K) | 320            |

## Screen Memory Layout (the #1 gotcha)

Screen memory is **not** a simple linear framebuffer. It's organised in
**character cells** of 8 bytes each (one byte per pixel row within the cell).
Character cells are stored left-to-right, then top-to-bottom.

**CRITICAL**: The CRTC always operates with 80 character columns (modes 0–2)
or 40 columns (modes 4–5), regardless of the mode's pixel resolution. Each
CRTC character cell is always 8 bytes. The "20 characters" in MODE 2 or
"40 characters" in MODE 1 refers to *display* characters, not CRTC columns.

**For modes 0–2** (bytes per char row = 640):
- CRTC columns per row: **80** (always)
- Each CRTC column = 8 bytes
- Row stride = 80 × 8 = 640 bytes
- 32 character rows × 640 = 20480 bytes (&5000)

**For modes 4–5** (bytes per char row = 320):
- CRTC columns per row: **40** (always)
- Each CRTC column = 8 bytes
- Row stride = 40 × 8 = 320 bytes
- 32 character rows × 320 = 10240 bytes (&2800)

To address pixel (x, y) in **MODE 1** (4-colour, 320×256):
```
crtc_col  = x DIV 2        \ each CRTC column = 4 pixels, each byte = 4 pixels
char_row  = y DIV 8        \ 0–31
pixel_row = y MOD 8        \ 0–7
address   = &3000 + (char_row * 640) + (crtc_col * 8) + pixel_row
```

## Pixel Encoding (the #2 gotcha)

Pixels within a byte use an **interleaved** bit layout, not sequential.

### MODE 0 / MODE 4 — 1 bit per pixel (2 colours)
Each byte = 8 pixels: `P7 P6 P5 P4 P3 P2 P1 P0` (bit 7 = leftmost)

### MODE 1 / MODE 5 — 2 bits per pixel (4 colours)
Each byte = 4 pixels. Bits are **interleaved**:
```
Bit 7: pixel 0 bit 1    Bit 3: pixel 0 bit 0
Bit 6: pixel 1 bit 1    Bit 2: pixel 1 bit 0
Bit 5: pixel 2 bit 1    Bit 1: pixel 2 bit 0
Bit 4: pixel 3 bit 1    Bit 0: pixel 3 bit 0
```
So colour = (bit7 << 1) | bit3 for pixel 0, etc.

Colour byte shortcuts for MODE 1 (all 4 pixels same colour):
- Colour 0 (black):  `&00`
- Colour 1 (red):    `&0F` (bits 3,2,1,0 set)
- Colour 2 (yellow): `&F0` (bits 7,6,5,4 set)
- Colour 3 (white):  `&FF`

### MODE 2 — 4 bits per pixel (16 colours)
Each byte = 2 pixels. Bits are interleaved:
```
Bit 7: px0 bit 3    Bit 3: px0 bit 1
Bit 6: px1 bit 3    Bit 2: px1 bit 1
Bit 5: px0 bit 2    Bit 1: px0 bit 0
Bit 4: px1 bit 2    Bit 0: px1 bit 0
```
Use a lookup table to convert colour index → byte value (see plasma.asm for example).

## Hardware Addresses

### CRTC 6845 (via SHEILA &00–&01)
```
&FE00 = register select
&FE01 = register data
```
Key registers:
- R12/R13: screen start address (high/low, in units of 8 bytes)
- R6: vertical displayed (default 32 for 256 lines)

### Video ULA (SHEILA &20–&21)
```
&FE20 = control register (mode, cursor, flash rate)
&FE21 = palette register
```
Palette format: `&FE21 = (logical_colour << 4) OR physical_colour_EOR_7`

Physical colours (EOR with 7 for the register value):
```
0=black 1=red 2=green 3=yellow 4=blue 5=magenta 6=cyan 7=white
```
So to set logical colour 1 to cyan: `&FE21 = &10 OR (6 EOR 7) = &11`

### System VIA (SHEILA &40–&4F)
```
&FE44 = T1 counter low (read = acknowledge T1 interrupt)
&FE4D = IFR (interrupt flag register) — bit 1 = vsync
&FE4E = IER (interrupt enable register)
```

### OSBYTE Calls
```
LDA #19: JSR &FFF4       \ wait for vsync (OSBYTE 19)
LDA #&E1: LDX #0: LDY #0: JSR &FFF4  \ disable cursor editing (keyboard)
```

## VSync Methods

### Method 1: OSBYTE 19 (simple, OS-friendly)
```
LDA #19
JSR &FFF4
```

### Method 2: Direct VIA polling (faster, no OS overhead)
```
.vsync_wait
    LDA #2              \ bit 1 = vsync
    BIT &FE4D
    BEQ vsync_wait
    STA &FE4D           \ acknowledge
```

## Demo Template

```asm
ORG &1100

\ --- Disable cursor ---
LDA #23: JSR &FFEE
LDA #1:  JSR &FFEE       \ CRTC register 1... actually:

\ Better: use VDU 23,0,10,32,0,0,0,0,0,0 to disable text cursor
\ Or just poke CRTC directly:
\ LDA #10: STA &FE00: LDA #32: STA &FE01

\ --- Set screen mode ---
LDA #22: JSR &FFEE       \ VDU 22
LDA #1:  JSR &FFEE       \ MODE 1

\ --- Disable cursor via CRTC ---
LDA #10: STA &FE00
LDA #32: STA &FE01

\ --- Main loop ---
.main_loop
    \ Wait for vsync
    LDA #19: JSR &FFF4

    \ ... demo effect code here ...

    JMP main_loop

SAVE "Code", &1100, P%, &1100
```

## 6502 Demo Tips

### Zero Page is Fast
Use `&70`–`&8F` for frequently accessed variables. Zero-page addressing saves
a byte and a cycle per instruction.

### Self-Modifying Code
Modify instruction operands directly for speed:
```
    LDA table,X          \ or modify the address:
.smc_load
    LDA &3000            \ modify smc_load+1 and smc_load+2
```

### Unrolled Loops
For screen fills, unroll the inner loop. 256-byte blocks are natural:
```
FOR i, 0, 7
    STA (ptr),Y: INY
NEXT
```

### Sine Tables (assembly-time generation)
```
.sine_table
FOR i, 0, 255
    EQUB INT(127.5 * SIN(i * 2 * PI / 256) + 128)
NEXT
```

### Colour Cycling
Change palette registers each frame for free animation:
```
LDA frame_counter
AND #7
ORA #&10            \ logical colour 1
STA &FE21
```

## Testing Workflow

After writing/editing a `.asm` file:

1. **Build**: Run `make` (or `make build/X.ssd`)
2. **Test with jsbeeb MCP tools**:
   - `create_machine` — boot a BBC Micro
   - `boot_disc` with `build/X.ssd` — load and autoboot
   - `run_for_cycles` with ~200000000 (100M cycles ≈ boot + several frames)
   - `screenshot` — capture the screen
   - `destroy_machine` — clean up
3. **Iterate**: fix issues and repeat

## Lessons Learned

Things that have tripped us up — check these if something looks wrong:

- **80 CRTC columns, not 20**: When filling screen memory in MODE 2, iterate
  over **80** CRTC columns (not 20 display characters). Each CRTC column is 8
  bytes. Getting this wrong fills only 25% of the screen.
- **Boot time**: After `boot_disc`, the BBC runs the DFS boot sequence
  (`*RUN Code`). Allow ~100M cycles (~50ms emulated) before expecting the demo
  code to be running. Check `run_for_cycles` text output for `*RUN Code` to
  confirm the boot has started.
- **Screen fill speed**: Filling all 20K of MODE 2 screen memory takes ~0.5M
  cycles (~0.25s at 2MHz). For demos that fill once then animate via palette,
  this is fine. For per-frame redraws, stick to MODE 5 (10K) or use partial
  updates.

## OS Entry Points

```
&FFEE = OSWRCH  — write character in A
&FFF4 = OSBYTE  — multi-purpose OS call (A=function, X/Y=params)
&FFF7 = OSCLI   — execute * command (XY points to string)
&FFE0 = OSRDCH  — read character
&FFE3 = OSASCI  — OSWRCH but also sends CR after LF
```
