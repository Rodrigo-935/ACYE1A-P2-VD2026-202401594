.global math_debug_first_pixel

.section .rodata

msg_title:
    .ascii "\n========== MATEMATICA DEL PRIMER PIXEL ==========\n"
.equ LEN_TITLE, . - msg_title

msg_original:
    .ascii "RGB original: R="
.equ LEN_ORIGINAL, . - msg_original

msg_g:
    .ascii " G="
.equ LEN_G, . - msg_g

msg_b:
    .ascii " B="
.equ LEN_B, . - msg_b

msg_sepia:
    .ascii "\n--- FILTRO SEPIA ---\n"
.equ LEN_SEPIA, . - msg_sepia

msg_gray:
    .ascii "\n--- ESCALA DE GRISES ---\n"
.equ LEN_GRAY, . - msg_gray

msg_negative:
    .ascii "\n--- FILTRO NEGATIVO ---\n"
.equ LEN_NEGATIVE, . - msg_negative

msg_r_formula:
    .ascii "\nR' = (402*R + 787*G + 194*B + 512) >> 10\n"
    .ascii "   = ("
.equ LEN_R_FORMULA, . - msg_r_formula

msg_g_formula:
    .ascii "\nG' = (357*R + 702*G + 172*B + 512) >> 10\n"
    .ascii "   = ("
.equ LEN_G_FORMULA, . - msg_g_formula

msg_b_formula:
    .ascii "\nB' = (279*R + 547*G + 134*B + 512) >> 10\n"
    .ascii "   = ("
.equ LEN_B_FORMULA, . - msg_b_formula

msg_plus:
    .ascii " + "
.equ LEN_PLUS, . - msg_plus

msg_round:
    .ascii " + 512) >> 10 = "
.equ LEN_ROUND, . - msg_round

msg_clamp:
    .ascii " (clamp -> 255)"
.equ LEN_CLAMP, . - msg_clamp

msg_gray_formula:
    .ascii "\nGris = (306*R + 601*G + 117*B + 512) >> 10\n"
    .ascii "     = ("
.equ LEN_GRAY_FORMULA, . - msg_gray_formula

msg_negative_formula:
    .ascii "\nR' = 255 - R = "
.equ LEN_NEG_R, . - msg_negative_formula

msg_negative_g:
    .ascii "\nG' = 255 - G = "
.equ LEN_NEG_G, . - msg_negative_g

msg_negative_b:
    .ascii "\nB' = 255 - B = "
.equ LEN_NEG_B, . - msg_negative_b

msg_result:
    .ascii "\nRGB final: R="
.equ LEN_RESULT, . - msg_result

msg_end:
    .ascii "\n================================================\n"
.equ LEN_END, . - msg_end

.section .text

// ------------------------------------------------------------
// MACROS PARA IMPRIMIR
// ------------------------------------------------------------

.macro PRINT_STR label, length
    adrp    x0, \label
    add     x0, x0, :lo12:\label
    mov     x1, #\length
    bl      debug_print_text
.endm

.macro PRINT_NUM reg
    mov     w0, \reg
    bl      debug_print_u32
.endm


// ------------------------------------------------------------
// math_debug_first_pixel
//
// Entradas:
//   x0 = pixel original empaquetado: 0xRRGGBB
//   x1 = pixel final empaquetado:    0xRRGGBB
//   w2 = tipo de filtro:
//        1 = sepia
//        2 = escala de grises
//        3 = negativo
//
// Salida:
//   Imprime los cálculos del primer píxel.
//
// No modifica la imagen.
// ------------------------------------------------------------

math_debug_first_pixel:
    stp     x29, x30, [sp, #-96]!
    mov     x29, sp
    stp     x19, x20, [sp, #16]
    stp     x21, x22, [sp, #32]
    stp     x23, x24, [sp, #48]
    stp     x25, x26, [sp, #64]
    stp     x27, x28, [sp, #80]

    // Guardar valores originales y finales.
    mov     x19, x0
    mov     x20, x1
    mov     w21, w2

    // Extraer RGB original.
    ubfx    w22, w19, #16, #8      // R
    ubfx    w23, w19, #8, #8       // G
    and     w24, w19, #0xFF        // B

    // Extraer RGB final.
    ubfx    w25, w20, #16, #8      // R final
    ubfx    w26, w20, #8, #8       // G final
    and     w27, w20, #0xFF        // B final

    PRINT_STR msg_title, LEN_TITLE

    // Mostrar RGB original.
    PRINT_STR msg_original, LEN_ORIGINAL
    PRINT_NUM w22
    PRINT_STR msg_g, LEN_G
    PRINT_NUM w23
    PRINT_STR msg_b, LEN_B
    PRINT_NUM w24

    // Seleccionar filtro.
    cmp     w21, #1
    b.eq    .debug_sepia

    cmp     w21, #2
    b.eq    .debug_gray

    cmp     w21, #3
    b.eq    .debug_negative

    b       .debug_finish


// ------------------------------------------------------------
// SEPIA
// ------------------------------------------------------------

.debug_sepia:
    PRINT_STR msg_sepia, LEN_SEPIA

    // R' = (402R + 787G + 194B + 512) >> 10
    PRINT_STR msg_r_formula, LEN_R_FORMULA

    mov     w0, #402
    mul     w28, w22, w0           // 402 * R
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #787
    mul     w28, w23, w0           // 787 * G
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #194
    mul     w28, w24, w0           // 194 * B
    PRINT_NUM w28

    PRINT_STR msg_round, LEN_ROUND

    // Calcular el valor completo.
    mov     w0, #402
    mul     w9, w22, w0

    mov     w0, #787
    madd    w9, w23, w0, w9

    mov     w0, #194
    madd    w9, w24, w0, w9

    add     w9, w9, #512
    lsr     w28, w9, #10

    PRINT_NUM w28
    cmp     w28, #255
    b.ls    .sepia_r_ok
    PRINT_STR msg_clamp, LEN_CLAMP
.sepia_r_ok:

    // G' = (357R + 702G + 172B + 512) >> 10
    PRINT_STR msg_g_formula, LEN_G_FORMULA

    mov     w0, #357
    mul     w28, w22, w0
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #702
    mul     w28, w23, w0
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #172
    mul     w28, w24, w0
    PRINT_NUM w28

    PRINT_STR msg_round, LEN_ROUND

    mov     w0, #357
    mul     w9, w22, w0

    mov     w0, #702
    madd    w9, w23, w0, w9

    mov     w0, #172
    madd    w9, w24, w0, w9

    add     w9, w9, #512
    lsr     w28, w9, #10

    PRINT_NUM w28
    cmp     w28, #255
    b.ls    .sepia_g_ok
    PRINT_STR msg_clamp, LEN_CLAMP
.sepia_g_ok:

    // B' = (279R + 547G + 134B + 512) >> 10
    PRINT_STR msg_b_formula, LEN_B_FORMULA

    mov     w0, #279
    mul     w28, w22, w0
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #547
    mul     w28, w23, w0
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #134
    mul     w28, w24, w0
    PRINT_NUM w28

    PRINT_STR msg_round, LEN_ROUND

    mov     w0, #279
    mul     w9, w22, w0

    mov     w0, #547
    madd    w9, w23, w0, w9

    mov     w0, #134
    madd    w9, w24, w0, w9

    add     w9, w9, #512
    lsr     w28, w9, #10

    PRINT_NUM w28
    cmp     w28, #255
    b.ls    .sepia_b_ok
    PRINT_STR msg_clamp, LEN_CLAMP
.sepia_b_ok:

    b       .debug_show_result


// ------------------------------------------------------------
// ESCALA DE GRISES
// ------------------------------------------------------------

.debug_gray:
    PRINT_STR msg_gray, LEN_GRAY
    PRINT_STR msg_gray_formula, LEN_GRAY_FORMULA

    mov     w0, #306
    mul     w28, w22, w0
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #601
    mul     w28, w23, w0
    PRINT_NUM w28

    PRINT_STR msg_plus, LEN_PLUS
    mov     w0, #117
    mul     w28, w24, w0
    PRINT_NUM w28

    PRINT_STR msg_round, LEN_ROUND

    mov     w0, #306
    mul     w9, w22, w0

    mov     w0, #601
    madd    w9, w23, w0, w9

    mov     w0, #117
    madd    w9, w24, w0, w9

    add     w9, w9, #512
    lsr     w9, w9, #10

    PRINT_NUM w9

    b       .debug_show_result


// ------------------------------------------------------------
// NEGATIVO
// ------------------------------------------------------------

.debug_negative:
    PRINT_STR msg_negative, LEN_NEGATIVE

    PRINT_STR msg_negative_formula, LEN_NEG_R
    mov     w0, #255
    sub     w9, w0, w22
    PRINT_NUM w9

    PRINT_STR msg_negative_g, LEN_NEG_G
    mov     w0, #255
    sub     w9, w0, w23
    PRINT_NUM w9

    PRINT_STR msg_negative_b, LEN_NEG_B
    mov     w0, #255
    sub     w9, w0, w24
    PRINT_NUM w9

    b       .debug_show_result


// ------------------------------------------------------------
// MOSTRAR RGB FINAL
// ------------------------------------------------------------

.debug_show_result:
    PRINT_STR msg_result, LEN_RESULT

    PRINT_NUM w25
    PRINT_STR msg_g, LEN_G
    PRINT_NUM w26
    PRINT_STR msg_b, LEN_B
    PRINT_NUM w27

.debug_finish:
    PRINT_STR msg_end, LEN_END

    ldp     x27, x28, [sp, #80]
    ldp     x25, x26, [sp, #64]
    ldp     x23, x24, [sp, #48]
    ldp     x21, x22, [sp, #32]
    ldp     x19, x20, [sp, #16]
    ldp     x29, x30, [sp], #96
    ret


// ------------------------------------------------------------
// debug_print_text
//
// x0 = dirección del texto
// x1 = longitud
// ------------------------------------------------------------

debug_print_text:
    mov     x2, x1
    mov     x1, x0
    mov     x0, #1
    b       sys_write


// ------------------------------------------------------------
// debug_print_u32
//
// x0 = número sin signo
// Imprime el número en decimal.
// ------------------------------------------------------------

debug_print_u32:
    stp     x29, x30, [sp, #-48]!
    mov     x29, sp
    str     x19, [sp, #16]
    str     x20, [sp, #24]

    mov     x19, x0
    add     x20, sp, #44         // final del buffer
    mov     w9, #0               // contador

    // Caso especial: número cero.
    cbnz    x19, .number_loop

    sub     x20, x20, #1
    mov     w10, #'0'
    strb    w10, [x20]
    mov     w9, #1
    b       .number_write

.number_loop:
    mov     x10, #10
    udiv    x11, x19, x10
    msub    x12, x11, x10, x19  // residuo = n - cociente*10

    add     w12, w12, #'0'
    sub     x20, x20, #1
    strb    w12, [x20]

    add     w9, w9, #1
    mov     x19, x11

    cbnz    x19, .number_loop

.number_write:
    mov     x0, #1
    mov     x1, x20
    mov     x2, x9
    bl      sys_write

    ldr     x19, [sp, #16]
    ldr     x20, [sp, #24]
    ldp     x29, x30, [sp], #48
    ret
