#include <stdint.h>
#define REG32(a) (*(volatile uint32_t *)(a))
#define GPIO_DIR  REG32(0x00040100UL)
#define GPIO_DATA REG32(0x00040108UL)
#define UART_DATA REG32(0x00011304UL)
#define UART_STAT REG32(0x0001130cUL)
#define GREEN (1u<<7)
#define BLUE (1u<<8)
#define RED (1u<<14)
static void putchar_poll(uint32_t ch) {
    while (UART_STAT & 2u) { }
    UART_DATA=ch;
}
static void delay(void) {
    for (volatile uint32_t n=100000;n;n--) __asm__ volatile("nop");
}
int main(void) {
    GPIO_DIR=GREEN|BLUE|RED;
    putchar_poll(83u);
    putchar_poll(72u);
    putchar_poll(65u);
    putchar_poll(75u);
    putchar_poll(84u);
    putchar_poll(73u);
    putchar_poll(32u);
    putchar_poll(76u);
    putchar_poll(69u);
    putchar_poll(68u);
    putchar_poll(32u);
    putchar_poll(100u);
    putchar_poll(101u);
    putchar_poll(109u);
    putchar_poll(111u);
    putchar_poll(13u);
    putchar_poll(10u);
    for(;;) {
        GPIO_DATA=GREEN; delay();
        GPIO_DATA=BLUE; delay();
        GPIO_DATA=RED; delay();
        GPIO_DATA=GREEN|BLUE|RED; delay();
        GPIO_DATA=0; delay();
    }
}
