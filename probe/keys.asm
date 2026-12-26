; An independent 8086 Win16 keyboard and window-lifecycle probe.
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
line2 equ 224
count equ 250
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
mov ax,0x4c0c
cmp word [created],1
jne .exit
inc ax
%ifdef PATTERN
cmp word [count],1
jne .exit
%elifdef ALTKEY
cmp word [count],4
jne .exit
inc ax
cmp word [chars],0x6646         ; F for Alt-F down, f for translated system char
jne .exit
cmp word [chars+2],0x2b73       ; s, + for Enter
jne .exit
%else
cmp word [count],3
jne .exit
inc ax
cmp word [chars],0x6261
jne .exit
cmp byte [chars+2],'3'
jne .exit
%endif
xor al,al
.exit:
int 0x21

wndproc:
push bp
mov bp,sp
push bx
push si
push di
mov ax,[bp+12]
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
%ifdef PATTERN
%ifdef BLIT
%include "blit.inc"
%else
%include "pattern.inc"
%endif
%else
text 8,line1,32
text 28,line2,7
cmp word [count],0
je .end
text 46,chars,[count]
.end:
%endif
push word [bp+14]
farptr ps
user 40
jmp .zero
.key:
cmp ax,16
je .quit
%ifdef ALTKEY
cmp ax,0x104                    ; WM_SYSKEYDOWN
je .system
cmp ax,0x106                    ; WM_SYSCHAR
jne .ordinary
test word [bp+8],0x2000         ; Alt context in high word of lParam
jz .bad
mov ax,[bp+10]
or al,32
cmp al,'f'
jne .bad
jmp .append
.system:
test word [bp+8],0x2000
jz .bad
mov ax,[bp+10]
cmp ax,'F'
je .append
.bad:
mov al,'?'
jmp .append
.ordinary:
%endif
cmp ax,0x102
jne .default
mov ax,[bp+10]
cmp ax,27
je .quit
cmp ax,'q'
je .quit
%ifdef ALTKEY
cmp ax,13
jne .plain
mov al,'+'
jmp .append
.plain:
cmp ax,'s'
jne .bad                        ; literal F, f and + must not satisfy the test
.append:
%endif
mov bx,[count]
cmp bx,16
jae .zero
mov [bx+chars],al
inc word [count]
push word [bp+14]
pushval 0
push ax
pushval 1
user 125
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
