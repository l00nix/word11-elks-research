cpu 8086
bits 16
%macro api 1
 db 0x9a
 dw 0xffff,%1
%endmacro
%macro check 2
 j%1 %%ok
 mov ax,0x4c00+%2
 int 0x21
%%ok:
%endmacro
%macro arg 1
 mov ax,%1
 push ax
%endmacro
mov [32],sp
arg 0
arg 0
mov dx,999
api 157
or ax,dx
check z,11
cmp sp,[32]
check e,12
arg 5
arg 0
api 157
test ax,ax
check z,13
cmp bx,5
check e,14
mov byte [192],0x55
push ds
arg 300
push ds
arg 64
arg 0x100
api 74
test ax,ax
check z,15
cmp byte [64],128
check e,16
cmp byte [192],0x55
check e,17
push ds
arg 300
push ds
arg 64
arg 0x8100
api 74
test ax,ax
check z,18
arg 65534
api 94
test ax,ax
check z,19
mov word [224],0
mov word [226],155
arg 224
api 94
test ax,ax
check nz,20
arg 2
arg 0
arg 32
api 15
test ax,ax
check nz,21
mov [34],ax
push ax
api 18
test dx,dx
check nz,22
mov word [224],2
mov word [226],1
mov word [228],123
mov [230],dx
mov [36],dx
push word [34]
api 19
push word [34]
api 164
cmp word [228],0
check e,23
push word [34]
arg 0
arg 128
arg 2
api 16
cmp ax,[34]
check e,24
push ax
api 18
cmp dx,[230]
check e,25
cmp dx,[36]
check ne,26
push word [34]
api 19
push word [34]
arg 0
arg 0
arg 2
api 16
cmp ax,[34]
check e,27
cmp ax,[230]
check e,28
push word [34]
api 17
cmp word [230],0
check e,31
xor ax,ax
push ax
api 94
test ax,ax
check nz,29
cmp sp,[32]
check e,30
; IOCTL drive locality uses BL, not the full handle in BX.
mov bx,0xab00
mov ax,0x4409
mov dx,0xffff
stc
int 0x21
check nc,32
cmp dx,0x0200
check e,33
mov bx,3
mov dx,0xffff
mov ax,0x4409
stc
int 0x21
check nc,34
cmp dx,0x0200
check e,35
mov bx,1
mov dx,0x5678
mov ax,0x4409
clc
int 0x21
check c,36
cmp ax,15
check e,37
cmp dx,0x5678
check e,38
xor bx,bx
mov ax,0x5900
int 0x21
cmp ax,15
check e,39
cmp ch,2
check e,40
; Existing handle query on stdout must still work.
mov bx,1
mov ax,0x4400
int 0x21
check nc,41
cmp dx,0x0082
check e,42
mov ax,0x4c00
int 0x21
