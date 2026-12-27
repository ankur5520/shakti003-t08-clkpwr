/* Blink the four user LEDs in a binary count and print the count. */
#include "kit.h"

int main(void) {
    uart_puts("\nSHAKTI on VSDSquadron FM: blink\n");
    for (uint32_t n = 0;; ++n) {
        leds_write(n);
        uart_puts("count = ");
        uart_putdec(n);
        uart_puts("\n");
        delay_ms(500);
    }
}
