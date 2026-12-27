/* Default application: exercises every kit peripheral.
 *  - LEDs show a binary counter, also shown on the 7-segment display
 *  - push buttons: SW0..SW2 select red/green/blue, SW3 resets the counter
 *  - toggle 0 ON: short beep on every count
 *  - toggle 1 ON: servo sweeps between two positions
 *  - UART (PMOD pin 1, 115200): status line every count
 */
#include "kit.h"

int main(void) {
    uart_puts("\n=== SHAKTI E-class on VSDSquadron FM ===\n");
    uint32_t count = 0;
    for (;;) {
        uint32_t b = buttons(), t = toggles();
        if (b & SW3) count = 0;
        leds_write(count);
        rgb_set(b & SW0, b & SW1, b & SW2);

        uart_puts("count=");   uart_putdec(count);
        uart_puts(" buttons="); uart_puthex(b);
        uart_puts(" toggles="); uart_puthex(t);
        uart_puts("\n");

        if (t & 1u) buzzer_tone(2000, 30);
        if (t & 2u) {
            uint32_t pulse = (count & 1u) ? 2000u : 1000u;
            for (int i = 0; i < 10; ++i) servo_frame(pulse);   /* 200 ms */
            seg_show(count, 200);
        } else {
            seg_show(count, 400);
        }
        count = (count == 99u) ? 0u : count + 1u;
    }
}
