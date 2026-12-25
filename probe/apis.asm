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
mov ax,0x4c00
int 0x21
