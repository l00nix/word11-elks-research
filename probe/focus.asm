; Check Win16 keyboard focus requested before a child becomes visible.
cpu 8086
bits 16
%macro pushval 1
 mov ax,%1
 push ax
%endmacro
%macro user 1
 db 0x9a
 dw 0xffff
 db %1,1
%endmacro
%macro window 2
 push ds
 pushval 112
 push ds
 pushval 128
 pushval %1
 pushval 0
 pushval 8
 pushval 8
 pushval 160
 pushval 60
 push word [%2]
 pushval 0
 push ds
 push ax
 push ax
 user 41
%endmacro
wc equ 64
parent equ 96
child equ 98
notices equ 100
zero equ 102
sibling equ 104

mov word [wc+2],wndproc
mov [wc+4],cs
mov [wc+10],ds
mov word [wc+16],6
mov word [wc+22],112
mov [wc+24],ds
push ds
pushval wc
user 57                 ; RegisterClass
test ax,ax
jz .fail
window 0x00c0, zero     ; captioned parent
test ax,ax
jz .fail
mov [parent],ax
push ax
pushval 4               ; show without activation
user 42
window 0x4000, parent   ; WS_CHILD without WS_VISIBLE
test ax,ax
jz .fail
mov [child],ax
push ax
user 22                 ; SetFocus
push word [child]
pushval 1
user 42                 ; ShowWindow
user 23                 ; GetFocus
cmp ax,[child]
jne .missing
cmp word [notices],1
jne .duplicate
window 0x5000, parent   ; visible sibling, no request for input
test ax,ax
jz .fail
mov [sibling],ax
push ax
user 45                 ; BringWindowToTop
user 23
cmp ax,[child]
jne .raised
push word [sibling]
pushval 0
user 42                 ; hide the temporary sibling
user 23
cmp ax,[child]
jne .hidden
cmp word [notices],1
jne .duplicate
mov ax,0x4c00
int 0x21
.raised:
mov ax,0x4c0d
int 0x21
.hidden:
mov ax,0x4c0e
int 0x21
.fail:
mov ax,0x4c0a
int 0x21
.missing:
mov ax,0x4c0b
int 0x21
.duplicate:
mov ax,0x4c0c
int 0x21

wndproc:
push bp
mov bp,sp
push bx
push si
push di
cmp word [bp+12],7      ; WM_SETFOCUS
jne .default
mov ax,[bp+14]
cmp ax,[child]
jne .default
inc word [notices]
.default:
push word [bp+14]
push word [bp+12]
push word [bp+10]
push word [bp+8]
push word [bp+6]
user 107
pop di
pop si
pop bx
pop bp
retf 10
