; snap - record the state of the display
;
;   snap [mXX] [cRRCC]
;
; Test fixture.  Does what each argument says, in order, then appends a
; record to SNAP.BIN (tests/snap.inc) and, in a text mode, writes the
; text screen to SCREEN.BIN:
;
;   mXX     set BIOS video mode XX (hex)
;   cRRCC   put the cursor of the active page at row RR, column CC (hex)
;
; SCREEN.BIN is the active page, characters and attributes, as many
; bytes as the BIOS says the page has (40:4Ch).  Exit status 1 for a bad
; argument or if SCREEN.BIN cannot be written.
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
        or      al, 20h
        cmp     al, 'm'
        je      .mode
        cmp     al, 'c'
        jne     fail
        call    hexbyte                 ; cursor: DH = row, DL = column
        mov     dh, al
        call    hexbyte
        mov     dl, al
        push    dx
        mov     ah, 0Fh                 ; BH = active page
        int     10h
        pop     dx
        mov     ah, 02h
        int     10h
        jmp     .next
.mode:  call    hexbyte
        xor     ah, ah
        int     10h
.next:  cld
        jmp     .skip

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

        ; AL = the next two hex digits at SI
hexbyte: lodsb
        call    hex
        mov     ah, al
        lodsb
        call    hex
        push    cx
        mov     cl, 4
        shl     ah, cl
        pop     cx
        or      al, ah
        ret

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
