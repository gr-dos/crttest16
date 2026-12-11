; snap - record the state of the display
;
;   snap        append a record to SNAP.BIN (tests/snap.inc) and, in a
;               text mode, write the text screen to SCREEN.BIN
;   snap XX     first set BIOS video mode XX (two hex digits)
;
; Test fixture.  SCREEN.BIN is the active page, characters and
; attributes, as many bytes as the BIOS says the page has (40:4Ch).
;
; Build: nasm -f bin -o snap.com snap.asm

        cpu     8086
        org     100h

start:
        cld
        mov     si, 81h
.skip:  lodsb
        cmp     al, ' '
        je      .skip
        cmp     al, 0Dh
        je      record
        call    hex
        mov     ah, al
        mov     cl, 4
        shl     ah, cl
        lodsb
        call    hex
        or      al, ah
        xor     ah, ah                  ; set mode AL
        int     10h

record:
        call    snapshot
        mov     ah, 0Fh
        int     10h
        and     al, 7Fh
        mov     dx, 0B800h
        cmp     al, 7
        je      .mono
        cmp     al, 3
        ja      done
        jmp     .text
.mono:  mov     dx, 0B000h
.text:  push    dx
        mov     ah, 3Ch                 ; create SCREEN.BIN
        xor     cx, cx
        mov     dx, screen_name
        int     21h
        pop     dx
        jc      fail
        mov     bx, ax
        push    ds
        xor     ax, ax
        mov     ds, ax
        mov     cx, [44Ch]              ; page size
        mov     si, [44Eh]              ; page offset
        mov     ds, dx
        mov     dx, si
        mov     ah, 40h
        int     21h
        pop     ds
        jc      fail
        mov     ah, 3Eh
        int     21h
done:   mov     ax, 4C00h
        int     21h
fail:   mov     ax, 4C01h
        int     21h

        ; AL = the value of hex digit AL
hex:    cmp     al, '9'
        ja      .letter
        sub     al, '0'
        ret
.letter:
        and     al, 0DFh                ; a-f as A-F
        sub     al, 'A' - 10
        ret

screen_name:    db      'SCREEN.BIN', 0

%include "snap.inc"
