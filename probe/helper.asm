bits 16
cpu 8086
call far [cs:8]
retf 2
dw 0xffff,0
pushf
pop ax
test ax,1
jz bad
push bp
mov bp,sp
cmp word [bp+10],0x9876
pop bp
jne bad
mov dx,cs
mov ax,ID
stc
retf
bad:
mov ax,0x4c2f
int 0x21
