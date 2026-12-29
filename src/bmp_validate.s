
.global bmp_validate

// ======================================================
// ESTRUCTURA DE METADATOS BMP
// ======================================================

.equ BMP_BUFFER_PTR,       0
.equ BMP_FILE_SIZE,        8
.equ BMP_WIDTH,            16
.equ BMP_HEIGHT,           24
.equ BMP_ABS_HEIGHT,       32
.equ BMP_PIXEL_OFFSET,     40
.equ BMP_STRIDE,           48
.equ BMP_PIXEL_DATA_SIZE,  56
.equ BMP_ORIENTATION,     64
.equ BMP_BPP,              72
.equ BMP_COMPRESSION,      76
.equ BMP_INFO_SIZE,        80

// ======================================================
// POSICIONES DE LOS CAMPOS EN LA CABECERA BMP
// ======================================================

.equ BMP_SIGNATURE,        0
.equ BMP_DECLARED_SIZE,    2
.equ BMP_DATA_OFFSET,      10
.equ BMP_DIB_SIZE,         14
.equ BMP_HEADER_WIDTH,     18
.equ BMP_HEADER_HEIGHT,    22
.equ BMP_PLANES,           26
.equ BMP_HEADER_BPP,       28
.equ BMP_HEADER_COMPRESSION, 30

.equ BMP_MIN_HEADER_SIZE,  54
.equ BMP_SIGNATURE_VALUE,  0x4D42

// ======================================================
// CODIGOS DE ERROR
// ======================================================

.equ BMP_ERR_ARGUMENT,     -1
.equ BMP_ERR_SIZE,         -2
.equ BMP_ERR_SIGNATURE,    -3
.equ BMP_ERR_HEADER,       -4
.equ BMP_ERR_PLANES,       -5
.equ BMP_ERR_BPP,          -6
.equ BMP_ERR_COMPRESSION,  -7
.equ BMP_ERR_DIMENSIONS,   -8
.equ BMP_ERR_OFFSET,       -9
.equ BMP_ERR_PIXEL_DATA,   -10

.section .text

// ======================================================
// bmp_validate
//
// Entrada:
//   x0 = puntero al archivo BMP en memoria
//   x1 = tamaño real del archivo
//   x2 = puntero a estructura de metadatos
//
// Salida:
//   x0 = 0 si el BMP es valido
//   x0 = codigo negativo si no es valido
//
// No modifica el archivo original.
// ======================================================

bmp_validate:

    // Guardar registros utilizados
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    stp     x23, x24, [sp, #-16]!
    stp     x25, x26, [sp, #-16]!
    stp     x27, x28, [sp, #-16]!

    mov     x19, x0              // Buffer BMP
    mov     x20, x1              // Tamaño real
    mov     x21, x2              // Estructura metadata

    // --------------------------------------------------
    // 1. Validar argumentos
    // --------------------------------------------------

    cbz     x19, .invalid_argument
    cbz     x21, .invalid_argument

    // --------------------------------------------------
    // 2. Comprobar tamaño minimo
    // --------------------------------------------------

    cmp     x20, #BMP_MIN_HEADER_SIZE
    b.lo    .invalid_size

    // --------------------------------------------------
    // 3. Comprobar firma BM
    //
    // Los bytes "BM" se interpretan como 0x4D42
    // en little-endian.
    // --------------------------------------------------

    ldrh    w9, [x19, #BMP_SIGNATURE]
    mov     w10, #BMP_SIGNATURE_VALUE

    cmp     w9, w10
    b.ne    .invalid_signature

    // --------------------------------------------------
    // 4. Obtener tamaño de cabecera DIB
    // --------------------------------------------------

    ldr     w28, [x19, #BMP_DIB_SIZE]

    // BITMAPINFOHEADER requiere al menos 40 bytes.
    // No se aceptan cabeceras DIB menores.
    cmp     w28, #40
    b.lo    .invalid_header

    // Comprobar que la cabecera DIB completa
    // este dentro del archivo.
    add     x9, x28, #14

    cmp     x9, x20
    b.hi    .invalid_header

    // --------------------------------------------------
    // 5. Obtener y validar offset de pixeles
    // --------------------------------------------------

    ldr     w25, [x19, #BMP_DATA_OFFSET]
    uxtw    x25, w25

    // El offset no puede comenzar dentro
    // de las cabeceras.
    cmp     x25, x9
    b.lo    .invalid_offset

    // El offset tampoco puede superar el archivo.
    cmp     x25, x20
    b.hi    .invalid_offset

    // --------------------------------------------------
    // 6. Validar numero de planos
    // --------------------------------------------------

    ldrh    w9, [x19, #BMP_PLANES]

    cmp     w9, #1
    b.ne    .invalid_planes

    // --------------------------------------------------
    // 7. Validar profundidad de color
    // --------------------------------------------------

    ldrh    w9, [x19, #BMP_HEADER_BPP]

    cmp     w9, #24
    b.ne    .invalid_bpp

    // --------------------------------------------------
    // 8. Validar compresion
    // --------------------------------------------------

    ldr     w10, [x19, #BMP_HEADER_COMPRESSION]

    cbnz    w10, .invalid_compression

    // --------------------------------------------------
    // 9. Obtener ancho
    // --------------------------------------------------

    ldrsw   x22, [x19, #BMP_HEADER_WIDTH]

    // El ancho debe ser positivo.
    cmp     x22, #0
    b.le    .invalid_dimensions

    // --------------------------------------------------
    // 10. Obtener alto
    // --------------------------------------------------

    ldrsw   x23, [x19, #BMP_HEADER_HEIGHT]

    // El alto no puede ser cero.
    cbz     x23, .invalid_dimensions

    // Determinar orientacion y valor absoluto.
    //
    // Alto positivo: bottom-up
    // Alto negativo: top-down
    // --------------------------------------------------

    mov     x26, #0

    cmp     x23, #0
    b.gt    .height_positive

    mov     x26, #1
    neg     x24, x23
    b       .height_done

.height_positive:
    mov     x24, x23

.height_done:

    // --------------------------------------------------
    // 11. Calcular STRIDE
    //
    // stride = ((width * 3 + 3) / 4) * 4
    //
    // Equivalente:
    // stride = (width * 3 + 3) & ~3
    // --------------------------------------------------

    mov     x9, #3

    mul     x10, x22, x9

    add     x10, x10, #3

    bic     x27, x10, #3

    // --------------------------------------------------
    // 12. Calcular tamaño de los datos de pixeles
    //
    // pixel_data_size = stride * abs_height
    //
    // UMULH permite comprobar desbordamiento.
    // Guardar en x28 para preservar x27 (stride).
    // --------------------------------------------------

    umulh   x10, x27, x24

    // Si la parte alta no es cero,
    // la multiplicacion desbordo.
    cbnz    x10, .invalid_pixel_data

    mul     x28, x27, x24

    // --------------------------------------------------
    // 13. Comprobar que todos los pixeles
    //     caben dentro del archivo.
    //
    // pixel_offset + pixel_data_size <= file_size
    // --------------------------------------------------

    adds    x10, x25, x28

    // Desbordamiento en la suma.
    b.cs    .invalid_pixel_data

    cmp     x10, x20
    b.hi    .invalid_pixel_data

    // --------------------------------------------------
    // 14. Guardar metadatos
    // --------------------------------------------------

    str     x19, [x21, #BMP_BUFFER_PTR]
    str     x20, [x21, #BMP_FILE_SIZE]
    str     x22, [x21, #BMP_WIDTH]
    str     x23, [x21, #BMP_HEIGHT]
    str     x24, [x21, #BMP_ABS_HEIGHT]
    str     x25, [x21, #BMP_PIXEL_OFFSET]

    // Guardar stride (x27) y tamaño de datos de píxeles (x28)
    str     x27, [x21, #BMP_STRIDE]
    str     x28, [x21, #BMP_PIXEL_DATA_SIZE]

    // Guardar orientación
    str     x26, [x21, #BMP_ORIENTATION]

    // Profundidad de color
    mov     w9, #24
    str     w9, [x21, #BMP_BPP]

    // Compresión: se validó que sea cero
    str     wzr, [x21, #BMP_COMPRESSION]

    // BMP valido
    mov     x0, #0
    b       .validate_done


// ======================================================
// ERRORES DE VALIDACION
// ======================================================

.invalid_argument:
    mov     x0, #BMP_ERR_ARGUMENT
    b       .validate_done

.invalid_size:
    mov     x0, #BMP_ERR_SIZE
    b       .validate_done

.invalid_signature:
    mov     x0, #BMP_ERR_SIGNATURE
    b       .validate_done

.invalid_header:
    mov     x0, #BMP_ERR_HEADER
    b       .validate_done

.invalid_planes:
    mov     x0, #BMP_ERR_PLANES
    b       .validate_done

.invalid_bpp:
    mov     x0, #BMP_ERR_BPP
    b       .validate_done

.invalid_compression:
    mov     x0, #BMP_ERR_COMPRESSION
    b       .validate_done

.invalid_dimensions:
    mov     x0, #BMP_ERR_DIMENSIONS
    b       .validate_done

.invalid_offset:
    mov     x0, #BMP_ERR_OFFSET
    b       .validate_done

.invalid_pixel_data:
    mov     x0, #BMP_ERR_PIXEL_DATA

.validate_done:

    // Restaurar registros
    ldp     x27, x28, [sp], #16
    ldp     x25, x26, [sp], #16
    ldp     x23, x24, [sp], #16
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16

    ret
