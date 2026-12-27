/* kit.h - C driver for the SHAKTI SoC on the VSDSquadron FM kit.
 *
 * All registers are 32-bit and must be accessed with 32-bit loads/stores.
 * The CPU profile is RV32I only, and memory READS must be 32-bit words:
 * reading a char/uint8_t/uint16_t from memory (lb/lbu/lh/lhu) is not
 * supported by the bus. Byte WRITES to RAM are fine. Use rd8() below to read
 * bytes, and uint32_t for lookup tables. `make app` checks for this.
 */
#ifndef KIT_H
#define KIT_H
#include <stdint.h>

#define REG32(a) (*(volatile uint32_t *)(a))

/* ---- Register map ------------------------------------------------------ */
#define UART_DATA   REG32(0x00011304u) /* W: send low byte                    */
#define UART_STAT   REG32(0x0001130cu) /* R: bit1 = busy                      */
#define RGB_DIR     REG32(0x00040100u) /* RGB enable: bits 7/8/14 = G/B/R     */
#define RGB_DATA    REG32(0x00040108u) /* RGB value:  bits 7/8/14 = G/B/R     */
#define KIT_OUT     REG32(0x00040200u) /* bits0-3 LED0-3, bit4 buzzer, bit5 servo (1 = on/high) */
#define KIT_IN      REG32(0x00040204u) /* R: bits0-3 push SW0-3, bits4-5 toggle 0-1 (1 = pressed/on) */
#define KIT_SEG     REG32(0x00040208u) /* bits0-6 segments a-g (1 = lit), bit7 dig0 on, bit8 dig1 on */
#define GPIO_OE     REG32(0x0004020cu) /* 1 = drive pin; 0 = input with pull-up */
#define GPIO_OUT    REG32(0x00040210u) /* output levels                          */
#define GPIO_IN     REG32(0x00040214u) /* R: pin levels                          */
#define TIMER       REG32(0x00040218u) /* R: free-running cycle counter          */

#define CPU_HZ 12000000u   /* internal oscillator: nominal 12 MHz, +/-10 % */

/* RGB bits */
#define RGB_GREEN (1u << 7)
#define RGB_BLUE  (1u << 8)
#define RGB_RED   (1u << 14)

/* KIT_OUT bits */
#define LED0   (1u << 0)
#define LED1   (1u << 1)
#define LED2   (1u << 2)
#define LED3   (1u << 3)
#define BUZZER (1u << 4)
#define SERVO  (1u << 5)

/* KIT_IN bits */
#define SW0  (1u << 0)
#define SW1  (1u << 1)
#define SW2  (1u << 2)
#define SW3  (1u << 3)
#define TOG0 (1u << 4)
#define TOG1 (1u << 5)

/* GPIO bits: PMOD header pins 2..8 and the OLED I2C pins */
#define PMOD2 (1u << 0)
#define PMOD3 (1u << 1)
#define PMOD4 (1u << 2)
#define PMOD5 (1u << 3)
#define PMOD6 (1u << 4)
#define PMOD7 (1u << 5)
#define PMOD8 (1u << 6)
#define OLED_SCL (1u << 7)
#define OLED_SDA (1u << 8)

/* KIT_SEG bits */
#define SEG_DIG0 (1u << 7)
#define SEG_DIG1 (1u << 8)

/* ---- Timing ------------------------------------------------------------ */
static inline uint32_t ticks(void) { return TIMER; }
static inline void delay_ticks(uint32_t n) {
    uint32_t t0 = TIMER;
    while ((uint32_t)(TIMER - t0) < n) { }
}
static inline void delay_us(uint32_t us) { delay_ticks(us * (CPU_HZ / 1000000u)); }
static inline void delay_ms(uint32_t ms) { while (ms--) delay_ticks(CPU_HZ / 1000u); }

/* ---- Safe byte read (avoids unsupported lb/lbu) ------------------------- */
static inline uint32_t rd8(const void *p) {
    uintptr_t a = (uintptr_t)p;
    uint32_t w = *(const volatile uint32_t *)(a & ~(uintptr_t)3u);
    return (w >> ((a & 3u) << 3)) & 0xffu;
}

/* ---- UART (TX only, 115200 8N1) ---------------------------------------- */
static inline void uart_putc(uint32_t ch) {
    while (UART_STAT & 2u) { }
    UART_DATA = ch & 0xffu;
}
static inline void uart_puts(const char *s) {
    for (uint32_t c; (c = rd8(s)) != 0u; ++s) {
        if (c == '\n') uart_putc('\r');
        uart_putc(c);
    }
}
static inline void uart_putdec(uint32_t v) {
    /* Repeated subtraction: no division routine needed on RV32I. */
    static const uint32_t pow10[10] = {1000000000u, 100000000u, 10000000u, 1000000u,
                                       100000u, 10000u, 1000u, 100u, 10u, 1u};
    int started = 0;
    for (int i = 0; i < 10; ++i) {
        uint32_t d = 0;
        while (v >= pow10[i]) { v -= pow10[i]; ++d; }
        if (d || started || i == 9) { uart_putc('0' + d); started = 1; }
    }
}
static inline void uart_puthex(uint32_t v) {
    uart_puts("0x");
    for (int s = 28; s >= 0; s -= 4) {
        uint32_t n = (v >> s) & 0xfu;
        uart_putc(n < 10u ? '0' + n : 'a' + n - 10u);
    }
}

/* ---- RGB LED ------------------------------------------------------------ */
static inline void rgb_set(int r, int g, int b) {
    RGB_DIR = RGB_RED | RGB_GREEN | RGB_BLUE;
    RGB_DATA = (r ? RGB_RED : 0u) | (g ? RGB_GREEN : 0u) | (b ? RGB_BLUE : 0u);
}

/* ---- LEDs, buzzer, servo ------------------------------------------------ */
static inline void leds_write(uint32_t mask) { KIT_OUT = (KIT_OUT & ~0xfu) | (mask & 0xfu); }
static inline void led_on(uint32_t bits)  { KIT_OUT = KIT_OUT | bits; }
static inline void led_off(uint32_t bits) { KIT_OUT = KIT_OUT & ~bits; }

/* Passive buzzer: square wave of freq_hz for ms milliseconds (blocking). */
static inline void buzzer_tone(uint32_t freq_hz, uint32_t ms) {
    if (!freq_hz) { delay_ms(ms); return; }
    uint32_t half = 0, rem = CPU_HZ / 2u;
    while (rem >= freq_hz) { rem -= freq_hz; ++half; }  /* half = CPU_HZ/2/freq */
    uint32_t end = ms * (CPU_HZ / 1000u), t0 = TIMER;
    while ((uint32_t)(TIMER - t0) < end) {
        KIT_OUT = KIT_OUT ^ BUZZER;
        delay_ticks(half);
    }
    KIT_OUT = KIT_OUT & ~BUZZER;
}

/* Servo: one 20 ms frame with a high pulse of pulse_us (1000..2000 typical).
 * Call repeatedly (about 25-50 frames) to move and hold the servo. */
static inline void servo_frame(uint32_t pulse_us) {
    KIT_OUT = KIT_OUT | SERVO;
    delay_us(pulse_us);
    KIT_OUT = KIT_OUT & ~SERVO;
    delay_us(20000u - pulse_us);
}

/* ---- Switches ----------------------------------------------------------- */
static inline uint32_t buttons(void) { return KIT_IN & 0xfu; }
static inline uint32_t toggles(void) { return (KIT_IN >> 4) & 0x3u; }

/* ---- 7-segment (2 digits, multiplexed by software) ---------------------- */
static inline uint32_t seg_pattern(uint32_t hex_digit) {
    /* bit0..6 = a..g, kept as 32-bit words for word-only reads */
    static const uint32_t font[16] = {0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07,
                                      0x7f, 0x6f, 0x77, 0x7c, 0x39, 0x5e, 0x79, 0x71};
    return font[hex_digit & 0xfu];
}
/* Show a value 0..99 for ms milliseconds (dig0 = tens/left, dig1 = ones/right).
 * If the digits appear swapped on your board, swap SEG_DIG0 and SEG_DIG1. */
static inline void seg_show(uint32_t value, uint32_t ms) {
    uint32_t tens = 0;
    while (value >= 100u) value -= 100u;
    while (value >= 10u) { value -= 10u; ++tens; }
    while (ms--) {
        KIT_SEG = SEG_DIG0 | seg_pattern(tens);  delay_us(500);
        KIT_SEG = SEG_DIG1 | seg_pattern(value); delay_us(500);
    }
    KIT_SEG = 0;
}

/* ---- General-purpose pins (PMOD2..8, OLED_SCL, OLED_SDA) ---------------- */
static inline void gpio_output(uint32_t bits) { GPIO_OE = GPIO_OE | bits; }
static inline void gpio_input(uint32_t bits)  { GPIO_OE = GPIO_OE & ~bits; }
static inline void gpio_write(uint32_t bits, int level) {
    GPIO_OUT = level ? (GPIO_OUT | bits) : (GPIO_OUT & ~bits);
}
static inline uint32_t gpio_read(void) { return GPIO_IN; }

#endif
