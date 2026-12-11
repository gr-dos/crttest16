; keys - type scripted keys, and record the screen before each one
;
;   keys XXXX...
;
; Test fixture, a TSR.  Each XXXX is a key as INT 16h returns it, in
; hex: scan code, then character (4D00 is Right, 3B00 is F1).  One or
; two digits are a character with scan code 0 (1B is Esc, 31 is 1),
; which is all a program that looks only at the character needs.  Once installed, every INT 16h read (AH=00h or 10h) first appends
; a snapshot of the display to SNAP.BIN (tests/snap.inc), then returns
; the next key of the script; after the last one it returns Esc every
; time, so a program that reads too many keys shows up as extra
; records and still ends.  Every other INT 16h call, the "is a key
; ready" checks included, goes to the BIOS.
;
; Build: nasm -f bin -o keys.com keys.asm

        cpu     8086
        org     100h

        jmp     install

old16:  dd      0
next:   dw      script                  ; the next key to return
last:   dw      script                  ; the end of the script

handler:
        cmp     ah, 00h
        je      .read
        cmp     ah, 10h
        je      .read
        jmp     far [cs:old16]
.read:  sti
        push    ds
        push    si
        push    cs
        pop     ds
        call    snapshot
        mov     ax, 011Bh               ; Esc once the script is used up
        mov     si, [next]
        cmp     si, [last]
        jae     .ret
        lodsw
        mov     [next], si
.ret:   pop     si
        pop     ds
        iret

%include "snap.inc"

script: times 64 dw 0
script_end:

        ; ------------------------------------------------------------
        ; not resident

install:
        cld
        mov     si, 81h
        mov     di, script
.skip:  lodsb
        cmp     al, ' '
        je      .skip
        cmp     al, 9
        je      .skip
        cmp     al, 0Dh
        je      .hook
        cmp     di, script_end
        jae     usage
        dec     si
        xor     dx, dx                  ; one to four hex digits
        mov     cx, 4
.digit: lodsb
        call    hex
        jc      usage
        push    cx
        mov     cl, 4
        shl     dx, cl
        pop     cx
        or      dl, al
        mov     al, [si]
        cmp     al, ' '
        je      .key
        cmp     al, 9
        je      .key
        cmp     al, 0Dh
        je      .key
        loop    .digit
        jmp     usage
.key:
        mov     ax, dx
        stosw
        jmp     .skip

.hook:  mov     [last], di
        mov     ax, 3516h
        int     21h
        mov     [old16], bx
        mov     [old16 + 2], es
        mov     dx, handler
        mov     ax, 2516h
        int     21h
        mov     dx, install + 15        ; keep everything before install
        mov     cl, 4
        shr     dx, cl
        mov     ax, 3100h
        int     21h

usage:  mov     dx, msg_usage
        mov     cx, msg_usage_len
        mov     bx, 2
        mov     ah, 40h
        int     21h
        mov     ax, 4C01h
        int     21h

        ; AL = the value of hex digit AL; CF set if it is not one
hex:    cmp     al, '9'
        ja      .letter
        sub     al, '0'
        cmp     al, 10                  ; CF clear for '0' to '9'
        cmc
        ret
.letter:
        and     al, 0DFh                ; a-f as A-F
        sub     al, 'A'
        cmp     al, 6
        cmc
        jc      .r
        add     al, 10
.r:     ret

msg_usage:
        db      'usage: keys XXXX... (keys in hex: scan code, character)', 13, 10
msg_usage_len equ $ - msg_usage
