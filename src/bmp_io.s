
.global bmp_open_input
.global bmp_get_file_size
.global bmp_read_entire_file
.global bmp_load_file
.global bmp_close_file
.global bmp_write_new_file

// Constantes Linux
.equ AT_FDCWD,       -100

.equ O_RDONLY,       0
.equ O_WRONLY,       1
.equ O_CREAT,        64
.equ O_TRUNC,        512

.equ FILE_MODE,      420       // 0644 decimal

.equ SEEK_SET,       0
.equ SEEK_END,       2

// Errores Linux utilizados
.equ ERR_EINTR,      4
.equ ERR_EIO,        5
.equ ERR_EINVAL,     22

.section .text

bmp_open_input:
    // Validar ruta absoluta no nula
    cbz     x0, .open_invalid
    ldrb    w9, [x0]
    cmp     w9, #'/'
    b.ne    .open_invalid

    mov     x1, x0
    mov     x0, #AT_FDCWD
    mov     x2, #O_RDONLY
    mov     x3, #0
    b       sys_openat

.open_invalid:
    mov     x0, #-ERR_EINVAL
    ret


bmp_get_file_size:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!

    mov     x19, x0

    // Mover cursor al final
    mov     x1, #0
    mov     x2, #SEEK_END
    bl      sys_lseek

    cmp     x0, #0
    b.lt    .get_size_done

    mov     x20, x0

    // Regresar cursor al inicio
    mov     x0, x19
    mov     x1, #0
    mov     x2, #SEEK_SET
    bl      sys_lseek

    cmp     x0, #0
    b.lt    .get_size_done

    mov     x0, x20

.get_size_done:
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

bmp_read_entire_file:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!

    mov     x19, x0              // descriptor
    mov     x20, x1              // buffer
    mov     x21, x2              // tamaño total
    mov     x22, #0              // bytes leidos

.read_loop:

    // ¿Ya se leyo todo?
    cmp     x22, x21
    b.eq    .read_success

    mov     x0, x19
    add     x1, x20, x22
    sub     x2, x21, x22
    bl      sys_read

    // Error
    cmp     x0, #0
    b.lt    .read_error

    // EOF antes de completar el archivo
    cbz     x0, .read_eof

    add     x22, x22, x0
    b       .read_loop

.read_error:
    // Reintentar si fue interrumpida la syscall
    cmn     x0, #ERR_EINTR
    b.eq    .read_loop

    b       .read_done

.read_eof:
    mov     x0, #-ERR_EIO
    b       .read_done

.read_success:
    mov     x0, #0

.read_done:
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret



bmp_load_file:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!

    mov     x19, x1              // direccion puntero
    mov     x20, x2              // direccion tamaño

    // Inicializar salidas
    str     xzr, [x19]
    str     xzr, [x20]

    // Abrir archivo
    bl      bmp_open_input

    cmp     x0, #0
    b.lt    .load_done

    mov     x21, x0              // descriptor

    // Obtener tamaño
    mov     x0, x21
    bl      bmp_get_file_size

    // Validar tamaño (> 0 y <= 256 MB para evitar directorios/archivos invalidos)
    cmp     x0, #0
    b.le    .load_close_error
    mov     x9, #0x10000000
    cmp     x0, x9
    b.gt    .load_close_error

    mov     x22, x0              // tamaño

    // Reservar memoria
    mov     x0, x22
    bl      mem_map_buffer

    cbz     x0, .load_memory_error

    // Guardar puntero
    str     x0, [x19]

    // Leer archivo completo
    mov     x1, x0
    mov     x0, x21
    mov     x2, x22
    bl      bmp_read_entire_file

    cmp     x0, #0
    b.lt    .load_read_error

    // Guardar tamaño
    str     x22, [x20]

    // Cerrar archivo
    mov     x0, x21
    bl      sys_close

    cmp     x0, #0
    b.lt    .load_close_after_read_error

    mov     x0, #0
    b       .load_done

.load_read_error:
    // Liberar memoria si fallo la lectura
    ldr     x0, [x19]
    mov     x1, x22
    bl      mem_unmap_buffer

    str     xzr, [x19]
    str     xzr, [x20]

    mov     x0, x21
    bl      sys_close

    mov     x0, #-ERR_EIO
    b       .load_done

.load_memory_error:
    mov     x0, x21
    bl      sys_close

    mov     x0, #-ERR_EIO
    b       .load_done

.load_close_after_read_error:
    // El archivo se leyo, pero no se pudo cerrar.
    // Liberar el buffer para no devolver un estado ambiguo.
    ldr     x0, [x19]
    mov     x1, x22
    bl      mem_unmap_buffer

    str     xzr, [x19]
    str     xzr, [x20]

    mov     x0, #-ERR_EIO
    b       .load_done

.load_close_error:
    mov     x0, x21
    bl      sys_close

    mov     x0, #-ERR_EIO

.load_done:
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret



bmp_close_file:
    b       sys_close


bmp_write_new_file:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!

    mov     x19, x0              // buffer
    mov     x20, x1              // ruta
    mov     x21, x2              // tamaño

    // Validar parametros
    cbz     x19, .write_invalid
    cbz     x20, .write_invalid
    cbz     x21, .write_invalid
    ldrb    w9, [x20]
    cbz     w9, .write_invalid

    // Crear archivo de salida
    mov     x0, #AT_FDCWD
    mov     x1, x20
    mov     x2, #(O_WRONLY | O_CREAT | O_TRUNC)
    mov     x3, #FILE_MODE
    bl      sys_openat

    cmp     x0, #0
    b.lt    .write_done

    mov     x22, x0              // descriptor

    // Escribir todo el buffer
    mov     x20, #0              // bytes escritos

.write_loop:

    cmp     x20, x21
    b.eq    .write_success

    mov     x0, x22
    add     x1, x19, x20
    sub     x2, x21, x20
    bl      sys_write

    cmp     x0, #0
    b.lt    .write_error

    // write no debe devolver cero si aun hay datos
    cbz     x0, .write_zero

    add     x20, x20, x0
    b       .write_loop

.write_error:
    cmn     x0, #ERR_EINTR
    b.eq    .write_loop

    mov     x21, x0              // preservar error
    mov     x0, x22
    bl      sys_close
    mov     x0, x21
    b       .write_done

.write_zero:
    mov     x0, #-ERR_EIO
    mov     x21, x0
    mov     x0, x22
    bl      sys_close
    mov     x0, x21
    b       .write_done

.write_success:
    mov     x0, x22
    bl      sys_close
    b       .write_done

.write_invalid:
    mov     x0, #-ERR_EINVAL

.write_done:
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret
