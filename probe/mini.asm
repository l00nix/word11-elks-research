; Independent segmented W16 exercise. No application code or data.
cpu 8086
bits 16
%ifdef COMPACT
 %define WORK_END 510
 %define ENTRY_END 1022
%else
 %define WORK_END 8190
 %define ENTRY_END 16382
%endif
%ifdef COMPACT
 %define FIXED 512
 %define MOVABLE 512
 %define GROUP_SIZE 4096
%elifdef WIDE
 %define FIXED 16384
 %ifdef CYCLE
  %define MOVABLE 8192
 %else
  %define MOVABLE 28672
 %endif
 %define GROUP_SIZE 49152
%else
 %define FIXED 48
 %define MOVABLE 80
 %define GROUP_SIZE 2688
%endif
%ifdef WORKER
 ; Only worker 5 makes nested calls. Workers 3 and 6 are its two callees.
 %if WORKER = 5
  %macro expect 2
   call far [cs:256 + %1*4]
   cmp ax,%2
   jne .wrong
  %endmacro
  expect 1,0x7306
  expect 2,0x7303
  expect 1,0x7306
 %endif
 cmp word [cs:WORK_END],0x6b00+WORKER
 jne .wrong
 mov ax,0x7300+WORKER
 retf
.wrong:
 xor ax,ax
 retf
 times WORK_END-($-$$) db 0
 dw 0x6b00+WORKER
%elifdef ENTRY
%ifdef WIDE
 %ifdef CYCLE
  mov word [cs:272],5
 .again:
  call far [cs:256]
  cmp ax,0x7305
  jne .failed
  dec word [cs:272]
  jnz .again
  jmp short .checked
 .failed:
  mov ax,0x4c24
  int 0x21
 .checked:
 %endif
 ; The last word must have arrived with the entire segment.
 mov ax,0x4c23
 cmp word [cs:ENTRY_END],0x3c5a
 jne .exit
 xor al,al
.exit:
 int 0x21
 times ENTRY_END-($-$$) db 0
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
%ifdef CYCLE
 %assign index 5
 %rep 2
  request index,0
  mov [es:handle(index)],dx
  or word [es:flags(index)],2
  %assign index index+1
 %endrep
 request 7,GROUP_SIZE
 record 7,dx
%else
 request 5,GROUP_SIZE
 record 5,dx
%endif
.return:
 pop bx
 pop es
 pop bp
 retf 4

; Read a demanded row with the file handle supplied to this callback.
fetch:
 push bp
 mov bp,sp
 push es
 push ds
 push bx
 push si
%ifdef CYCLE
 push di
 mov ax,[bp+6]
 cmp ax,3
 jb .bad
 cmp ax,6
 ja .bad
 dec ax
 mov di,10
 mul di
 mov di,ax
 add di,64
 mov es,[bp+10]
 %define active di
%else
 mov es,[bp+10]
 cmp word [bp+6],4
 jne .bad
 %define active row(4)
%endif
 push word [es:active+8]
 xor ax,ax
 push ax
 push word [es:active+2]
 push ax
 call far [cs:resize]
 mov es,[bp+10]
 or dx,dx
 jz .bad
 mov si,dx
 mov ds,[cs:handles+2]
%ifdef CYCLE
 mov bx,[es:active+8]
 mov ax,[bp+6]
 dec ax
 mov [bx+3],al
%else
 mov byte [263],3
%endif
 mov bx,[bp+8]
 mov dx,[es:active]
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
 mov cx,[es:active+2]
 mov ah,0x3f
 int 0x21
 jc .bad
 cmp ax,[es:active+2]
 jne .bad
%ifdef CYCLE
 ; Use W16's stable entry pointers across all loads and returns.
 %assign ordinal 1
 %rep 3
  push word [bp+10]
  mov ax,ordinal
  push ax
  call far [cs:lookup]
  test dx,dx
  jz .bad
  mov ds,si
  mov [256+(ordinal-1)*4],ax
  mov [258+(ordinal-1)*4],dx
  %assign ordinal ordinal+1
 %endrep
 mov es,[bp+10]
%endif
 or word [es:active+4],4
%ifndef SKIP
 push word [es:active+8]
 call far [cs:adjust]
%endif
 mov ax,si
 jmp short .leave
.bad:
 xor ax,ax
.leave:
%ifdef CYCLE
 pop di
%endif
 pop si
 pop bx
 pop ds
 pop es
 pop bp
 retf 6
done:
 retf 2
%endif
