/* Count 00..99 on the 7-segment display; SW0 held = count faster. */
#include "kit.h"

int main(void) {
    uart_puts("\nSHAKTI on VSDSquadron FM: 7-segment counter\n");
    for (uint32_t n = 0;; n = (n == 99u) ? 0u : n + 1u) {
        seg_show(n, (buttons() & SW0) ? 50u : 250u);
    }
}
