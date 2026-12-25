; Original 8086 Win16 application. Read 20 pages from the file, then revisit page 0.
cpu 8086
bits 16
%macro kernel 1
 db 0x9a
 dw 0xffff,%1
%endmacro
%define page 8192
%define fd 18
%define slot 20
%define dest 22
%define oldcs 32
%define number 34
%define gap 36
%define report 48
%define nameoff 128
%macro failif 2
 j%1 %%done
 mov ax,0x4c00+%2
 int 0x21
%%done:
%endmacro
 mov ax,nameoff
 push ds
 push ax
 xor ax,ax
 push ax
 kernel 85
 cmp ax,-1
 failif ne,11
 mov [fd],ax
 call alloc
 mov [dest],ax
 mov [oldcs],ax
 mov word [slot],0
 mov word [number],0
again:
 call gate
 cmp ax,[number]
 failif e,22
 inc word [number]
 cmp word [number],20
 jb again
 ; Evict the last page. Reserve one unused block to force a different address.
 push word [dest]
 kernel 17
 or ax,ax
 failif z,23
 mov ax,page
 call block
 mov [gap],ax
 call alloc
 cmp ax,[oldcs]
 failif ne,24
 mov [dest],ax
 mov word [number],0
 call gate
 test ax,ax
 failif z,25
 push word [dest]
 kernel 17
 or ax,ax
 failif z,26
 push word [gap]
 kernel 17
 or ax,ax
 failif z,27
 push word [fd]
 kernel 81
 or ax,ax
 failif z,28
 ; Write the two observed real-mode segment addresses into the result.
 mov di,report+27
 mov ax,[oldcs]
 call hex
 mov di,report+37
 mov ax,[dest]
 call hex
 push ds
 mov ax,nameoff+16
 push ax
 xor ax,ax
 push ax
 kernel 83
 cmp ax,-1
 failif ne,29
 mov [fd],ax
 push ax
 push ds
 mov ax,report
 push ax
 mov ax,64
 push ax
 kernel 86
 cmp ax,64
 failif e,30
 push word [fd]
 kernel 81
 or ax,ax
 failif z,31
 mov ax,0x4c00
 int 0x21
hex:
 mov cx,4
.digit:
 rol ax,1
 rol ax,1
 rol ax,1
 rol ax,1
 mov bl,al
 and bl,15
 add bl,'0'
 cmp bl,'9'
 jbe .emit
 add bl,7
.emit:
 mov [di],bl
 inc di
 loop .digit
 ret
alloc:
 mov ax,page
block:
 xor dx,dx
 push dx
 push dx
 push ax
 kernel 15
 or ax,ax
 failif nz,12
 ret
gate:
 mov ax,[number]
 mov bx,page+16
 mul bx
 add ax,2048
 adc dx,0
 push word [fd]
 push dx
 push ax
 xor ax,ax
 push ax
 kernel 84
 cmp dx,-1
 failif ne,13
 push word [fd]
 push word [dest]
 xor ax,ax
 push ax
 mov ax,page
 push ax
 kernel 82
 cmp ax,page
 failif e,14
 ; Read and validate one non-additive internal segment relocation.
 push word [fd]
 push ds
 mov ax,160
 push ax
 mov ax,10
 push ax
 kernel 82
 cmp ax,10
 failif e,15
 cmp word [160],1
 failif e,16
 cmp word [162],2
 failif e,17
 mov bx,[164]
 cmp bx,8
 failif e,18
 mov ax,[number]
 add ax,3
 cmp [166],ax
 failif e,19
 mov ax,[dest]
 mov es,ax
 cmp word [es:bx],-1
 failif e,20
 mov [es:bx],ax
 call far [slot]
 cmp dx,[dest]
 failif e,21
 ret
