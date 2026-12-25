; An independent 8086 Win16 multiline EDIT and nested callback probe.
cpu 8086
bits 16
%macro pushval 1
 mov ax,%1
 push ax
%endmacro
%macro farptr 1
 push ds
 pushval %1
%endmacro
%macro user 1
 db 0x9a
 dw 0xffff
 db %1,1
%endmacro
%macro text 3
 push word [dc]
 pushval 10
 pushval %1
 farptr %2
 pushval %3
 db 0x9a
 dw 0xffff
 db 33,2
%endmacro

wc equ 64
hwnd equ 96
nc equ 98
created equ 100
dc equ 102
class_name equ 112
title equ 128
line1 equ 160
chars equ 256
msg equ 300
ps equ 340

mov word [wc+2],wndproc
mov [wc+4],cs
mov [wc+10],ds
mov word [wc+16],6
mov word [wc+22],class_name
mov [wc+24],ds
farptr wc
user 57
test ax,ax
jnz .registered
mov ax,0x4c0a
int 0x21
.registered:
farptr class_name
farptr title
pushval 0x00c0
pushval 0
pushval 32
pushval 20
pushval 320
pushval 96
pushval 0
push ax
push ds
push ax
push ax
user 41
test ax,ax
jnz .ready
mov ax,0x4c0b
int 0x21
.ready:
mov [hwnd],ax
push ax
pushval 1
user 42
child equ 104
change equ 106
destroyed equ 108
editclass equ 275
%macro addchar 1
 push word [child]
 pushval 0x0102
 pushval %1
 pushval 0
 push ax
 user 111
%endmacro

; The first control destroys itself via its parent's EN_CHANGE handler.
call create
addchar 'x'
cmp word [destroyed],1
je .again
mov ax,0x4c12
int 0x21
.again:
call create
addchar 'A'
addchar 13
addchar 'B'
push word [child]
pushval 13
pushval 24
farptr chars
user 111
cmp ax,4
jne .failed
cmp word [chars],0x0d41
jne .failed
cmp word [chars+2],0x420a
jne .failed
cmp byte [chars+4],0
jne .failed
cmp word [change],4
je .ready2
.failed:
mov ax,0x4c13
int 0x21
.ready2:
push word [hwnd]
user 22
push word [hwnd]
user 124
.loop:
user 112
farptr msg
pushval 0
push ax
push ax
user 108
test ax,ax
jz .done
farptr msg
user 113
farptr msg
user 114
jmp .loop
.done:
push word [child]
user 53
test ax,ax
jnz .good
mov ax,0x4c14
int 0x21
.good:
; Enter a separate modal bank after the two controls have gone away.
push word [hwnd]
farptr 400
farptr title
pushval 0
user 1
cmp ax,1
je .ok
mov ax,0x4c15
int 0x21
.ok:
mov ax,0x4c00
int 0x21

create:
farptr editclass
pushval 0
push ax
pushval 0x5080
pushval 4
pushval 10
pushval 27
pushval 290
pushval 42
push word [hwnd]
pushval 25
push ds
pushval 0
push ax
user 41
test ax,ax
jnz .created
mov ax,0x4c11
int 0x21
.created:
mov [child],ax
ret
wndproc:
push bp
mov bp,sp
push bx
push si
push di
mov ax,[bp+12]
cmp ax,0x111
jne .nc
cmp word [bp+10],25
jne .zero
cmp word [bp+8],0x300
jne .zero
inc word [change]
cmp word [change],1
jne .zero
push word [bp+6]
user 53
mov [destroyed],ax
jmp .zero
.nc:
cmp ax,0x81
jne .create
inc word [nc]
jmp .default
.create:
cmp ax,1
jne .paint
cmp word [nc],1
jne .default
inc word [created]
jmp .default
.paint:
cmp ax,15
jne .key
push word [bp+14]
farptr ps
user 39
mov [dc],ax
text 8,line1,30
.end:
push word [bp+14]
farptr ps
user 40
jmp .zero
.key:
cmp ax,16
je .quit
cmp ax,0x102
jne .default
mov ax,[bp+10]
cmp ax,27
je .quit
cmp ax,'q'
je .quit
jmp .zero
.quit:
pushval 0
user 6
.zero:
xor ax,ax
xor dx,dx
jmp .return
.default:
push word [bp+14]
push word [bp+12]
push word [bp+10]
push word [bp+8]
push word [bp+6]
user 107
.return:
pop di
pop si
pop bx
pop bp
retf 10
