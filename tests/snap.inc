; snap.inc - record the state of the display, for tests/keys.asm and
; tests/snap.asm
;
; snapshot appends a 10-byte record to SNAP.BIN in the current
; directory:
;
;   0  BIOS video mode (INT 10h AH=0Fh, AL)
;   1  in mode 13h, the colour index of the top left pixel, else 0
;   2  its DAC red   (0 to 63), in mode 13h, else 0
;   3  its DAC green
;   4  its DAC blue
;   5  0
;   6  in mode 13h, the number of pixels of another index (a word, so
;      0 for a solid screen), else 0
;   8  the cursor row on the active page (INT 10h AH=03h)
;   9  its column
;
; It preserves every register.  The caller's DS must be its own segment
; (the record is built in snap_rec).

snapshot:
        push    ax
        push    bx
        push    cx
        push    dx
        push    si
        push    di
        push    es

        mov     di, snap_rec
        xor     ax, ax
        mov     [di], ax
        mov     [di + 2], ax
        mov     [di + 4], ax
        mov     [di + 6], ax
        mov     ah, 0Fh
        int     10h                     ; AL = mode, BH = active page
        mov     [di], al
        push    ax
        mov     ah, 03h
        int     10h
        mov     [di + 8], dh
        mov     [di + 9], dl
        pop     ax
        cmp     al, 13h
        jne     .write

        mov     ax, 0A000h
        mov     es, ax
        mov     al, [es:0]
        mov     [di + 1], al
        mov     dx, 3C7h                ; DAC read index
        out     dx, al
        mov     dx, 3C9h
        in      al, dx
        mov     [di + 2], al
        in      al, dx
        mov     [di + 3], al
        in      al, dx
        mov     [di + 4], al
        mov     al, [es:0]              ; count the pixels not AL
        xor     si, si
        xor     bx, bx
        mov     cx, 320 * 200
.count: cmp     [es:si], al
        je      .same
        inc     bx
.same:  inc     si
        loop    .count
        mov     [di + 6], bx

.write: mov     ax, 3D01h               ; open SNAP.BIN for writing
        mov     dx, snap_name
        int     21h
        jnc     .open
        mov     ah, 3Ch                 ; or create it
        xor     cx, cx
        int     21h
        jc      .done
.open:  mov     bx, ax
        mov     ax, 4202h               ; to the end
        xor     cx, cx
        xor     dx, dx
        int     21h
        mov     ah, 40h
        mov     cx, 10
        mov     dx, snap_rec
        int     21h
        mov     ah, 3Eh
        int     21h

.done:  pop     es
        pop     di
        pop     si
        pop     dx
        pop     cx
        pop     bx
        pop     ax
        ret

snap_name:      db      'SNAP.BIN', 0
snap_rec:       times 10 db 0
