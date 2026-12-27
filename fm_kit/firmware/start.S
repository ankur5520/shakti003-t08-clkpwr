/* Startup for the FM-kit profile. The bitstream pre-loads code and .data into
 * RAM, so only the stack, gp and .bss need setting up here. */
    .section .text.init
    .globl _start
    .type _start, @function
    .option norvc
_start:
    la sp, _stack_top
    .option push
    .option norelax
    la gp, __global_pointer$
    .option pop
    la t1, _sbss
    la t2, _ebss
1:  bgeu t1, t2, 2f
    sw zero, 0(t1)
    addi t1, t1, 4
    j 1b
2:  call main
3:  j 3b
    .size _start, .-_start
