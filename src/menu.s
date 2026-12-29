.global menu_read_abs_path
.global menu_show_and_select
.global menu_read_message
.global menu_read_output_path
.global menu_print_extracted
.global menu_print_error_load
.global menu_print_error_validate
.global menu_print_error_save
.global menu_print_save_ok
.global menu_print_error_extract
.global menu_print_error_hide_capacity
.global menu_print_error_hide_invalid

.equ ERR_EINTR,     4
.equ OPT_EXIT,      6
.equ RET_OK,        0
.equ RET_ERR,      -1
.equ RET_EOF,      -2

.section .data
menu:
    .ascii "\n==== MENU PRINCIPAL ====\n"
    .ascii "1. Aplicar filtro sepia\n"
    .ascii "2. Aplicar escala de grises\n"
    .ascii "3. Aplicar negativo fotografico\n"
    .ascii "4. Ocultar mensaje en la imagen\n"
    .ascii "5. Extraer mensaje de la imagen\n"
    .ascii "6. Salir\n"
    .ascii "Seleccione una opcion: "
len_menu = . - menu

msg_invalido:
    .ascii "Opcion invalida\n"
len_invalida = . - msg_invalido

prompt_ruta:
    .ascii "Ingrese la ruta absoluta del BMP: "
len_ruta = . - prompt_ruta

prompt_salida:
    .ascii "Ingrese la ruta de salida del BMP: "
len_salida = . - prompt_salida

prompt_mensaje:
    .ascii "Ingrese el mensaje a ocultar (max 100 chars): "
len_mensaje = . - prompt_mensaje

msg_extraido_hdr:
    .ascii "Mensaje extraido: "
len_extraido_hdr = . - msg_extraido_hdr

msg_err_rel_path:
    .ascii "Error: debe ingresar una ruta absoluta (inicia con /).\n"
len_err_rel_path = . - msg_err_rel_path

msg_err_empty:
    .ascii "Error: entrada vacia o error de lectura.\n"
len_err_empty = . - msg_err_empty

msg_err_same_path:
    .ascii "Error: la ruta de salida no puede ser igual a la de entrada.\n"
len_err_same_path = . - msg_err_same_path

msg_err_load:
    .ascii "Error: no se pudo abrir o leer el archivo BMP.\n"
len_err_load = . - msg_err_load

msg_err_validate:
    .ascii "Error: el archivo no es un BMP valido de 24 bits sin compresion.\n"
len_err_validate = . - msg_err_validate

msg_err_save:
    .ascii "Error: no se pudo guardar el archivo de salida.\n"
len_err_save = . - msg_err_save

msg_ok_save:
    .ascii "Archivo guardado correctamente.\n"
len_ok_save = . - msg_ok_save

msg_err_extract:
    .ascii "Error: la imagen no contiene un mensaje valido (limite 100 chars).\n"
len_err_extract = . - msg_err_extract

msg_err_hide_capacity:
    .ascii "Error: la imagen es demasiado pequena para ocultar ese mensaje.\n"
len_err_hide_capacity = . - msg_err_hide_capacity

msg_err_hide_invalid:
    .ascii "Error: mensaje invalido o supera el maximo de 100 caracteres.\n"
len_err_hide_invalid = . - msg_err_hide_invalid

nl: .ascii "\n"

.section .bss
.align 4
opcion_buf:   .skip 16

.section .text

// Helper interno: x0 = ptr, x1 = len -> escribe a stdout
print_bytes:
    mov     x2, x1
    mov     x1, x0
    mov     x0, #1
    b       sys_write

// Helper interno: x0 = buf, x1 = max_len
// Lee exactamente una linea (byte a byte hasta '\n' o max_len-1).
// Funciona igual en terminal interactiva y entrada redirigida/pipe.
// Garantiza '\0' y reemplaza \r/\n por '\0'.
// Retorna: x0 > 0 bytes leidos, 0 en EOF sin datos, negativo en error.
read_line_into_buf:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    mov     x19, x0                 // buf
    sub     x20, x1, #1             // max bytes a leer (espacio para '\0')
    mov     x21, #0                 // count

    // Garantizar cadena vacia si hay EOF o error
    strb    wzr, [x19]

    cmp     x1, #2
    b.lt    .rl_bad_len

.rl_loop:
    cmp     x21, x20
    b.hs    .rl_finish_line

.rl_retry:
    mov     x0, #0
    add     x1, x19, x21
    mov     x2, #1
    bl      sys_read

    cmp     x0, #0
    b.lt    .rl_err
    cbz     x0, .rl_eof

    ldrb    w9, [x19, x21]
    add     x21, x21, #1
    cmp     w9, #0x0A
    b.ne    .rl_loop

.rl_finish_line:
    strb    wzr, [x19, x21]
    mov     x0, x19
    bl      reemplazar_nl_por_null
    mov     x0, x21
    b       .rl_done

.rl_eof:
    cbnz    x21, .rl_finish_line
    mov     x0, #0
    b       .rl_done

.rl_err:
    cmn     x0, #ERR_EINTR
    b.eq    .rl_retry
    b       .rl_done

.rl_bad_len:
    mov     x0, #RET_ERR

.rl_done:
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

// Helper interno: x0 = str1, x1 = str2 -> w0 = 1 si son iguales, 0 si no
str_equals:
.seq_loop:
    ldrb    w2, [x0], #1
    ldrb    w3, [x1], #1
    cmp     w2, w3
    b.ne    .seq_no
    cbz     w2, .seq_yes
    b       .seq_loop
.seq_no:
    mov     w0, #0
    ret
.seq_yes:
    mov     w0, #1
    ret

// x0 = buf, x1 = max_len
// Retorna w0 = 0 si ruta absoluta valida, -1 si invalida, -2 en EOF
menu_read_abs_path:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x0
    mov     x20, x1

    ldr     x0, =prompt_ruta
    ldr     x1, =len_ruta
    bl      print_bytes

    mov     x0, x19
    mov     x1, x20
    bl      read_line_into_buf

    cbz     x0, .rap_eof
    cmp     x0, #0
    b.lt    .rap_empty

    ldrb    w1, [x19]
    cbz     w1, .rap_empty
    cmp     w1, #'/'
    b.ne    .rap_not_abs

    mov     w0, #RET_OK
    b       .rap_done

.rap_not_abs:
    ldr     x0, =msg_err_rel_path
    ldr     x1, =len_err_rel_path
    bl      print_bytes
    mov     w0, #RET_ERR
    b       .rap_done

.rap_empty:
    ldr     x0, =msg_err_empty
    ldr     x1, =len_err_empty
    bl      print_bytes
    mov     w0, #RET_ERR
    b       .rap_done

.rap_eof:
    mov     w0, #RET_EOF

.rap_done:
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

// Retorna opcion (1..6) en w0; devuelve OPT_EXIT (6) si stdin llega a EOF
menu_show_and_select:
    stp     x29, x30, [sp, #-16]!
.ask_loop:
    ldr     x0, =menu
    ldr     x1, =len_menu
    bl      print_bytes

    ldr     x0, =opcion_buf
    mov     x1, #16
    bl      read_line_into_buf

    // EOF -> salir limpiamente en vez de ciclar infinito
    cbz     x0, .opt_eof
    cmp     x0, #0
    b.lt    .opt_bad

    ldr     x1, =opcion_buf
    ldrb    w2, [x1]
    cmp     w2, #'1'
    b.lt    .opt_bad
    cmp     w2, #'6'
    b.gt    .opt_bad

    // Exigir un solo digito (tras reemplazar \r/\n por '\0')
    ldrb    w3, [x1, #1]
    cbnz    w3, .opt_bad

    sub     w0, w2, #'0'
    ldp     x29, x30, [sp], #16
    ret

.opt_eof:
    mov     w0, #OPT_EXIT
    ldp     x29, x30, [sp], #16
    ret

.opt_bad:
    ldr     x0, =msg_invalido
    ldr     x1, =len_invalida
    bl      print_bytes
    b       .ask_loop

// x0 = buf, x1 = max_len
// Retorna w0 = 0 si leyo bien, -1 en error, -2 en EOF
menu_read_message:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x0
    mov     x20, x1

    ldr     x0, =prompt_mensaje
    ldr     x1, =len_mensaje
    bl      print_bytes

    mov     x0, x19
    mov     x1, x20
    bl      read_line_into_buf

    cbz     x0, .rm_eof
    cmp     x0, #0
    b.lt    .rm_err

    mov     w0, #RET_OK
    b       .rm_done

.rm_err:
    ldr     x0, =msg_err_empty
    ldr     x1, =len_err_empty
    bl      print_bytes
    mov     w0, #RET_ERR
    b       .rm_done

.rm_eof:
    mov     w0, #RET_EOF

.rm_done:
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

// x0 = out_path_buf, x1 = max_len, x2 = in_path_buf
// Retorna w0 = 0 si es valida y distinta a la entrada, -1 si invalida, -2 en EOF
menu_read_output_path:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    stp     x21, x22, [sp, #-16]!
    mov     x19, x0
    mov     x20, x1
    mov     x21, x2

    ldr     x0, =prompt_salida
    ldr     x1, =len_salida
    bl      print_bytes

    mov     x0, x19
    mov     x1, x20
    bl      read_line_into_buf

    cbz     x0, .rop_eof
    cmp     x0, #0
    b.lt    .rop_empty

    ldrb    w1, [x19]
    cbz     w1, .rop_empty

    // No permitir sobrescribir el archivo de entrada
    cbz     x21, .rop_ok
    mov     x0, x19
    mov     x1, x21
    bl      str_equals
    cbnz    w0, .rop_same

.rop_ok:
    mov     w0, #RET_OK
    b       .rop_done

.rop_same:
    ldr     x0, =msg_err_same_path
    ldr     x1, =len_err_same_path
    bl      print_bytes
    mov     w0, #RET_ERR
    b       .rop_done

.rop_empty:
    ldr     x0, =msg_err_empty
    ldr     x1, =len_err_empty
    bl      print_bytes
    mov     w0, #RET_ERR
    b       .rop_done

.rop_eof:
    mov     w0, #RET_EOF

.rop_done:
    ldp     x21, x22, [sp], #16
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

// x0 = buf con cadena terminada en '\0'
menu_print_extracted:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x0
    cbz     x19, .pe_done

    ldr     x0, =msg_extraido_hdr
    ldr     x1, =len_extraido_hdr
    bl      print_bytes

    // calcular longitud de x19
    mov     x20, #0
.len_loop:
    ldrb    w1, [x19, x20]
    cbz     w1, .len_done
    add     x20, x20, #1
    b       .len_loop
.len_done:
    mov     x0, x19
    mov     x1, x20
    bl      print_bytes

    ldr     x0, =nl
    mov     x1, #1
    bl      print_bytes

.pe_done:
    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

menu_print_error_load:
    ldr     x0, =msg_err_load
    ldr     x1, =len_err_load
    b       print_bytes

menu_print_error_validate:
    ldr     x0, =msg_err_validate
    ldr     x1, =len_err_validate
    b       print_bytes

menu_print_error_save:
    ldr     x0, =msg_err_save
    ldr     x1, =len_err_save
    b       print_bytes

menu_print_save_ok:
    ldr     x0, =msg_ok_save
    ldr     x1, =len_ok_save
    b       print_bytes

menu_print_error_extract:
    ldr     x0, =msg_err_extract
    ldr     x1, =len_err_extract
    b       print_bytes

menu_print_error_hide_capacity:
    ldr     x0, =msg_err_hide_capacity
    ldr     x1, =len_err_hide_capacity
    b       print_bytes

menu_print_error_hide_invalid:
    ldr     x0, =msg_err_hide_invalid
    ldr     x1, =len_err_hide_invalid
    b       print_bytes

// x0 = puntero a cadena
reemplazar_nl_por_null:
.loop_nl:
    ldrb    w1, [x0]
    cbz     w1, .fin_nl
    cmp     w1, #0x0A
    b.eq    .poner_null
    cmp     w1, #0x0D
    b.eq    .poner_null
    add     x0, x0, #1
    b       .loop_nl
.poner_null:
    strb    wzr, [x0]
.fin_nl:
    ret
