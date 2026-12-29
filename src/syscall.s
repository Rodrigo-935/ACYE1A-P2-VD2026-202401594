.global sys_read
.global sys_write
.global sys_openat
.global sys_close
.global sys_mmap
.global sys_munmap
.global sys_exit
.global sys_lseek
.global mem_map_buffer
.global mem_unmap_buffer

// Números de syscall para Linux AArch64 (ARM64)
.equ NR_OPENAT,   56
.equ NR_CLOSE,    57
.equ NR_LSEEK,    62
.equ NR_READ,     63
.equ NR_WRITE,    64
.equ NR_MUNMAP,   215
.equ NR_MMAP,     222
.equ NR_EXIT,     93

// Constantes útiles para mmap
.equ PROT_READ,       0x1
.equ PROT_WRITE,      0x2
.equ MAP_PRIVATE,     0x02
.equ MAP_ANONYMOUS,   0x20

.section .text

// x0 = fd, x1 = buf, x2 = count -> x0 = bytes leídos (o negativo en error)
sys_read:
    mov     x8, #NR_READ
    svc     #0
    ret

// x0 = fd, x1 = buf, x2 = count -> x0 = bytes escritos (o negativo en error)
sys_write:
    mov     x8, #NR_WRITE
    svc     #0
    ret


// x0 = fd, x1 = offset, x2 = whence -> x0 = nuevo offset (o negativo en error)
sys_lseek:
    mov     x8, #NR_LSEEK
    svc     #0
    ret

// x0 = dirfd, x1 = pathname, x2 = flags, x3 = mode -> x0 = fd (o negativo)
sys_openat:
    mov     x8, #NR_OPENAT
    svc     #0
    ret

// x0 = fd -> x0 = 0 (o negativo)
sys_close:
    mov     x8, #NR_CLOSE
    svc     #0
    ret

// x0 = addr, x1 = len, x2 = prot, x3 = flags, x4 = fd, x5 = offset -> x0 = ptr
sys_mmap:
    mov     x8, #NR_MMAP
    svc     #0
    ret

// x0 = addr, x1 = len -> x0 = 0 (o negativo en error)
sys_munmap:
    mov     x8, #NR_MUNMAP
    svc     #0
    ret

// Helper para reservar búfer anónimo en RAM
mem_map_buffer:
    stp     x29, x30, [sp, #-16]!
    cbz     x0, .map_fail

    mov     x1, x0                          // length
    mov     x0, #0                          // addr = NULL
    mov     x2, #(PROT_READ | PROT_WRITE)   // prot
    mov     x3, #(MAP_PRIVATE | MAP_ANONYMOUS)
    mov     x4, #-1                         // fd = -1
    mov     x5, #0                          // offset = 0
    bl      sys_mmap

    cmp     x0, #-4096
    b.hi    .map_fail

    ldp     x29, x30, [sp], #16
    ret

.map_fail:
    mov     x0, #0
    ldp     x29, x30, [sp], #16
    ret

mem_unmap_buffer:
    stp     x29, x30, [sp, #-16]!
    cbz     x0, .unmap_done
    cbz     x1, .unmap_done
    bl      sys_munmap
.unmap_done:
    ldp     x29, x30, [sp], #16
    ret

sys_exit:
    mov     x8, #NR_EXIT
    svc     #0
