cpu 8086
bits 16
; Check two Win16 GDI ordinals without any application assets.
%macro api 2
 db 0x9a
 dw 0xffff
 db %2,%1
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
%macro extent 3
 push word [%1]
 api 2,94
 cmp ax,%2
 check e,21
 cmp dx,%3
 check e,22
%endmacro
mov [32],sp
arg 0
api 1,66                     ; GetDC(NULL)
or ax,ax
check nz,10
mov [34],ax
extent 34,1,1
push word [34]
arg 8
api 2,3                      ; MM_ANISOTROPIC
cmp ax,1
check e,11
push word [34]
arg 37
arg -19
api 2,14                     ; SetViewportExt
extent 34,37,-19
arg 0
api 2,94
or ax,dx
check z,12
push word [34]
api 2,52                     ; CreateCompatibleDC
or ax,ax
check nz,13
mov [36],ax
extent 36,1,1
push word [36]
api 2,68
or ax,ax
check nz,14

; Reject a null pointer, offset wrap and a range beyond 1 MiB.
arg 0
arg 0
api 2,62
or ax,ax
check z,15
push ds
arg 0xfff7
api 2,62
or ax,ax
check z,16
arg 0xffff
arg 7
api 2,62
or ax,ax
check z,17

; LOGPEN16. Use a nonzero ignored y component.
mov word [64],0
mov word [66],2
mov word [68],0x7777
mov word [70],0x2233
mov word [72],0x0011
push ds
arg 64
api 2,62
or ax,ax
check nz,18
mov [38],ax
push word [34]
push ax
api 2,45                     ; select and restore the previous pen
or ax,ax
check nz,19
push word [34]
push ax
api 2,45
cmp ax,[38]
check e,20
push word [38]
api 2,69
or ax,ax
check nz,23
arg 0
push word [34]
api 1,68
cmp sp,[32]
check e,24
mov ax,0x4c00
int 0x21
