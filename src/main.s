.global _start

.equ OPT_SEPIA,     1
.equ OPT_GRAY,      2
.equ OPT_NEG,       3
.equ OPT_HIDE,      4
.equ OPT_EXTRACT,   5
.equ OPT_EXIT,      6

.equ FLAG_FILTER_DONE, 1

.section .bss
.align 3
path_buf:       .skip 512
out_path_buf:   .skip 512
msg_buf:        .skip 2048
bmp_buf_ptr:    .skip 8
bmp_size:       .skip 8
state_flags:    .skip 8

.section .text
_start:
    mov     x19, #0
    ldr     x0, =state_flags
    str     x19, [x0]

load_initial:
    ldr     x0, =path_buf
    mov     x1, #512
    bl      menu_read_abs_path
    ldr     x0, =path_buf
    ldr     x1, =bmp_buf_ptr
    ldr     x2, =bmp_size
    bl      bmp_load_and_validate
    cbnz    w0, load_initial

menu_loop:
    bl      menu_show_and_select

    cmp     w0, #OPT_SEPIA
    b.eq    do_sepia
    cmp     w0, #OPT_GRAY
    b.eq    do_gray
    cmp     w0, #OPT_NEG
    b.eq    do_neg
    cmp     w0, #OPT_HIDE
    b.eq    do_hide
    cmp     w0, #OPT_EXTRACT
    b.eq    do_extract
    cmp     w0, #OPT_EXIT
    b.eq    do_exit
    b       menu_loop

do_sepia:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    bl      filter_sepia
    bl      math_debug_first_pixel
    orr     x19, x19, #FLAG_FILTER_DONE
    b       save_and_return

do_gray:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    bl      filter_grayscale
    bl      math_debug_first_pixel
    orr     x19, x19, #FLAG_FILTER_DONE
    b       save_and_return

do_neg:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    bl      filter_negative
    bl      math_debug_first_pixel
    orr     x19, x19, #FLAG_FILTER_DONE
    b       save_and_return

do_hide:
    ldr     x0, =msg_buf
    mov     x1, #2048
    bl      menu_read_message
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =msg_buf
    bl      stego_hide_message
    cbnz    w0, menu_loop
    b       save_and_return

do_extract:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =msg_buf
    mov     x2, #100
    bl      stego_extract_message
    bl      menu_print_extracted
    b       menu_loop

save_and_return:
    ldr     x0, =out_path_buf
    bl      menu_read_output_path
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =out_path_buf
    ldr     x2, =bmp_size
    ldr     x2, [x2]
    bl      bmp_write_new_file
    b       menu_loop

do_exit:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    cbz     x0, exit_syscall
    ldr     x1, =bmp_size
    ldr     x1, [x1]
    bl      mem_unmap_buffer

exit_syscall:
    mov     x0, #0
    bl      sys_exit