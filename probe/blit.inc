; Exercise SRCCOPY from a monochrome memory DC, full and partial width.
%macro gdi 1
 db 0x9a
 dw 0xffff
 db %1,2
%endmacro
%macro heading 3
 push word [dc]
 pushval %1
 pushval 4
 farptr %2
 pushval %3
 gdi 33
%endmacro
%macro copy 4
 ; Drop idle code banks before each copy.
 pushval 0
 push ax
 db 0x9a
 dw 0xffff
 db 25,3
 push word [dc]
 pushval %1
 pushval %2
 pushval %3
 pushval 8
 push word [402]
 pushval %4
 pushval 0
 pushval 0xcc
 pushval 0x20
 gdi 34
 test ax,ax
 jz .fail
%endmacro
heading 16,line1,8
heading 112,line1+8,9
heading 208,line1+17,10
pushval 64
pushval 8
pushval 1
pushval 1
farptr 416
gdi 48
test ax,ax
jz .fail
mov [400],ax
push word [dc]
gdi 52
test ax,ax
jz .fail
mov [402],ax
push ax
push word [400]
gdi 45
test ax,ax
jz .fail
mov [404],ax
%assign y 24
%rep 4
 copy 16,y,64,0
 copy 112,y,32,0
 copy 208,y,32,32
 %assign y y+8
%endrep
push word [402]
push word [404]
gdi 45
cmp ax,[400]
jne .fail
push word [402]
gdi 68
test ax,ax
jz .fail
push word [400]
gdi 69
test ax,ax
jz .fail
mov word [count],1
jmp .painted
.fail:
mov ax,0x4c22
int 0x21
.painted:
