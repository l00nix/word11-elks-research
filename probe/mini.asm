; Independent five-segment W16 exercise. No application code or data.
cpu 8086
bits 16
%ifdef WIDE
 %define FIXED 16384
 %define MOVABLE 28672
 %define GROUP_SIZE 49152
%else
 %define FIXED 48
 %define MOVABLE 80
 %define GROUP_SIZE 2688
%endif
%ifdef ENTRY
%ifdef WIDE
 ; The last word must have arrived with the 16 KiB read.
 mov ax,0x4c23
 cmp word [cs:16382],0x3c5a
 jne .exit
 xor al,al
.exit:
 int 0x21
 times 16382-($-$$) db 0
 dw 0x3c5a
%else
 mov ax,0x4c00
 int 0x21
 times 16-($-$$) db 0
%endif
%else
; Boot assigns a fixed group, a movable group and an empty code handle.
; The fetch callback fills the handle on demand before ENTRY can run.
%define row(x) (64+10*((x)-1))
%define handle(x) (row(x)+8)
%define flags(x) (row(x)+4)
db 'A0'
dw 0
dw boot,0,fetch,0
handles: dd 0
alloc: dd 0
lookup: dd 0
dw done,0
times 36-($-$$) db 0
owner: dd 0
resize: dd 0
adjust: dd 0
%macro request 2
 push word [es:flags(%1)]
 mov ax,%2
 push ax
 xor ax,ax
 push ax
 call far [cs:alloc]
 mov es,[bp+8]
%ifdef WIDE
 ; Stop before storing an owner if allocation failed.
 cmp dx,2
 jb .return
%endif
%endmacro
%macro record 2
 mov [es:handle(%1)],%2
 or word [es:flags(%1)],6
 push word [es:handle(%1)]
 call far [cs:adjust]
 mov es,[bp+8]
%endmacro
%macro storeowner 0
 push ds
 mov bx,dx
 dec bx
 mov ds,bx
 mov [1],es
 pop ds
%endmacro
boot:
 push bp
 mov bp,sp
 push es
 push bx
 mov es,[bp+8]
 request 2,FIXED
 storeowner
 record 2,dx
 request 3,MOVABLE
 storeowner
 push ds
 mov ds,[cs:handles+2]
 mov [256],dx
 mov byte [259],2
 pop ds
 mov bx,256
 record 3,bx
 request 4,0
 mov [es:handle(4)],dx
 or word [es:flags(4)],2
 request 5,GROUP_SIZE
 record 5,dx
.return:
 pop bx
 pop es
 pop bp
 retf 4

; The sole demanded row contains an independent exit test. Read it from
; the guest file with the same handle passed to this callback.
fetch:
 push bp
 mov bp,sp
 push es
 push ds
 push bx
 push si
 mov es,[bp+10]
 cmp word [bp+6],4
 jne .bad
 push word [es:handle(4)]
 xor ax,ax
 push ax
 push word [es:row(4)+2]
 push ax
 call far [cs:resize]
 mov es,[bp+10]
 or dx,dx
 jz .bad
 mov si,dx
 mov ds,[cs:handles+2]
 mov byte [263],3
 mov bx,[bp+8]
 mov dx,[es:row(4)]
%ifdef WIDE
 ; Convert paragraphs to a byte offset in CX:DX, keeping the high bits.
 xor cx,cx
 %rep 4
  shl dx,1
  rcl cx,1
 %endrep
%else
 mov cl,4
 shl dx,cl
 xor cx,cx
%endif
 mov ax,0x4200
 int 0x21
 jc .bad
 mov ds,si
 xor dx,dx
 mov cx,[es:row(4)+2]
 mov ah,0x3f
 int 0x21
 jc .bad
 cmp ax,[es:row(4)+2]
 jne .bad
 or word [es:flags(4)],4
%ifndef SKIP
 push word [es:handle(4)]
 call far [cs:adjust]
%endif
 mov ax,si
 jmp short .leave
.bad:
 xor ax,ax
.leave:
 pop si
 pop bx
 pop ds
 pop es
 pop bp
 retf 6
done:
 retf 2
%endif
