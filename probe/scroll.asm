cpu 8086
bits 16
; Move the first black band up into white space on a disposable CGA screen.
%macro api 2
 db 0x9a
 dw 0xffff
 db %2,%1
%endmacro
%macro arg 1
 mov ax,%1
 push ax
%endmacro
%macro check 2
 j%1 %%ok
 mov ax,0x4c00+%2
 int 0x21
%%ok:
%endmacro
%macro fill 4
 push word [34]
 arg 120
 arg %1
 arg 40
 arg %2
 arg %3
 arg %4
 api 2,29
 test ax,ax
 check nz,11
%endmacro
mov [32],sp
arg 0
api 1,66
test ax,ax
check nz,10
mov [34],ax
fill 60,48,0xff,0x62
fill 72,12,0,0x42
; The source starts at 72. The separate clip begins at 60.
mov word [64],120
mov word [66],72
mov word [68],160
mov word [70],108
mov word [72],120
mov word [74],60
mov word [76],160
mov word [78],108
push word [34]
arg 0
arg -12
push ds
arg 64
push ds
arg 72
arg 0
push ds
arg 80
api 1,221
test ax,ax
check nz,14
cmp word [80],120
check e,15
cmp word [82],96
check e,16
cmp word [84],160
check e,17
cmp word [86],108
check e,18
 ; The small API profile omits GetPixel. Inspect the CGA screen
 ; while dispatching requests for up to 24 seconds.
api 1,13
mov [40],ax
poll:
push ds
arg 128
arg 0
arg 0
arg 0
arg 1
api 1,109
api 1,13
sub ax,[40]
cmp ax,24000
jb poll
arg 0
push word [34]
api 1,68
cmp sp,[32]
check e,23
mov ax,0x4c00
int 0x21
