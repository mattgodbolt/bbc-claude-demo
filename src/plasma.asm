\ plasma.asm — colour-cycling plasma effect for MODE 2
\ Fill screen once with a static plasma pattern using 16 colour indices,
\ then animate by cycling the palette each frame.
\
\ KEY INSIGHT: In all modes 0-2, the CRTC has 80 character columns,
\ each 8 bytes (= 640 bytes per character row). In MODE 2 each byte
\ encodes 2 pixels, giving 160 pixels across. The "20 characters"
\ visible is a display concept, not a memory layout concept.

ORG &1100

\ Zero-page variables
frame    = &70
xpos     = &71
ypos     = &72
scrn_lo  = &73
scrn_hi  = &74
temp     = &75

\ --- Set MODE 2 (160x256, 16 colours) ---
LDA #22: JSR &FFEE
LDA #2:  JSR &FFEE

\ --- Disable text cursor via CRTC ---
LDA #10: STA &FE00
LDA #32: STA &FE01

\ --- Init frame counter ---
LDA #0
STA frame

\ --- Fill screen with static plasma pattern ---
\ Screen: &3000 to &7FFF (20K), 80 columns × 32 rows × 8 bytes/cell

LDA #&00: STA scrn_lo
LDA #&30: STA scrn_hi

LDA #0: STA ypos

.row_loop
    LDA #0: STA xpos

.col_loop
    \ Compute plasma value: sin(x*3) + sin(y*5)
    \ Using different multipliers for a nice diagonal pattern
    LDA xpos
    ASL A
    CLC: ADC xpos           \ x * 3
    TAX
    LDA sine_table,X
    STA temp

    LDA ypos
    ASL A: ASL A
    CLC: ADC ypos            \ y * 5
    TAX
    LDA sine_table,X
    CLC: ADC temp

    \ Top 4 bits → colour index 0-15
    LSR A: LSR A: LSR A: LSR A

    \ Look up MODE 2 byte encoding for this colour
    TAX
    LDA mode2_byte,X

    \ Fill 8 bytes of this character cell
    LDY #0
.fill_cell
    STA (scrn_lo),Y
    INY
    CPY #8
    BNE fill_cell

    \ Advance screen pointer by 8
    LDA scrn_lo
    CLC: ADC #8
    STA scrn_lo
    LDA scrn_hi
    ADC #0
    STA scrn_hi

    \ Next column (80 CRTC columns per row)
    INC xpos
    LDA xpos
    CMP #80
    BNE col_loop

    \ Next row (32 character rows)
    INC ypos
    LDA ypos
    CMP #32
    BNE row_loop

\ --- Main loop: cycle palette each frame ---
.main_loop
    \ Wait for vsync
    LDA #19: JSR &FFF4

    \ Increment frame counter
    INC frame

    \ Cycle all 16 logical colours through 8 physical colours
    LDX #0
.palette_loop
    TXA
    ASL A: ASL A: ASL A: ASL A   \ logical colour in top nybble
    STA temp

    TXA
    CLC: ADC frame
    AND #7                  \ physical colour 0-7
    EOR #7                  \ palette register needs colour EOR 7
    ORA temp
    STA &FE21

    INX
    CPX #16
    BNE palette_loop

    JMP main_loop

\ --- Sine table (256 entries, values 0-255) ---
.sine_table
FOR i, 0, 255
    EQUB INT(127.5 * SIN(i * 2 * PI / 256) + 128)
NEXT

\ --- MODE 2 colour byte lookup ---
\ Maps colour index (0-15) to the byte with both pixels set to that colour.
\ MODE 2 bit layout per byte (2 pixels):
\   Bit 7: px0 bit 3   Bit 3: px0 bit 1
\   Bit 6: px1 bit 3   Bit 2: px1 bit 1
\   Bit 5: px0 bit 2   Bit 1: px0 bit 0
\   Bit 4: px1 bit 2   Bit 0: px1 bit 0
\ Both pixels same colour: duplicate bits across both positions.
.mode2_byte
FOR i, 0, 15
    b0 = i AND 1
    b1 = (i AND 2) DIV 2
    b2 = (i AND 4) DIV 4
    b3 = (i AND 8) DIV 8
    EQUB (b3 * &80) OR (b3 * &40) OR (b2 * &20) OR (b2 * &10) OR (b1 * &08) OR (b1 * &04) OR (b0 * &02) OR (b0 * &01)
NEXT

SAVE "Code", &1100, P%, &1100
