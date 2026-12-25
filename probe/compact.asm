cpu 8086
bits 16
; Markers 201 and 202 are movable entry ordinals 1 and 2.
; Other markers here are KERNEL ordinals.
%macro call16 1
 db 0x9a
 dw 0xffff,%1
%endmacro
%macro check 2
 j%1 %%ok
 mov ax,0x4c00+%2
 int 0x21
%%ok:
%endmacro
%if PART == 1
mov [4],sp
call16 201
mov [0],ax
push ax
call16 18                   ; lock A
or dx,dx
check nz,31
call16 202                  ; compact while A is locked
push word [0]
call16 22                   ; GlobalFlags
and ax,0x40ff
cmp ax,1
check e,32
push word [0]
call16 19                   ; unlock A
call16 202                  ; now A is idle
push word [0]
call16 22
and ax,0x40ff
cmp ax,0x4000
check e,33
call16 201                  ; reload A, same logical handle
cmp ax,[0]
check e,34
cmp sp,[4]
check e,35
mov ax,0x4c00
int 0x21
%else
push cs
xor ax,ax
push ax
call16 93                   ; GetCodeHandle for our own entry
or ax,ax
check nz,36
%if PART == 3
mov [2],ax
xor ax,ax
push ax
push ax
call16 25                   ; GlobalCompact(0)
or ax,dx
check nz,37
push word [2]
call16 22
test ax,0x4000              ; B must remain resident
check z,38
%endif
retf
%endif
