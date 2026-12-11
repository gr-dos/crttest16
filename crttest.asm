; crttest - full-screen colour patterns for testing a CRT
;
; 8086 assembly for MS-DOS 2.0 and later, built as a .COM with NASM.
; Needs a VGA or MCGA with a colour display.  The patterns are drawn in
; BIOS mode 13h (320x200, 256 colours: 31.5 kHz, 70 Hz on both), whose
; colours come straight from the DAC, so a primary is the DAC's full
; 63 on one channel and 0 on the other two.  No timings are programmed:
; the only modes set are 13h and, on exit, the mode crttest started in.
;
; Each solid pattern fills the screen with colour index PIX and loads
; that pattern's colour into DAC entry PIX.  Entry 0, which the border
; (overscan) shows, stays black, and the help screen uses entries 0 and
; HELPFG, so neither is ever changed.
;
; Build: nasm -f bin -DVERSION='"0.01"' -o crttest.com crttest.asm

        cpu     8086
        org     100h

%ifndef VERSION
%define VERSION 'unknown'
%endif

NPAT    equ     6                       ; patterns, keys 1 to NPAT
PIX     equ     1                       ; colour index of the patterns
HELPFG  equ     7                       ; help text: mode 13h light grey
SCRMAX  equ     8000                    ; largest text screen kept (80x50)

start:
        ; The direction flag is cleared here and again before every
        ; string instruction that follows a BIOS call, in case a BIOS
        ; leaves it set.
        cld

        ; Only the first argument matters: an option ends the program,
        ; and anything else is an error.  Arguments are separated by
        ; blanks (space, tab); there is no quoting.
        mov     si, 81h
        mov     cl, [80h]
        xor     ch, ch
.skip:  jcxz    .none
        lodsb
        dec     cx
        cmp     al, ' '
        je      .skip
        cmp     al, 9
        je      .skip
        dec     si
        inc     cx
        mov     dx, si                  ; DX = the argument
        jmp     .word
.none:  jmp     run                     ; no argument
.word:  jcxz    .end
        lodsb
        dec     cx
        cmp     al, ' '
        je      .back
        cmp     al, 9
        jne     .word
.back:  dec     si
.end:   mov     bx, si
        sub     bx, dx                  ; BX = its length

        mov     si, options
.opt:   lodsb
        test    al, al
        jz      bad
        mov     cl, al
        xor     ch, ch
        mov     di, dx
        cmp     cx, bx
        jne     .no
        repe    cmpsb
        je      .yes
.no:    add     si, cx
        jmp     .opt
.yes:   cmp     si, opt_version_end
        jne     usage

        mov     dx, msg_version
        mov     cx, msg_version_len
        jmp     out

usage:  mov     dx, msg_usage
        mov     cx, msg_usage_len
out:    mov     bx, 1
        call    write
        mov     ax, 4C00h
        jmp     exit

        ; "crttest: unrecognized option 'ARG'" if ARG starts with -,
        ; otherwise "crttest: extra operand 'ARG'"
bad:    mov     si, dx                  ; SI = argument, BX = length
        push    bx
        mov     dx, msg_extra
        mov     cx, msg_extra_len
        cmp     byte [si], '-'
        jne     .say
        mov     dx, msg_option
        mov     cx, msg_option_len
.say:   mov     bx, 2
        call    write
        mov     dx, si
        pop     cx
        call    write
        mov     dx, msg_try
        mov     cx, msg_try_len
        call    write
        mov     ax, 4C01h
exit:   int     21h
        int     20h                     ; DOS 1.x has no function 4Ch

        ; write CX bytes at DX to handle BX
write:  mov     ah, 40h
        int     21h
        ret

        ; ------------------------------------------------------------
        ; the test

run:
        ; Read display combination code: AL = 1Ah on a VGA or MCGA
        ; BIOS, BL = the active display.  An older BIOS returns AL
        ; unchanged.
        mov     ax, 1A00h
        int     10h
        cmp     al, 1Ah
        jne     nodisp
        cmp     bl, 08h                 ; VGA, colour display
        je      .vga
        cmp     bl, 0Ch                 ; MCGA, colour display
        jne     nodisp
.vga:
        ; Remember the mode, and in a colour text mode the screen and
        ; the cursor, to put back on exit.
        mov     ah, 0Fh
        int     10h
        and     al, 7Fh                 ; without "do not clear"
        mov     [oldmode], al
        cmp     al, 3
        ja      .set
        push    ds
        mov     ax, 40h
        mov     ds, ax
        mov     cx, [4Ch]               ; size of the screen in bytes
        mov     si, [4Eh]               ; offset of the active page
        mov     bl, [62h]               ; active page
        xor     bh, bh
        shl     bx, 1
        mov     dx, [bx + 50h]          ; its cursor position
        pop     ds
        cmp     cx, SCRMAX
        ja      .set
        mov     [scrlen], cx
        mov     [cursor], dx
        push    ds
        mov     ax, 0B800h
        mov     ds, ax
        mov     di, screen
        cld
        rep     movsb
        pop     ds

.set:   mov     ax, 0013h
        int     10h
        mov     ah, 0Fh
        int     10h
        and     al, 7Fh
        cmp     al, 13h
        je      .help
        call    restore
        mov     dx, msg_nomode
        mov     cx, msg_nomode_len
        jmp     fail

.help:  call    help

        ; Keys: Left/Right and Space move through the patterns, a digit
        ; picks one, H, ? and F1 show the help, Esc and Ctrl+C exit.
        ; From the help, any other key shows the current pattern.
keys:   xor     ah, ah
        int     16h
        mov     bl, [current]
        test    al, al
        jz      .ext
        cmp     al, 0E0h                ; enhanced keyboard grey keys
        je      .ext
        cmp     al, 27
        je      quit
        cmp     al, 3
        je      quit
        cmp     al, ' '
        je      .next
        cmp     al, '?'
        je      .help
        cmp     al, 'h'
        je      .help
        cmp     al, 'H'
        je      .help
        sub     al, '1'
        cmp     al, NPAT
        jae     .other
        mov     bl, al
        jmp     .draw
.ext:   cmp     ah, 4Dh                 ; Right
        je      .next
        cmp     ah, 4Bh                 ; Left
        je      .prev
        cmp     ah, 3Bh                 ; F1
        je      .help
.other: cmp     byte [inhelp], 0
        je      keys
        jmp     .draw
.next:  cmp     byte [inhelp], 0        ; from the help, the current one
        jne     .draw
        inc     bl
        cmp     bl, NPAT
        jb      .draw
        xor     bl, bl
        jmp     .draw
.prev:  cmp     byte [inhelp], 0
        jne     .draw
        dec     bl
        jns     .draw
        mov     bl, NPAT - 1
.draw:  mov     [current], bl
        call    draw
        jmp     keys
.help:  call    help
        jmp     keys

quit:   call    restore
        mov     ax, 4C00h
        jmp     exit

nodisp: mov     dx, msg_nodisp
        mov     cx, msg_nodisp_len
        ; write the message at DX, CX bytes, to standard error and exit
        ; with status 2
fail:   mov     bx, 2
        call    write
        mov     ax, 4C02h
        jmp     exit

        ; draw pattern BL
draw:   cld
        mov     byte [inhelp], 0
        mov     al, 3
        mul     bl
        mov     si, colours
        add     si, ax
        mov     dx, 3C8h                ; DAC write index
        mov     al, PIX
        out     dx, al
        inc     dx                      ; DAC data: red, green, blue
        lodsb
        out     dx, al
        lodsb
        out     dx, al
        lodsb
        out     dx, al
        mov     al, PIX
        ; fill the mode 13h screen with colour AL
fill:   push    es
        mov     cx, 0A000h
        mov     es, cx
        xor     di, di
        mov     ah, al
        mov     cx, 320 * 200 / 2
        cld
        rep     stosw
        pop     es
        ret

        ; the help screen: black, with grey text
help:   mov     byte [inhelp], 1
        xor     al, al
        call    fill
        mov     ah, 02h                 ; cursor to the top left
        xor     bh, bh
        xor     dx, dx
        int     10h
        mov     si, helptext
.c:     cld                             ; after each INT 10h
        lodsb
        test    al, al
        jz      .r
        mov     ah, 0Eh                 ; write AL, colour BL
        mov     bx, HELPFG
        int     10h
        jmp     .c
.r:     ret

        ; Set the mode crttest started in.  If that is a text mode of
        ; the same size as before, put back what was on its screen and
        ; the cursor.
restore:
        mov     al, [oldmode]
        xor     ah, ah
        int     10h
        mov     cx, [scrlen]
        jcxz    .r
        push    es
        mov     ax, 40h
        mov     es, ax
        cmp     cx, [es:4Ch]
        jne     .pop
        mov     ax, 0B800h
        mov     es, ax
        xor     di, di
        mov     si, screen
        cld
        rep     movsb
        mov     ah, 02h
        xor     bh, bh
        mov     dx, [cursor]
        int     10h
.pop:   pop     es
.r:     ret

        ; ------------------------------------------------------------
        ; data

        ; DAC values (0 to 63) of the patterns, in key order
colours:
        db      63,  0,  0              ; 1 red
        db       0, 63,  0              ; 2 green
        db       0,  0, 63              ; 3 blue
        db      63, 63, 63              ; 4 white
        db       0,  0,  0              ; 5 black
        db      32, 32, 32              ; 6 grey

current: db     0                       ; the pattern shown, 0 to NPAT-1
inhelp:  db     0                       ; 1 while the help is shown
oldmode: db     0
scrlen:  dw     0                       ; bytes kept in screen, or 0
cursor:  dw     0

options:
        db      9, '--version'
opt_version_end:
        db      6, '--help'
        db      2, '-h'
        db      2, '-?'
        db      2, '/?'
        db      0

msg_version:
        db      'crttest (dos-crttest16) ', VERSION, 13, 10
msg_version_len equ $ - msg_version

msg_usage:
        db      'Usage: crttest [OPTION]', 13, 10
        db      'Show full-screen colour patterns for testing a CRT', 13, 10
        db      '(VGA or MCGA, colour display).', 13, 10
        db      13, 10
        db      'Keys:', 13, 10
        db      '  Left, Right, Space  previous / next pattern', 13, 10
        db      '  1 red    2 green    3 blue', 13, 10
        db      '  4 white  5 black    6 grey', 13, 10
        db      '  H, ?, F1            key help', 13, 10
        db      '  Esc                 exit', 13, 10
        db      13, 10
        db      '  -h, --help     display this help and exit', 13, 10
        db      '      --version  output version information and exit', 13, 10
msg_usage_len equ $ - msg_usage

msg_option:
        db      "crttest: unrecognized option '"
msg_option_len equ $ - msg_option

msg_extra:
        db      "crttest: extra operand '"
msg_extra_len equ $ - msg_extra

msg_try:
        db      "'", 13, 10
        db      "Try 'crttest --help' for more information.", 13, 10
msg_try_len equ $ - msg_try

msg_nodisp:
        db      'crttest: needs a VGA or MCGA with a colour display', 13, 10
msg_nodisp_len equ $ - msg_nodisp

msg_nomode:
        db      'crttest: cannot set video mode 13h', 13, 10
msg_nomode_len equ $ - msg_nomode

        ; at most 39 characters a line and 23 lines, so that the 40x25
        ; screen neither wraps nor scrolls
helptext:
        db      'CRTTEST ', VERSION, 13, 10
        db      13, 10
        db      'Left, Right   previous / next pattern', 13, 10
        db      'Space         next pattern', 13, 10
        db      13, 10
        db      '1  red        4  white', 13, 10
        db      '2  green      5  black', 13, 10
        db      '3  blue       6  grey', 13, 10
        db      13, 10
        db      'H, ?, F1      this help', 13, 10
        db      'Esc           exit', 13, 10
        db      13, 10
        db      'VGA mode 13h: 320x200, 70 Hz', 13, 10
        db      13, 10
        db      'Press a key to start.', 0

        section .bss
screen: resb    SCRMAX                  ; the text screen, while testing
