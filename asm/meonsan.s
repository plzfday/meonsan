// meonsan: arm64 Mach-O. Shows the 20-20-20 notice unless the user has been idle for 5+ minutes
// or the pause file's modification time is in the future.
// Usage: meonsan [icon-path [header message [pause-file]]]. Without header and message, uses the built-in Korean text.

.section __TEXT,__text,regular,pure_instructions
.globl _main
.p2align 2
_main:
    stp     x29, x30, [sp, #-224]!     // [sp+64] CFNumber value, [sp+80..224) struct stat
    mov     x29, sp
    stp     x19, x20, [sp, #16]
    stp     x21, x22, [sp, #32]
    str     x23, [sp, #48]
    ldr     x21, [x1, #8]               // argv[1]; NULL when absent since argv is NULL-terminated
    adrp    x20, l_header@PAGE
    add     x20, x20, l_header@PAGEOFF
    adrp    x23, l_message@PAGE
    add     x23, x23, l_message@PAGEOFF
    cmp     w0, #4
    b.lt    Largs_done
    ldp     x20, x23, [x1, #16]         // argv[2], argv[3]
    cmp     w0, #5
    b.lt    Largs_done
    ldr     x0, [x1, #32]               // argv[4]: pause file
    add     x1, sp, #80
    bl      _stat
    cbnz    w0, Largs_done              // no pause file
    mov     x0, #0
    bl      _time
    ldr     x8, [sp, #128]              // st_mtimespec.tv_sec (offset 48 in struct stat)
    cmp     x8, x0
    b.gt    Ldone                       // paused until a future time
Largs_done:

    adrp    x0, l_iohid@PAGE
    add     x0, x0, l_iohid@PAGEOFF
    bl      _IOServiceMatching
    mov     x1, x0
    mov     w0, #0
    bl      _IOServiceGetMatchingService
    mov     w19, w0
    cbz     w19, Lshow

    adrp    x1, l_idle_key@PAGE
    add     x1, x1, l_idle_key@PAGEOFF
    bl      Lcfstr
    mov     x1, x0
    mov     w0, w19
    mov     x2, #0
    mov     w3, #0
    bl      _IORegistryEntryCreateCFProperty
    cbz     x0, Lshow

    str     xzr, [sp, #64]
    mov     x1, #4                      // kCFNumberSInt64Type
    add     x2, sp, #64
    bl      _CFNumberGetValue
    ldr     x8, [sp, #64]
    movz    x9, #0xB800                 // 300 s in ns = 0x45_D964_B800
    movk    x9, #0xD964, lsl #16
    movk    x9, #0x45, lsl #32
    cmp     x8, x9
    b.ge    Ldone

Lshow:
    mov     x22, #0
    cbz     x21, Lno_icon
    mov     x1, x21
    bl      Lcfstr
    mov     x1, x0
    mov     x0, #0
    mov     x2, #0                      // kCFURLPOSIXPathStyle
    mov     w3, #0
    bl      _CFURLCreateWithFileSystemPath
    mov     x22, x0
Lno_icon:
    mov     x1, x20
    bl      Lcfstr
    mov     x19, x0
    mov     x1, x23
    bl      Lcfstr
    mov     x5, x0
    mov     x4, x19
    fmov    d0, #20.0
    mov     x0, #1                      // kCFUserNotificationNoteAlertLevel
    mov     x1, x22
    mov     x2, #0
    mov     x3, #0
    mov     x6, #0
    bl      _CFUserNotificationDisplayNotice

Ldone:
    mov     w0, #0
    ldr     x23, [sp, #48]
    ldp     x21, x22, [sp, #32]
    ldp     x19, x20, [sp, #16]
    ldp     x29, x30, [sp], #224
    ret

// x1 = C string -> x0 = CFStringRef (UTF-8). Tail call, keeps caller's frame.
Lcfstr:
    mov     x0, #0
    movz    w2, #0x0100                 // kCFStringEncodingUTF8 = 0x08000100
    movk    w2, #0x0800, lsl #16
    b       _CFStringCreateWithCString

.section __TEXT,__cstring,cstring_literals
l_iohid:    .asciz "IOHIDSystem"
l_idle_key: .asciz "HIDIdleTime"
l_header:   .asciz "먼 산 볼 시간"
l_message:  .asciz "20초 동안 6m 이상 떨어진 곳을 바라보세요.\n이 창은 20초 뒤에 저절로 닫힙니다."

.subsections_via_symbols
