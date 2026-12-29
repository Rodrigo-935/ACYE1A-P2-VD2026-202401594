.global stego_hide_message
.global stego_extract_message

// ------------------------------------------------------------
// Estructura bmp_info
// ------------------------------------------------------------

.equ BMP_WIDTH,        16
.equ BMP_ABS_HEIGHT,   32
.equ BMP_PIXEL_OFFSET, 40
.equ BMP_STRIDE,       48

.equ STEGO_MAX_CHARS, 100


.section .text

// ============================================================
// stego_hide_message
//
// Oculta un mensaje utilizando LSB.
//
// Entradas:
//   x0 = dirección del buffer BMP
//   x1 = dirección de bmp_info
//   x2 = dirección del mensaje terminado en 0x00
//
// Retorno:
//    0 = éxito
//   -1 = capacidad insuficiente
//   -2 = mensaje inválido o supera 100 caracteres
//
// Cada carácter ocupa 8 bytes de color.
// Los bits se almacenan del bit 0 al bit 7.
// Se incluye el terminador 0x00.
//
// Se ignora el padding de cada fila BMP.
// ============================================================

stego_hide_message:
    stp     x29, x30, [sp, #-96]!
    mov     x29, sp
    stp     x19, x20, [sp, #16]
    stp     x21, x22, [sp, #32]
    stp     x23, x24, [sp, #48]
    stp     x25, x26, [sp, #64]
    stp     x27, x28, [sp, #80]

    // Guardar argumentos.
    mov     x19, x0              // Buffer BMP
    mov     x20, x1              // bmp_info
    mov     x21, x2              // Mensaje

    cbz     x19, .hide_invalid
    cbz     x20, .hide_invalid
    cbz     x21, .hide_invalid

    // Obtener dimensiones y metadatos.
    ldr     x22, [x20, #BMP_WIDTH]
    ldr     x23, [x20, #BMP_ABS_HEIGHT]
    ldr     x24, [x20, #BMP_STRIDE]
    ldr     x25, [x20, #BMP_PIXEL_OFFSET]

    cbz     x22, .hide_invalid
    cbz     x23, .hide_invalid
    cbz     x24, .hide_invalid

    // Bytes de color por fila = ancho * 3.
    mov     x9, #3
    mul     x26, x22, x9

    // Capacidad = ancho * alto * 3.
    mul     x27, x26, x23

    // --------------------------------------------------------
    // Calcular longitud del mensaje.
    // Máximo permitido: 100 caracteres.
    // --------------------------------------------------------

    mov     x28, #0

.hide_length_loop:
    ldrb    w9, [x21, x28]

    // Encontró el terminador (permite hasta STEGO_MAX_CHARS exactos).
    cbz     w9, .hide_length_done

    cmp     x28, #STEGO_MAX_CHARS
    b.hs    .hide_invalid

    add     x28, x28, #1
    b       .hide_length_loop

.hide_length_done:

    // Total de bits = (longitud + 1) * 8.
    // El +1 corresponde al terminador.
    add     x10, x28, #1
    lsl     x10, x10, #3

    // Verificar capacidad.
    cmp     x10, x27
    b.hi    .hide_capacity_error

    // Guardar total de bits.
    mov     x27, x10

    // --------------------------------------------------------
    // Recorrer todos los bits del mensaje.
    // --------------------------------------------------------

    mov     x28, #0              // Índice del bit actual

.hide_bit_loop:
    cmp     x28, x27
    b.hs    .hide_success

    // Índice del carácter = bit_index / 8.
    lsr     x10, x28, #3

    // Posición del bit dentro del carácter = bit_index % 8.
    and     x11, x28, #7

    // Obtener carácter.
    // Si es el terminador, el valor será 0.
    cmp     x10, #STEGO_MAX_CHARS
    b.hs    .hide_zero_character

    ldrb    w12, [x21, x10]
    b       .hide_get_bit

.hide_zero_character:
    mov     w12, #0

.hide_get_bit:
    // Obtener el bit correspondiente.
    lsr     w12, w12, w11
    and     w12, w12, #1

    // --------------------------------------------------------
    // Convertir índice lógico a posición física.
    //
    // fila = índice / (ancho * 3)
    // columna = índice % (ancho * 3)
    //
    // Dirección =
    // buffer + offset + fila*stride + columna
    //
    // Así se omite el padding BMP.
    // --------------------------------------------------------

    udiv    x13, x28, x26
    msub    x14, x13, x26, x28

    madd    x15, x13, x24, x25
    add     x15, x15, x14
    add     x15, x19, x15

    // Leer byte de color.
    ldrb    w16, [x15]

    // Limpiar bit menos significativo.
    and     w16, w16, #0xFE

    // Insertar el bit del mensaje.
    orr     w16, w16, w12

    // Guardar byte modificado.
    strb    w16, [x15]

    add     x28, x28, #1
    b       .hide_bit_loop


.hide_success:
    mov     x0, #0
    b       .hide_finish

.hide_capacity_error:
    mov     x0, #-1
    b       .hide_finish

.hide_invalid:
    mov     x0, #-2

.hide_finish:
    ldp     x27, x28, [sp, #80]
    ldp     x25, x26, [sp, #64]
    ldp     x23, x24, [sp, #48]
    ldp     x21, x22, [sp, #32]
    ldp     x19, x20, [sp, #16]
    ldp     x29, x30, [sp], #96
    ret



// ============================================================
// stego_extract_message
//
// Extrae un mensaje oculto mediante LSB.
//
// Entradas:
//   x0 = dirección del buffer BMP
//   x1 = dirección de bmp_info
//   x2 = dirección del buffer destino
//   x3 = máximo de caracteres permitidos (1..100)
//
// Retorno:
//    0 = extracción exitosa
//   -1 = no se encontró terminador o capacidad insuficiente
//   -2 = argumentos inválidos
//
// El destino debe tener espacio para max_chars + 1 bytes.
// ============================================================

stego_extract_message:
    stp     x29, x30, [sp, #-96]!
    mov     x29, sp
    stp     x19, x20, [sp, #16]
    stp     x21, x22, [sp, #32]
    stp     x23, x24, [sp, #48]
    stp     x25, x26, [sp, #64]
    stp     x27, x28, [sp, #80]

    // Guardar argumentos.
    mov     x19, x0              // Buffer BMP
    mov     x20, x1              // bmp_info
    mov     x21, x2              // Destino
    mov     x22, x3              // Máximo de caracteres

    cbz     x19, .extract_invalid
    cbz     x20, .extract_invalid
    cbz     x21, .extract_invalid

    // Validar límite.
    cmp     x22, #1
    b.lo    .extract_invalid

    cmp     x22, #STEGO_MAX_CHARS
    b.hi    .extract_invalid

    // Obtener metadatos.
    // Guardar stride en x20 (bmp_info ya no se necesita) para no
    // sobrescribirlo con bit_index (x25).
    ldr     x23, [x20, #BMP_WIDTH]
    ldr     x24, [x20, #BMP_ABS_HEIGHT]
    ldr     x26, [x20, #BMP_PIXEL_OFFSET]
    ldr     x20, [x20, #BMP_STRIDE]

    cbz     x23, .extract_invalid
    cbz     x24, .extract_invalid
    cbz     x20, .extract_invalid

    // Bytes de color por fila = ancho * 3.
    mov     x9, #3
    mul     x27, x23, x9

    // Capacidad total en bytes de color.
    mul     x28, x27, x24

    // Índice del carácter actual.
    mov     x23, #0

.extract_character_loop:
    // Acumulador del carácter.
    mov     x24, #0

    // Índice del bit actual.
    mov     x25, #0

.extract_bit_loop:
    // Índice lógico del byte de color.
    // logical_index = character_index * 8 + bit_index
    lsl     x9, x23, #3
    add     x9, x9, x25

    // Comprobar que el byte lógico exista.
    cmp     x9, x28
    b.hs    .extract_error

    // fila = índice / (ancho * 3)
    // columna = índice % (ancho * 3)
    udiv    x10, x9, x27
    msub    x11, x10, x27, x9

    // Dirección física del byte, saltando padding.
    madd    x12, x10, x20, x26
    add     x12, x12, x11
    add     x12, x19, x12

    // Leer LSB.
    ldrb    w13, [x12]
    and     w13, w13, #1

    // Colocar el bit en su posición.
    lsl     w13, w13, w25
    orr     w24, w24, w13

    add     x25, x25, #1
    cmp     x25, #8
    b.lo    .extract_bit_loop

    // --------------------------------------------------------
    // Se reconstruyó un carácter completo.
    // --------------------------------------------------------

    // Si es 0x00, terminó el mensaje.
    cbz     w24, .extract_success

    // Si ya se alcanzó el máximo, hay error.
    cmp     x23, x22
    b.hs    .extract_error

    // Guardar carácter en destino.
    strb    w24, [x21, x23]

    add     x23, x23, #1
    b       .extract_character_loop


.extract_success:
    // Agregar terminador NUL al buffer destino.
    strb    wzr, [x21, x23]

    mov     x0, #0
    b       .extract_finish

.extract_error:
    // Dejar destino como cadena vacía.
    strb    wzr, [x21]

    mov     x0, #-1
    b       .extract_finish

.extract_invalid:
    mov     x0, #-2

.extract_finish:
    ldp     x27, x28, [sp, #80]
    ldp     x25, x26, [sp, #64]
    ldp     x23, x24, [sp, #48]
    ldp     x21, x22, [sp, #32]
    ldp     x19, x20, [sp, #16]
    ldp     x29, x30, [sp], #96
    ret
