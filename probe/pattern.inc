; The two rows have opposite starting pixels. From left to right,
; each column gets zero, one or two applications of PDxn.
%macro gdi 1
 db 0x9a
 dw 0xffff
 db %1,2
%endmacro
%macro fill 4
 push word [dc]
 pushval %1
 pushval %2
 pushval 81
 pushval 16
 pushval %3
 pushval %4
 gdi 29
 or ax,ax
 jnz %%ok
 mov ax,0x4c21
 int 0x21
%%ok:
%endmacro
%macro row 3
 fill 16,%1,%2,%3
 fill 112,%1,%2,%3
 fill 208,%1,%2,%3
 fill 112,%1,0xa5,0x65
 fill 208,%1,0xa5,0x65
 fill 208,%1,0xa5,0x65
%endmacro
%macro heading 3
 push word [dc]
 pushval %1
 pushval 4
 farptr %2
 pushval %3
 gdi 33
%endmacro
heading 16,line1,8
heading 112,line1+8,8
heading 208,line1+16,10
pushval 16
pushval 8
pushval 1
pushval 1
farptr 416
gdi 48
or ax,ax
jz .fail
mov [400],ax
push ax
gdi 60
or ax,ax
jz .fail
mov [402],ax
push word [dc]
push ax
gdi 45
or ax,ax
jz .fail
mov [404],ax
push word [dc]
pushval 0
push ax
gdi 9
push word [dc]
pushval 255
pushval 0xffff
gdi 1
row 24,0,0x42
row 48,255,0x62
push word [dc]
push word [404]
gdi 45
cmp ax,[402]
jne .fail
push word [402]
gdi 69
or ax,ax
jz .fail
push word [400]
gdi 69
or ax,ax
jz .fail
mov word [count],1
jmp .painted
.fail:
mov ax,0x4c22
int 0x21
.painted:
