; Independent 8086 self-loader fixture. The matching Win16 driver supplies
; the services at 10h, 14h and 24h. Pascal arguments, left to right.
cpu 8086
bits 16
%define data_row 74
%define code_row 84
%define boot_count 128
%define exit_count 130
%define read_count 132

db 'A0'
dw 0
dw boot,0xffff,load,0xffff
dd 0
alloc: dd 0
entry: dd 0
dw finish,0xffff
times 36-($-$$) db 0
owner: dd 0

; BootApp(hBlock, hFile) loads our fixed data and records its owner.
boot:
 push bp
 mov bp,sp
 push di
 push es
 mov es,[bp+8]
 inc word [es:boot_count] ; counters in fixture-private scratch beyond tables
 push word [es:data_row+4]
 push word [es:data_row+6]
 xor ax,ax
 push ax
 call far [cs:alloc]
 or ax,ax
 jz .end
 mov es,[bp+8]
 mov [es:data_row+8],ax
 or word [es:data_row+4],2
 push dx
 push word [bp+8]
 call far [cs:owner]
 mov es,[bp+8]
 mov bx,[bp+6]
 mov di,data_row
 call fetch
 jc .end
 or word [es:data_row+4],4
.end:
 pop es
 pop di
 pop bp
 retf 4

; LoadAppSeg(hBlock, hFile, id) implements just the one discardable row.
load:
 push bp
 mov bp,sp
 push di
 push es
 xor ax,ax
 cmp word [bp+6],3
 jne .end
 mov es,[bp+10]
 test word [es:code_row+4],6
 jnz .end
 push word [es:code_row+4]
 push word [es:code_row+6]
 push ax
 call far [cs:alloc]
 or ax,ax
 jz .end
 mov es,[bp+10]
 mov [es:code_row+8],ax
 or word [es:code_row+4],2
 push dx
 push word [bp+10]
 call far [cs:owner]
 mov es,[bp+10]
 mov bx,[bp+8]
 mov di,code_row
 call fetch
 jc .fail
 or word [es:code_row+4],4
 push es
 mov ax,1
 push ax
 call far [cs:entry]
 cmp ax,2
 jne .fail
 or dx,dx
 jz .fail
 mov ax,dx
 jmp short .end
.fail:
 xor ax,ax
.end:
 pop es
 pop di
 pop bp
 retf 6

; ES:DI is a memory row, BX is the guest file handle. DOS calls share
; the file position with _lopen. This fixture uses 16-byte sectors.
fetch:
 mov dx,[es:di]
 mov cl,4
 shl dx,cl
 xor cx,cx
 mov ax,0x4200
 int 0x21
 jc .bad
 mov cx,[es:di+2]
 xor dx,dx
 push ds
 mov ds,[es:di+8]
 mov ah,0x3f
 int 0x21
 pop ds
 jc .bad
 cmp ax,[es:di+2]
 jne .bad
 inc word [es:read_count]
 clc
 ret
.bad:
 stc
 ret

finish:
 push bp
 mov bp,sp
 push es
 mov es,[bp+6]
 inc word [es:exit_count]
 pop es
 pop bp
 retf 2
