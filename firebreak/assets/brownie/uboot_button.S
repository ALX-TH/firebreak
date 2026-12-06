/* Brownie's button hook, on stock U-Boot's get_bootmode (payload 0x1bdc of the 8349 U-Boot).
 *
 * Assembled at the payload's own offsets. get_bootmode's first instruction, the stp it begins with, gives
 * way to a branch to the hook; the hook is planted at 0x151b8, in the zero padding the linker left before
 * the exception vectors, which it aligns to 2048 bytes. root-a.json holds both as two of its changes.
 *
 * Volume up is SoC pin 40, KPROW0, and reads 0 while it is held. Probes read the first stage leaving the
 * key pins two ways in two boots: once GPIO inputs with their pulls on, and once with the pull off, the
 * input disabled and pins 40 and 42 outputs; in the first, pin 40 was switched to another function. So
 * the hook sets the pin itself before it reads, with five registers of the GPIO block at 0x10005000, each
 * read, some bits cleared and some set, only pin 40's own, and waits for the pull to bring the pin up.
 * What each register means is read from stock U-Boot's own pinctrl, which sets them for inputs and
 * outputs: in the direction register 1 is output and 0 input; 0x470 enables the input; 0x870 turns the
 * pull on; and 0x910 chooses down when its bit is set and up when clear.
 *
 * Boot mode 8 is the one in which stock boots slot B's recovery configuration: boot_partition becomes
 * boot_b, loadcfg takes the -recovery configuration, and bootargs gets root=/dev/ram0 rw. So the hook
 * answers 8 and writes nothing to any volume. The pin is read once, at the first of stock's five
 * questions, and the answer is kept in a byte after the code.
 *
 *    llvm-mc -triple=aarch64 -filetype=obj -o hook.o uboot_button.S
 *    llvm-objcopy -O binary --only-section=.text hook.o hook.bin
 */
    .equ STOCK, 0x1bdc
    .equ HOOK, 0x151b8

    .text
    .org STOCK
    b       button_hook
get_bootmode:
    .org HOOK
    .balign 4
button_hook:
    adr     x1, state
    ldrb    w2, [x1]
    cbnz    w2, decided
    adr     x3, settings
    mov     w4, #5
set:
    ldr     w5, [x3], #4 // the offset
    movz    x6, #0x5000
    movk    x6, #0x1000, lsl #16 // 0x10005000: the GPIO block
    add     x5, x5, x6
    ldr     w7, [x5]
    ldr     w8, [x3], #4 // the bits to clear
    bic     w7, w7, w8
    ldr     w8, [x3], #4 // the bits to set
    orr     w7, w7, w8
    str     w7, [x5]
    subs    w4, w4, #1
    b.ne    set
    movz    w4, #0x80, lsl #16 // eight million turns of the loop below: ten-odd milliseconds
wait:
    subs    w4, w4, #1
    b.ne    wait
    movz    x0, #0x5010
    movk    x0, #0x1000, lsl #16 // 0x10005010: data in, pins 32 to 63
    ldr     w0, [x0]
    movz    w2, #8
    tbz     w0, #8, latch // pin 40
    movz    w2, #1
latch:
    strb    w2, [x1]
decided:
    cmp     w2, #8
    b.eq    held
    stp     x29, x30, [sp, #-0x30]! // what the entry held
    b       get_bootmode
held:
    movz    w0, #8
    ret
state:
    .byte   0
    .balign 4
settings: // offset, bits to clear, bits to set
    .word   0x220, 0x7, 0 // mode: GPIO
    .word   0x150, 0x100, 0 // direction: input
    .word   0x470, 0, 0x1000 // the input enabled
    .word   0x870, 0, 0x100 // the pull on
    .word   0x910, 0x100, 0 // and up
