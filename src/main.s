.global _start

.equ OPT_SEPIA,       1
.equ OPT_GRAY,        2
.equ OPT_NEG,         3
.equ OPT_HIDE,        4
.equ OPT_EXTRACT,     5
.equ OPT_EXIT,        6

.equ FILTER_SEPIA,    1
.equ FILTER_GRAY,     2
.equ FILTER_NEG,      3

.equ PATH_BUF_SIZE,    512
.equ MSG_BUF_SIZE,     2048
.equ EXTRACT_MAX_LEN,  100
.equ RET_EOF,          -2
.equ BMP_PIXEL_OFFSET, 40

.section .bss
.align 3
path_buf:       .skip PATH_BUF_SIZE
out_path_buf:   .skip PATH_BUF_SIZE
msg_buf:        .skip MSG_BUF_SIZE
bmp_buf_ptr:    .skip 8
bmp_size:       .skip 8
bmp_info:       .skip 80

.section .text
_start:

load_initial:
    // 1. Solicitar y validar ruta absoluta (debe iniciar con '/')
    ldr     x0, =path_buf
    mov     x1, #PATH_BUF_SIZE
    bl      menu_read_abs_path
    cmp     w0, #RET_EOF
    b.eq    do_exit
    cbnz    w0, load_initial

    // 2. Abrir y cargar archivo completo en memoria
    ldr     x0, =path_buf
    ldr     x1, =bmp_buf_ptr
    ldr     x2, =bmp_size
    bl      bmp_load_file
    cbnz    x0, load_error

    // 3. Validar cabecera BMP y llenar estructura bmp_info
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_size
    ldr     x1, [x1]
    ldr     x2, =bmp_info
    bl      bmp_validate
    cbnz    x0, load_invalid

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

load_error:
    bl      menu_print_error_load
    b       load_initial

load_invalid:
    bl      menu_print_error_validate
    // Liberar memoria reservada antes de reintentar
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_size
    ldr     x1, [x1]
    bl      mem_unmap_buffer

    ldr     x0, =bmp_buf_ptr
    str     xzr, [x0]
    ldr     x0, =bmp_size
    str     xzr, [x0]
    b       load_initial

// x0 = buf_ptr, x1 = &bmp_info -> x0 = 0xRRGGBB del primer pixel (BGR -> RGB)
pack_first_pixel_rgb:
    ldr     x2, [x1, #BMP_PIXEL_OFFSET]
    add     x2, x0, x2
    ldrb    w3, [x2]             // B
    ldrb    w4, [x2, #1]         // G
    ldrb    w5, [x2, #2]         // R
    lsl     w0, w5, #16
    orr     w0, w0, w4, lsl #8
    orr     w0, w0, w3
    ret

do_sepia:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      pack_first_pixel_rgb
    mov     x19, x0              // pixel original 0xRRGGBB

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      filter_sepia

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      pack_first_pixel_rgb
    mov     x1, x0               // pixel final 0xRRGGBB
    mov     x0, x19
    mov     w2, #FILTER_SEPIA
    bl      math_debug_first_pixel
    b       save_and_return

do_gray:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      pack_first_pixel_rgb
    mov     x19, x0              // pixel original 0xRRGGBB

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      filter_grayscale

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      pack_first_pixel_rgb
    mov     x1, x0               // pixel final 0xRRGGBB
    mov     x0, x19
    mov     w2, #FILTER_GRAY
    bl      math_debug_first_pixel
    b       save_and_return

do_neg:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      pack_first_pixel_rgb
    mov     x19, x0              // pixel original 0xRRGGBB

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      filter_negative

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    bl      pack_first_pixel_rgb
    mov     x1, x0               // pixel final 0xRRGGBB
    mov     x0, x19
    mov     w2, #FILTER_NEG
    bl      math_debug_first_pixel
    b       save_and_return

do_hide:
    ldr     x0, =msg_buf
    mov     x1, #MSG_BUF_SIZE
    bl      menu_read_message
    cmp     w0, #RET_EOF
    b.eq    do_exit
    cbnz    w0, menu_loop

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    ldr     x2, =msg_buf
    bl      stego_hide_message
    cmp     x0, #-1
    b.eq    hide_err_capacity
    cbnz    x0, hide_err_invalid
    b       save_and_return

hide_err_capacity:
    bl      menu_print_error_hide_capacity
    b       menu_loop

hide_err_invalid:
    bl      menu_print_error_hide_invalid
    b       menu_loop

do_extract:
    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =bmp_info
    ldr     x2, =msg_buf
    mov     x3, #EXTRACT_MAX_LEN
    bl      stego_extract_message
    cbnz    x0, extract_error

    ldr     x0, =msg_buf
    bl      menu_print_extracted
    b       menu_loop

extract_error:
    bl      menu_print_error_extract
    b       menu_loop

save_and_return:
    ldr     x0, =out_path_buf
    mov     x1, #PATH_BUF_SIZE
    ldr     x2, =path_buf
    bl      menu_read_output_path
    cmp     w0, #RET_EOF
    b.eq    do_exit
    cbnz    w0, save_and_return

    ldr     x0, =bmp_buf_ptr
    ldr     x0, [x0]
    ldr     x1, =out_path_buf
    ldr     x2, =bmp_size
    ldr     x2, [x2]
    bl      bmp_write_new_file
    cbnz    x0, save_error

    bl      menu_print_save_ok
    b       menu_loop

save_error:
    bl      menu_print_error_save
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
    b       sys_exit
