/* FM-kit profile: the boot ROM at 0x1000 jumps to 0x80000000, and the whole
 * program (code, constants, data, bss, stack) lives in 8 KiB of RAM that the
 * FPGA bitstream pre-loads. */
OUTPUT_ARCH(riscv)
ENTRY(_start)
MEMORY {
    RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 8K
}
SECTIONS {
    .text : {
        KEEP(*(.text.init))
        *(.text .text.*)
        . = ALIGN(4);
    } > RAM
    .rodata : {
        *(.rodata .rodata.* .srodata .srodata.*)
        . = ALIGN(4);
    } > RAM
    .data : {
        . = ALIGN(4);
        __global_pointer$ = . + 0x800;
        *(.sdata .sdata.* .data .data.*)
        . = ALIGN(4);
    } > RAM
    .bss : {
        . = ALIGN(4); _sbss = .;
        *(.sbss .sbss.* .bss .bss.*) *(COMMON)
        . = ALIGN(4); _ebss = .;
    } > RAM
    _stack_top = ORIGIN(RAM) + LENGTH(RAM);
    ASSERT(_ebss <= _stack_top - 1024, "Program too large: keep at least 1 KiB of the 8 KiB RAM for the stack")
    /DISCARD/ : { *(.comment) *(.eh_frame*) *(.riscv.attributes) }
}
