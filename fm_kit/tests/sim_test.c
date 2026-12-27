/* Self-checking program for `make sim APP=tests/sim_test.c` (testbench: tb_kit.v). */
#include "kit.h"

static const char text[] = "Kit";
static volatile uint32_t va = 1234, vb = 56;   /* .data: pre-loaded by the bitstream */
static uint32_t zero_word;                     /* .bss: cleared by start.S          */
static char bytes[8];

static uint32_t fails;
static void check(const char *what, uint32_t got, uint32_t want) {
    uart_puts(what); uart_puts(" = "); uart_puthex(got);
    if (got != want) { uart_puts("  FAIL, want "); uart_puthex(want); ++fails; }
    uart_puts("\n");
}

int main(void) {
    uart_puts("sim_test start\n");
    check("bss", zero_word, 0);
    check("data", va, 1234);
    check("rd8", rd8(&text[1]), 'i');
    check("mul (libgcc)", va * vb, 69104);
    check("div (libgcc)", va / vb, 22);
    volatile char *vb8 = bytes;                                /* real sb at offsets 0..7 */
    for (int i = 0; i < 8; ++i) vb8[i] = (char)(i + 1);
    check("byte stores", *(volatile uint32_t *)&bytes[4], 0x08070605);
    check("byte stores (low word)", *(volatile uint32_t *)&bytes[0], 0x04030201);
    volatile uint16_t *vh = (volatile uint16_t *)bytes;        /* sh at offset 2 */
    vh[1] = 0xbeef;
    check("halfword store", *(volatile uint32_t *)&bytes[0], 0xbeef0201);

    uint32_t t0 = ticks(); delay_ticks(100); uint32_t t1 = ticks();
    check("timer advanced >= 100", (t1 - t0) >= 100u, 1);

    check("KIT_IN", KIT_IN, 0x25);            /* testbench drives SW0, SW2, TOG1 */
    check("buttons", buttons(), SW0 | SW2);
    check("toggles", toggles(), 2);

    leds_write(LED0 | LED2);
    led_on(BUZZER);
    check("KIT_OUT", KIT_OUT, LED0 | LED2 | BUZZER);
    KIT_SEG = SEG_DIG1 | seg_pattern(3);
    check("KIT_SEG", KIT_SEG, SEG_DIG1 | 0x4f);
    gpio_output(PMOD2 | PMOD3);
    gpio_write(PMOD2, 1);
    check("GPIO_OE", GPIO_OE, PMOD2 | PMOD3);
    check("GPIO_IN", gpio_read(), 0xd5);      /* own outputs + testbench levels */
    rgb_set(1, 0, 1);

    uart_puts(fails ? "RESULT FAIL\n" : "RESULT PASS\n");
    for (;;) { }
}
