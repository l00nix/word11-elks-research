bits 16
cpu 8086
; one Pascal word per call. Check scratch registers, carry, and RETF 2.
mov bp,sp
%macro testgate 2
 mov ax,0x9876
 push ax
 mov si,0x5a12
 mov di,0x4123
 mov bx,0x4444
 mov cx,0xab01
 stc
 db 0x9a
 dw 0xffff,%1
 jc %%carry
 mov ax,0x4c2d
 int 0x21
%%carry:
 cmp ax,%2
 jne %%fail
 cmp bp,sp
 jne %%fail
 cmp si,0x5a12
 jne %%fail
 cmp di,0x4123
 jne %%fail
 cmp bx,0x4444
 jne %%fail
 cmp cx,0xab01
 jne %%fail
 jmp short %%ok
%%fail: mov ax,0x4c2e
 int 0x21
%%ok:
%endmacro
testgate 1,2
mov [24],dx
jmp short phase2
bad: mov ax,0x4c2c
int 0x21
phase2:
testgate 2,3
testgate 3,4
testgate 1,2
cmp dx,[24]
je bad
mov ax,0x4c00
int 0x21
