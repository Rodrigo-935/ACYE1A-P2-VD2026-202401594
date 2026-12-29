
.global filter_sepia
.global filter_grayscale
.global filter_negative

// ======================================================
// METADATOS BMP
// Deben coincidir con bmp_validate.s
// ======================================================

.equ BMP_WIDTH,          16
.equ BMP_ABS_HEIGHT,     32
.equ BMP_PIXEL_OFFSET,   40
.equ BMP_STRIDE,         48

.section .text

// ======================================================
// filter_sepia
//
// Entrada:
//   x0 = puntero al BMP en memoria
//   x1 = puntero a bmp_info
//
// Salida:
//   x0 = 0
//
// Matriz sepia, factor 1024:
//
// R' = (402R + 787G + 194B + 512) >> 10
// G' = (357R + 702G + 172B + 512) >> 10
// B' = (279R + 547G + 134B + 512) >> 10
//
// Saturacion: [0,255]
// ======================================================

filter_sepia:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    stp     x27, x28, [sp, #-16]!

    mov     x19, x0              // Buffer BMP
    mov     x20, x1              // Metadata

    // Obtener metadatos
    ldr     x22, [x20, #BMP_WIDTH]
    ldr     x23, [x20, #BMP_ABS_HEIGHT]
    ldr     x24, [x20, #BMP_STRIDE]
    ldr     x21, [x20, #BMP_PIXEL_OFFSET]

    // Direccion inicial de los pixeles
    add     x21, x19, x21

    mov     x25, #0              // Fila

.sepia_row:

    cmp     x25, x23
    b.ge    .sepia_done

    // Inicio de la fila:
    // pixel_start + row * stride
    madd    x27, x25, x24, x21

    mov     x26, #0              // Columna

.sepia_pixel:

    cmp     x26, x22
    b.ge    .sepia_next_row

    // Direccion del pixel:
    // row_start + column * 3
    mov     x9, #3
    madd    x28, x26, x9, x27

    // Leer BGR originales
    ldrb    w12, [x28]           // B
    ldrb    w13, [x28, #1]       // G
    ldrb    w14, [x28, #2]       // R

    // --------------------------------------------------
    // Calcular R'
    // (402R + 787G + 194B + 512) >> 10
    // --------------------------------------------------

    mov     w15, #402
    mul     w16, w14, w15

    mov     w15, #787
    madd    w16, w13, w15, w16

    mov     w15, #194
    madd    w16, w12, w15, w16

    add     w16, w16, #512
    lsr     w16, w16, #10

    // Saturar R'
    cmp     w16, #255
    mov     w15, #255
    csel    w16, w15, w16, hi

    strb    w16, [x28, #2]

    // --------------------------------------------------
    // Calcular G'
    // (357R + 702G + 172B + 512) >> 10
    // --------------------------------------------------

    mov     w15, #357
    mul     w17, w14, w15

    mov     w15, #702
    madd    w17, w13, w15, w17

    mov     w15, #172
    madd    w17, w12, w15, w17

    add     w17, w17, #512
    lsr     w17, w17, #10

    // Saturar G'
    cmp     w17, #255
    mov     w15, #255
    csel    w17, w15, w17, hi

    strb    w17, [x28, #1]

    // --------------------------------------------------
    // Calcular B'
    // (279R + 547G + 134B + 512) >> 10
    // --------------------------------------------------

    mov     w15, #279
    mul     w16, w14, w15

    mov     w15, #547
    madd    w16, w13, w15, w16

    mov     w15, #134
    madd    w16, w12, w15, w16

    add     w16, w16, #512
    lsr     w16, w16, #10

    // Saturar B'
    cmp     w16, #255
    mov     w15, #255
    csel    w16, w15, w16, hi

    strb    w16, [x28]

    add     x26, x26, #1
    b       .sepia_pixel

.sepia_next_row:
    add     x25, x25, #1
    b       .sepia_row

.sepia_done:
    mov     x0, #0

    ldp     x27, x28, [sp], #16
    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret


// ======================================================
// filter_grayscale
//
// Entrada:
//   x0 = puntero al BMP en memoria
//   x1 = puntero a bmp_info
//
// Salida:
//   x0 = 0
//
// Gray = (306R + 601G + 117B + 512) >> 10
//
// El mismo resultado se guarda en B, G y R.
// ======================================================

filter_grayscale:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    stp     x27, x28, [sp, #-16]!

    mov     x19, x0
    mov     x20, x1

    ldr     x22, [x20, #BMP_WIDTH]
    ldr     x23, [x20, #BMP_ABS_HEIGHT]
    ldr     x24, [x20, #BMP_STRIDE]
    ldr     x21, [x20, #BMP_PIXEL_OFFSET]

    add     x21, x19, x21

    mov     x25, #0

.gray_row:

    cmp     x25, x23
    b.ge    .gray_done

    madd    x27, x25, x24, x21

    mov     x26, #0

.gray_pixel:

    cmp     x26, x22
    b.ge    .gray_next_row

    mov     x9, #3
    madd    x28, x26, x9, x27

    // Leer BGR originales
    ldrb    w12, [x28]           // B
    ldrb    w13, [x28, #1]       // G
    ldrb    w14, [x28, #2]       // R

    // Gray = 306R + 601G + 117B

    mov     w15, #306
    mul     w16, w14, w15

    mov     w15, #601
    madd    w16, w13, w15, w16

    mov     w15, #117
    madd    w16, w12, w15, w16

    add     w16, w16, #512
    lsr     w16, w16, #10

    // Saturar a 255 por seguridad
    cmp     w16, #255
    mov     w15, #255
    csel    w16, w15, w16, hi

    // Escribir el mismo valor en BGR
    strb    w16, [x28]
    strb    w16, [x28, #1]
    strb    w16, [x28, #2]

    add     x26, x26, #1
    b       .gray_pixel

.gray_next_row:
    add     x25, x25, #1
    b       .gray_row

.gray_done:
    mov     x0, #0

    ldp     x27, x28, [sp], #16
    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret


// ======================================================
// filter_negative
//
// Entrada:
//   x0 = puntero al BMP en memoria
//   x1 = puntero a bmp_info
//
// Salida:
//   x0 = 0
//
// Negativo:
//   B' = 255 - B
//   G' = 255 - G
//   R' = 255 - R
//
// Equivalente a EOR con 0xFF.
// ======================================================

filter_negative:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    stp     x27, x28, [sp, #-16]!

    mov     x19, x0
    mov     x20, x1

    ldr     x22, [x20, #BMP_WIDTH]
    ldr     x23, [x20, #BMP_ABS_HEIGHT]
    ldr     x24, [x20, #BMP_STRIDE]
    ldr     x21, [x20, #BMP_PIXEL_OFFSET]

    add     x21, x19, x21

    mov     x25, #0

.negative_row:

    cmp     x25, x23
    b.ge    .negative_done

    madd    x27, x25, x24, x21

    mov     x26, #0

.negative_pixel:

    cmp     x26, x22
    b.ge    .negative_next_row

    mov     x9, #3
    madd    x28, x26, x9, x27

    // Leer BGR
    ldrb    w12, [x28]
    ldrb    w13, [x28, #1]
    ldrb    w14, [x28, #2]

    // Aplicar EOR 0xFF
    eor     w12, w12, #0xFF
    eor     w13, w13, #0xFF
    eor     w14, w14, #0xFF

    // Guardar BGR modificados
    strb    w12, [x28]
    strb    w13, [x28, #1]
    strb    w14, [x28, #2]

    add     x26, x26, #1
    b       .negative_pixel

.negative_next_row:
    add     x25, x25, #1
    b       .negative_row

.negative_done:
    mov     x0, #0

    ldp     x27, x28, [sp], #16
    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret
