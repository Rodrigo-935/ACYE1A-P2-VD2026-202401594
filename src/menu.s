.global menu_read_abs_path
.global menu_show_and_select
.global menu_read_message
.global menu_read_output_path
.global menu_print_extracted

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

nl: .ascii "\n"

.section .bss
.align 4
opcion_buf:   .skip 16

.section .text

// x0 = buf, x1 = max_len
menu_read_abs_path:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x0
    mov     x20, x1

    mov     x0, #1
    ldr     x1, =prompt_ruta
    ldr     x2, =len_ruta
    mov     x8, #64
    svc     #0

    mov     x0, #0
    mov     x1, x19
    sub     x2, x20, #1
    mov     x8, #63
    svc     #0

    mov     x0, x19
    bl      reemplazar_nl_por_null

    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

// retorna opcion (1..6) en w0
menu_show_and_select:
    stp     x29, x30, [sp, #-16]!
.ask_loop:
    mov     x0, #1
    ldr     x1, =menu
    ldr     x2, =len_menu
    mov     x8, #64
    svc     #0

    mov     x0, #0
    ldr     x1, =opcion_buf
    mov     x2, #15
    mov     x8, #63
    svc     #0

    cmp     x0, #1
    b.lt    .opt_bad

    ldr     x1, =opcion_buf
    ldrb    w2, [x1]
    cmp     w2, #'1'
    b.lt    .opt_bad
    cmp     w2, #'6'
    b.gt    .opt_bad

    sub     w0, w2, #'0'
    ldp     x29, x30, [sp], #16
    ret

.opt_bad:
    mov     x0, #1
    ldr     x1, =msg_invalido
    ldr     x2, =len_invalida
    mov     x8, #64
    svc     #0
    b       .ask_loop

// x0 = buf, x1 = max_len
menu_read_message:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x0
    mov     x20, x1

    mov     x0, #1
    ldr     x1, =prompt_mensaje
    ldr     x2, =len_mensaje
    mov     x8, #64
    svc     #0

    mov     x0, #0
    mov     x1, x19
    sub     x2, x20, #1
    mov     x8, #63
    svc     #0

    mov     x0, x19
    bl      reemplazar_nl_por_null

    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

// x0 = out_path_buf
menu_read_output_path:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x0

    mov     x0, #1
    ldr     x1, =prompt_salida
    ldr     x2, =len_salida
    mov     x8, #64
    svc     #0

    mov     x0, #0
    mov     x1, x19
    mov     x2, #511
    mov     x8, #63
    svc     #0

    mov     x0, x19
    bl      reemplazar_nl_por_null

    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

// x0 = buf con cadena terminada en '\0'
menu_print_extracted:
    stp     x29, x30, [sp, #-16]!
    stp     x19, x20, [sp, #-16]!
    mov     x19, x0

    mov     x0, #1
    ldr     x1, =msg_extraido_hdr
    ldr     x2, =len_extraido_hdr
    mov     x8, #64
    svc     #0

    // calcular longitud de x19
    mov     x20, #0
.len_loop:
    ldrb    w1, [x19, x20]
    cbz     w1, .len_done
    add     x20, x20, #1
    b       .len_loop
.len_done:
    mov     x0, #1
    mov     x1, x19
    mov     x2, x20
    mov     x8, #64
    svc     #0

    mov     x0, #1
    ldr     x1, =nl
    mov     x2, #1
    mov     x8, #64
    svc     #0

    ldp     x19, x20, [sp], #16
    ldp     x29, x30, [sp], #16
    ret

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