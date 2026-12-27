OUTPUT_ARCH(riscv)
ENTRY(_start)
MEMORY {
    ROM (rx)  : ORIGIN = 0x00001000, LENGTH = 4K
    RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 4K
}
SECTIONS {
    .text : { KEEP(*(.text.init)) *(.text .text.*) *(.rodata .rodata.* .srodata .srodata.*) . = ALIGN(4); } > ROM
    .data : {
        . = ALIGN(4); _sdata = .;
        __global_pointer$ = . + 0x800;
        *(.sdata .sdata.* .data .data.*)
        . = ALIGN(4); _edata = .;
    } > RAM AT> ROM
    _sidata = LOADADDR(.data);
    .bss (NOLOAD) : {
        . = ALIGN(4); _sbss = .;
        *(.sbss .sbss.* .bss .bss.*) *(COMMON)
        . = ALIGN(4); _ebss = .;
    } > RAM
    _stack_top = ORIGIN(RAM) + LENGTH(RAM);
    ASSERT(_ebss <= _stack_top - 512, "Reserve at least 512 bytes for the stack")
    /DISCARD/ : { *(.comment) *(.eh_frame*) }
}
