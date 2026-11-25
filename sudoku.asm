
%define grid_len 81
%define grid_width 9
%define grid_bytes grid_len * 2
%define unit_count 27
%define peers_per_cell 20
%define excl_mask 0b0000000111111111
%define input_buf_len 65536
%define output_buf_len 65536
%define puzzle_out_len grid_len + grid_width

default abs

section .bss
align 16
	grid resw grid_len + 1
	units resw unit_count
	queue resb grid_len + 8
	value_bits resw 512
	undetermined resw 512
	field_to_char resb 512
	peers resb grid_len * peers_per_cell
	cell_row resb grid_len
	cell_col resb grid_len
	cell_sub resb grid_len
	unit_ids resb 3
	char_mask resw 256
	is_cell resb 256
	input_buf resb input_buf_len
	output_buf resb output_buf_len

section .rodata
align 16
UNIT_CELLS:
	db 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26
	db 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53
	db 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80
	db 0, 9, 18, 27, 36, 45, 54, 63, 72, 1, 10, 19, 28, 37, 46, 55, 64, 73, 2, 11, 20, 29, 38, 47, 56, 65, 74
	db 3, 12, 21, 30, 39, 48, 57, 66, 75, 4, 13, 22, 31, 40, 49, 58, 67, 76, 5, 14, 23, 32, 41, 50, 59, 68, 77
	db 6, 15, 24, 33, 42, 51, 60, 69, 78, 7, 16, 25, 34, 43, 52, 61, 70, 79, 8, 17, 26, 35, 44, 53, 62, 71, 80
	db 0, 1, 2, 9, 10, 11, 18, 19, 20, 3, 4, 5, 12, 13, 14, 21, 22, 23, 6, 7, 8, 15, 16, 17, 24, 25, 26
	db 27, 28, 29, 36, 37, 38, 45, 46, 47, 30, 31, 32, 39, 40, 41, 48, 49, 50, 33, 34, 35, 42, 43, 44, 51, 52, 53
	db 54, 55, 56, 63, 64, 65, 72, 73, 74, 57, 58, 59, 66, 67, 68, 75, 76, 77, 60, 61, 62, 69, 70, 71, 78, 79, 80

section .text
	global _start

; Mask lookup tables built at startup from value -> 1 << (value - 1) ^ EXCL.
init_tables:
	lea rdi, [undetermined]
	mov eax, excl_mask
	mov ecx, 512
	rep stosw
	lea rdi, [field_to_char]
	mov al, '?'
	mov ecx, 512
	rep stosb
	mov byte [is_cell + '?'], 1	; '?' is a cell, with no exclusions
	xor r8d, r8d
.loop:
	mov ecx, r8d
	mov edx, 1
	shl edx, cl			; value bit
	mov eax, edx
	xor eax, excl_mask		; e.g. 5 -> 0b111101111
	mov word [value_bits + rax * 2], dx
	mov word [undetermined + rax * 2], 0
	mov ecx, r8d
	add ecx, '1'
	mov byte [field_to_char + rax], cl
	mov word [char_mask + rcx * 2], ax
	mov byte [is_cell + rcx], 1
	inc r8d
	cmp r8d, grid_width
	jb .loop
	jmp init_cells

; Fill cell_row, cell_col and cell_sub for all 81 cells.
init_cells:
	xor r8d, r8d			; cell
	xor r9d, r9d			; row
.row:
	xor r10d, r10d			; column
.col:
	mov byte [cell_row + r8], r9b
	mov byte [cell_col + r8], r10b
	mov rax, r9
	mov ecx, 3
	xor edx, edx
	div rcx
	lea r11d, [rax + rax * 2]	; (row / 3) * 3
	mov rax, r10
	xor edx, edx
	div rcx
	add eax, r11d			; + column / 3
	mov byte [cell_sub + r8], al
	inc r8d
	inc r10d
	cmp r10d, grid_width
	jb .col
	inc r9d
	cmp r9d, grid_width
	jb .row
	ret

; Build the 20 peers of every cell from UNIT_CELLS: its row, column and
; subgrid, without itself and without repeats.
init_peers:
	push rbx
	push rbp
	lea rbx, [UNIT_CELLS]
	xor r8d, r8d			; cell
.cell:
	movzx eax, byte [cell_row + r8]
	mov byte [unit_ids], al
	movzx eax, byte [cell_col + r8]
	add eax, grid_width
	mov byte [unit_ids + 1], al
	movzx eax, byte [cell_sub + r8]
	add eax, grid_width * 2
	mov byte [unit_ids + 2], al
	xor r9d, r9d			; peers found
	xor r10d, r10d			; unit slot
.unit:
	movzx eax, byte [unit_ids + r10]
	imul rax, grid_width
	lea rsi, [rbx + rax]		; first cell of this unit
	xor r11d, r11d			; cell within the unit
.slot:
	movzx ebp, byte [rsi + r11]
	cmp rbp, r8
	je .next_slot
	lea rdx, [r8 + r8 * 4]
	shl rdx, 2			; cell * 20
	xor ecx, ecx
.check:
	cmp ecx, r9d
	jae .add
	cmp byte [peers + rdx + rcx], bpl
	je .next_slot
	inc ecx
	jmp .check
.add:
	mov byte [peers + rdx + r9], bpl
	inc r9d
.next_slot:
	inc r11d
	cmp r11d, grid_width
	jb .slot
	inc r10d
	cmp r10d, 3
	jb .unit
	inc r8d
	cmp r8d, grid_len
	jb .cell
	pop rbp
	pop rbx
	ret

; rdi : board. Fills units[] with the row, column and subgrid exclusions.
; esi/edx/ecx hold the band's three subgrid accumulators; ebx holds the row
; accumulator. Unrolled over all 81 cells by the assembler.
align 64
collect_exclusions:
	push rbx
%assign row 0
%rep 9
	%if row % 3 == 0
	xor esi, esi
	xor edx, edx
	xor ecx, ecx
	%endif
	xor ebx, ebx
	%assign k 0
	%rep 9
	movzx eax, word [rdi + row * 18 + k * 2]
	movzx eax, word [value_bits + rax * 2]
	or ebx, eax
	or word [units + 18 + k * 2], ax
	%if k < 3
	or esi, eax
	%elif k < 6
	or edx, eax
	%else
	or ecx, eax
	%endif
	%assign k k+1
	%endrep
	mov word [units + row * 2], bx
	%if row % 3 == 2
	mov word [units + 36 + (row / 3) * 6 + 0], si
	mov word [units + 36 + (row / 3) * 6 + 2], dx
	mov word [units + 36 + (row / 3) * 6 + 4], cx
	%endif
	%assign row row+1
%endrep
	pop rbx
	ret

; rdi : board. Returns al = any cell changed.
align 64
apply_exclusions:
	push rbx
	xor r8d, r8d			; changed
%assign row 0
%rep 9
	movzx ebx, word [units + row * 2]
	%assign k 0
	%rep 9
	movzx eax, word [rdi + row * 18 + k * 2]
	movzx ecx, word [units + 18 + k * 2]
	or ecx, ebx
	or cx, word [units + 36 + (row / 3) * 6 + (k / 3) * 2]
	movzx edx, word [undetermined + rax * 2]
	and ecx, edx
	or ecx, eax
	mov word [rdi + row * 18 + k * 2], cx
	xor ecx, eax
	or r8d, ecx
	%assign k k+1
	%endrep
	%assign row row+1
%endrep
	mov eax, r8d
	pop rbx
	ret

; rdi : board. Runs collect/apply until the board stops changing.
propagate_root:
	push rbx
	mov rbx, rdi
.loop:
	xorps xmm0, xmm0
	movdqu [units], xmm0
	movdqu [units + 16], xmm0
	movdqu [units + 32], xmm0
	movq [units + 48], xmm0
	mov rdi, rbx
	call collect_exclusions
	mov rdi, rbx
	call apply_exclusions
	test eax, eax
	jnz .loop
	pop rbx
	ret

; rdi : board, rsi : newly determined cell. al = 0 on contradiction.
; The 20-peer loop is unrolled, and the "newly determined" enqueue is
; branchless: the slot is always written, the tail only advances when the peer
; really became determined. A skip when nothing changed keeps the common case
; cheap, so this is one branch per peer instead of three.
align 64
propagate_peer:
	push rbx
	push rbp
	push r12
	push r13
	push r14
	push r15
	mov rbx, rdi
	mov byte [queue], sil
	xor r8d, r8d			; head
	mov r9d, 1			; tail
.loop:
	cmp r8d, r9d
	jge .ok
	movzx r10d, byte [queue + r8]
	inc r8d
	movzx r11d, word [rbx + r10 * 2]
	xor r11d, excl_mask		; value to exclude from every peer
	lea r12, [r10 + r10 * 4]
	shl r12, 2			; cell * 20
%assign k 0
%rep 20
	movzx ebp, byte [peers + r12 + k]
	movzx r14d, word [rbx + rbp * 2]
	mov r15d, r14d
	or r15d, r11d
	cmp r15d, r14d
	je .next_ %+ k
	cmp r15d, excl_mask
	je .fail
	mov word [rbx + rbp * 2], r15w
	movzx eax, word [value_bits + r15 * 2]
	mov byte [queue + r9], bpl
	test eax, eax
	setne al
	movzx eax, al
	add r9, rax
.next_ %+ k:
%assign k k+1
%endrep
	jmp .loop
.ok:
	mov eax, 1
	jmp .done
.fail:
	xor eax, eax
.done:
	pop r15
	pop r14
	pop r13
	pop r12
	pop rbp
	pop rbx
	ret

; rdi : board. eax = 0 branch, 1 complete, 2 contradiction.
; rdx = cell index, rcx = candidate mask.
best_cell:
	mov r8d, grid_width + 1
	xor r9d, r9d
	xor edx, edx
	xor ecx, ecx
.loop:
	movzx eax, word [rdi + r9 * 2]
	not eax
	and eax, excl_mask
	popcnt r10d, eax
	test r10d, r10d
	jz .contradiction
	cmp r10d, 1
	je .next
	cmp r10d, r8d
	jae .next
	mov r8d, r10d
	mov rdx, r9
	mov rcx, rax
.next:
	inc r9
	cmp r9, grid_len
	jb .loop
	xor eax, eax
	cmp r8d, grid_width
	jbe .done
	mov eax, 1
.done:
	ret
.contradiction:
	mov eax, 2
	ret

; rdi : board. eax = 1 solved, 0 exhausted. On success the solution is in grid.
search:
	push rbx
	push r12
	push r13
	push r14
	push r15
	mov rbx, rdi
	call best_cell
	cmp eax, 1
	je .complete
	cmp eax, 2
	je .fail
	mov r12, rcx
	mov r13, rdx
.try:
	test r12, r12
	jz .fail
	mov r15, r12
	neg r15
	and r15, r12
	xor r12, r15
	sub rsp, grid_bytes + 14			; 176, keeps rsp 16-byte aligned
	mov r14, rsp
	movdqu xmm0, [rbx + 0]
	movdqu [r14 + 0], xmm0
	movdqu xmm0, [rbx + 16]
	movdqu [r14 + 16], xmm0
	movdqu xmm0, [rbx + 32]
	movdqu [r14 + 32], xmm0
	movdqu xmm0, [rbx + 48]
	movdqu [r14 + 48], xmm0
	movdqu xmm0, [rbx + 64]
	movdqu [r14 + 64], xmm0
	movdqu xmm0, [rbx + 80]
	movdqu [r14 + 80], xmm0
	movdqu xmm0, [rbx + 96]
	movdqu [r14 + 96], xmm0
	movdqu xmm0, [rbx + 112]
	movdqu [r14 + 112], xmm0
	movdqu xmm0, [rbx + 128]
	movdqu [r14 + 128], xmm0
	movdqu xmm0, [rbx + 144]
	movdqu [r14 + 144], xmm0
	mov ax, word [rbx + 160]
	mov word [r14 + 160], ax
	mov rax, excl_mask
	xor rax, r15
	mov word [r14 + r13 * 2], ax
	mov rdi, r14
	mov rsi, r13
	call propagate_peer
	test eax, eax
	jz .try_fail
	mov rdi, r14
	call search
	add rsp, grid_bytes + 14
	test eax, eax
	jnz .success
	jmp .try
.try_fail:
	add rsp, grid_bytes + 14
	jmp .try
.success:
	mov eax, 1
	jmp .done
.complete:
	movdqu xmm0, [rbx + 0]
	movdqu [grid + 0], xmm0
	movdqu xmm0, [rbx + 16]
	movdqu [grid + 16], xmm0
	movdqu xmm0, [rbx + 32]
	movdqu [grid + 32], xmm0
	movdqu xmm0, [rbx + 48]
	movdqu [grid + 48], xmm0
	movdqu xmm0, [rbx + 64]
	movdqu [grid + 64], xmm0
	movdqu xmm0, [rbx + 80]
	movdqu [grid + 80], xmm0
	movdqu xmm0, [rbx + 96]
	movdqu [grid + 96], xmm0
	movdqu xmm0, [rbx + 112]
	movdqu [grid + 112], xmm0
	movdqu xmm0, [rbx + 128]
	movdqu [grid + 128], xmm0
	movdqu xmm0, [rbx + 144]
	movdqu [grid + 144], xmm0
	mov ax, word [rbx + 160]
	mov word [grid + 160], ax
	mov eax, 1
	jmp .done
.fail:
	xor eax, eax
.done:
	pop r15
	pop r14
	pop r13
	pop r12
	pop rbx
	ret

; rdi : board. eax = 1 if a value repeats in any row, column or subgrid.
; Needed: propagation never overwrites a determined cell, so two givens with the
; same value both survive it, and the search would then happily fill the rest of
; a board that cannot satisfy its own givens.
has_errors:
	xor r8d, r8d
.unit:
	lea rax, [r8 + r8 * 8]
	xor r9d, r9d
%assign k 0
%rep 9
	lea r11, [rax + k]
	movzx r11d, byte [UNIT_CELLS + r11]
	movzx r11d, word [rdi + r11 * 2]
	movzx r11d, word [value_bits + r11 * 2]
	test r9d, r11d
	jnz .error
	or r9d, r11d
%assign k k+1
%endrep
	inc r8
	cmp r8, unit_count
	jb .unit
	xor eax, eax
	ret
.error:
	mov eax, 1
	ret

; Solve the parsed board in grid and append its 90 output bytes to r15.
emit_solution:
	lea rdi, [grid]
	call propagate_root
	lea rdi, [grid]
	call has_errors
	test eax, eax
	jnz .format
	lea rdi, [grid]
	call search
.format:
%assign row 0
%rep 9
%assign k 0
%rep 9
	movzx eax, word [grid + row * 18 + k * 2]
	mov al, byte [field_to_char + rax]
	mov byte [output_buf + r15 + row * 10 + k], al
%assign k k+1
%endrep
	mov byte [output_buf + r15 + row * 10 + 9], 10
%assign row row+1
%endrep
	add r15, puzzle_out_len
	ret

flush_output:
	test r15, r15
	jz .done
	mov rax, 1
	mov rdi, 1
	lea rsi, [output_buf]
	mov rdx, r15
	syscall
	xor r15d, r15d
.done:
	ret

_start:
	cld
	call init_tables
	call init_peers
	xor r12d, r12d			; cells collected
	xor r13d, r13d			; input position
	xor r14d, r14d			; input length
	xor r15d, r15d			; output position
.next_char:
	cmp r13, r14
	jb .have_char
	xor eax, eax
	xor edi, edi
	lea rsi, [input_buf]
	mov rdx, input_buf_len
	syscall
	test rax, rax
	jz .finish
	mov r14, rax
	xor r13d, r13d
.have_char:
	movzx eax, byte [input_buf + r13]
	inc r13
	movzx ecx, byte [is_cell + rax]
	movzx edx, word [char_mask + rax * 2]
	mov word [grid + r12 * 2], dx		; speculative, grid is padded
	add r12, rcx
	cmp r12, grid_len
	jb .next_char
	cmp r15, output_buf_len - puzzle_out_len
	jb .room
	call flush_output
.room:
	call emit_solution
	xor r12d, r12d
	jmp .next_char
.finish:
	call flush_output
	mov rax, 60
	xor edi, edi
	syscall
