/* Each push button lights its LED; SW0/SW1/SW2 also pick red/green/blue.
 * Toggle 0 ON makes SW3 beep the buzzer. */
#include "kit.h"

int main(void) {
    uart_puts("\nSHAKTI on VSDSquadron FM: buttons\n");
    uint32_t last = 0xffffffffu;
    for (;;) {
        uint32_t b = buttons();
        leds_write(b);
        rgb_set(b & SW0, b & SW1, b & SW2);
        if ((b & SW3) && (toggles() & 1u)) buzzer_tone(1000, 100);
        uint32_t now = KIT_IN;
        if (now != last) {
            uart_puts("KIT_IN = ");
            uart_puthex(now);
            uart_puts("\n");
            last = now;
        }
    }
}
