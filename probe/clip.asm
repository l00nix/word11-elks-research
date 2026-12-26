; Standalone USER clipboard dispatch and Pascal stack test.
cpu 8086
bits 16
%macro arg 1
 mov ax,%1
 push ax
%endmacro
%macro check 2
 j%1 %%pass
 mov ax,0x4c00+%2
 int 0x21
%%pass:
%endmacro
%macro api 1
 db 0x9a
 dw 0xffff,%1
 cmp sp,[32]
 check e,99
%endmacro
%macro expect 3
 api %1
 cmp ax,%2
 check e,%3
%endmacro
mov [32],sp
arg 0
expect 137,1,1
arg 0
expect 137,0,2
expect 139,1,3
expect 140,0,4
arg 1
arg 0
expect 141,0,5
arg 1
expect 142,0,6
expect 143,0,7
arg 0
expect 144,0,8
arg 1
expect 193,0,9
push ds
arg 104
arg 1
expect 402,0,10
push ds
arg 96
api 145
cmp ax,0xc000
check ae,11
mov [34],ax
expect 138,1,12
expect 138,0,13
push ds
arg 96
api 145
cmp ax,[34]
check e,14
push word [34]
push ds
arg 128
arg 8
expect 146,4,15
cmp word [128],'EL'
check e,16
cmp word [130],'KS'
check e,17
cmp byte [132],0
check e,18
mov ax,0x4c00
int 0x21
