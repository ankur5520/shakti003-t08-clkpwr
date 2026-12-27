/* oled.c - SSD1306 128x32 OLED demo for SHAKTI on the VSDSquadron FM kit.
 *
 * I2C is bit-banged on OLED_SCL (FPGA pin 36) and OLED_SDA (pin 37) as
 * open-drain: a line is pulled low by enabling its output (level 0) and
 * released by turning the output off, so the pull-ups make it high.
 * Address 0x3C and the init sequence are the same as unified_test_kit.v.
 *
 * Display (double size, 2 lines x 10 characters):
 *           line 0  SHAKTI
 *           line 1  N: count
 * Board LEDs: LED0 = OLED answered (ACK), LED3 = no ACK (check wiring).
 */
#include "kit.h"

#ifndef POWER_UP_MS
#define POWER_UP_MS 500u     /* same 0.5 s wait as unified_test_kit.v */
#endif
#define OLED_ADDR   0x3Cu    /* 7-bit address (0x78 on the wire)      */
#define I2C_HALF    30u      /* ticks per half bit: well under 100 kHz */

/* ---- Open-drain I2C ---------------------------------------------------- */
static uint32_t oe;                          /* shadow of GPIO_OE */
static void pull_low(uint32_t pin) { oe |= pin;  GPIO_OE = oe; delay_ticks(I2C_HALF); }
static void release(uint32_t pin)  { oe &= ~pin; GPIO_OE = oe; delay_ticks(I2C_HALF); }

static void i2c_start(void) {
    release(OLED_SDA); release(OLED_SCL);
    pull_low(OLED_SDA);                      /* SDA falls while SCL high */
    pull_low(OLED_SCL);
}
static void i2c_stop(void) {
    pull_low(OLED_SDA);
    release(OLED_SCL);
    release(OLED_SDA);                       /* SDA rises while SCL high */
}
/* Send one byte; returns 1 if the device acknowledged. */
static uint32_t i2c_write(uint32_t byte) {
    for (int i = 7; i >= 0; --i) {
        if ((byte >> i) & 1u) release(OLED_SDA); else pull_low(OLED_SDA);
        release(OLED_SCL);
        pull_low(OLED_SCL);
    }
    release(OLED_SDA);                       /* let the device drive ACK */
    release(OLED_SCL);
    uint32_t ack = (gpio_read() & OLED_SDA) == 0u;
    pull_low(OLED_SCL);
    return ack;
}

/* ---- SSD1306 ------------------------------------------------------------ */
static uint32_t acked = 1;

static void oled_cmd(uint32_t c) {
    i2c_start();
    acked &= i2c_write(OLED_ADDR << 1);
    i2c_write(0x00);                         /* control byte: command */
    i2c_write(c);
    i2c_stop();
}

/* 128x32, charge pump on, page addressing, display on (unified_test_kit.v) */
static const uint32_t init_cmds[] = {
    0xAE, 0xD5, 0x80, 0xA8, 0x1F, 0xD3, 0x00, 0x40, 0x8D, 0x14, 0x20, 0x02, 0xA1,
    0xC8, 0xDA, 0x02, 0x81, 0x8F, 0xD9, 0xF1, 0xDB, 0x40, 0xA4, 0xA6, 0x2E, 0xAF
};

static void oled_goto(uint32_t page, uint32_t col) {
    oled_cmd(0xB0 | (page & 3u));
    oled_cmd(0x00 | (col & 0x0Fu));
    oled_cmd(0x10 | (col >> 4));
}

static void oled_clear(void) {
    for (uint32_t page = 0; page < 4u; ++page) {
        oled_goto(page, 0);
        i2c_start();
        i2c_write(OLED_ADDR << 1);
        i2c_write(0x40);                     /* control byte: data */
        for (int x = 0; x < 128; ++x) i2c_write(0x00);
        i2c_stop();
    }
}

static void oled_init(void) {
    gpio_write(OLED_SCL | OLED_SDA, 0);     /* outputs only ever drive low */
    release(OLED_SDA); release(OLED_SCL);
    delay_ms(POWER_UP_MS);
    for (uint32_t i = 0; i < sizeof init_cmds / sizeof init_cmds[0]; ++i)
        oled_cmd(init_cmds[i]);
    oled_clear();
}

/* ---- 5x7 font, ASCII 32..90 (lower case is shown as upper case) -------- */
/* Read with rd8(): this CPU cannot do byte loads directly. */
static const uint8_t font[] = {
    0x00,0x00,0x00,0x00,0x00, 0x00,0x00,0x5F,0x00,0x00, 0x00,0x07,0x00,0x07,0x00, /*   ! " */
    0x14,0x7F,0x14,0x7F,0x14, 0x24,0x2A,0x7F,0x2A,0x12, 0x23,0x13,0x08,0x64,0x62, /* # $ % */
    0x36,0x49,0x56,0x20,0x50, 0x00,0x05,0x03,0x00,0x00, 0x00,0x1C,0x22,0x41,0x00, /* & ' ( */
    0x00,0x41,0x22,0x1C,0x00, 0x2A,0x1C,0x7F,0x1C,0x2A, 0x08,0x08,0x3E,0x08,0x08, /* ) * + */
    0x00,0x50,0x30,0x00,0x00, 0x08,0x08,0x08,0x08,0x08, 0x00,0x60,0x60,0x00,0x00, /* , - . */
    0x20,0x10,0x08,0x04,0x02, 0x3E,0x51,0x49,0x45,0x3E, 0x00,0x42,0x7F,0x40,0x00, /* / 0 1 */
    0x42,0x61,0x51,0x49,0x46, 0x21,0x41,0x45,0x4B,0x31, 0x18,0x14,0x12,0x7F,0x10, /* 2 3 4 */
    0x27,0x45,0x45,0x45,0x39, 0x3C,0x4A,0x49,0x49,0x30, 0x01,0x71,0x09,0x05,0x03, /* 5 6 7 */
    0x36,0x49,0x49,0x49,0x36, 0x06,0x49,0x49,0x29,0x1E, 0x00,0x36,0x36,0x00,0x00, /* 8 9 : */
    0x00,0x56,0x36,0x00,0x00, 0x08,0x14,0x22,0x41,0x00, 0x14,0x14,0x14,0x14,0x14, /* ; < = */
    0x00,0x41,0x22,0x14,0x08, 0x02,0x01,0x51,0x09,0x06, 0x32,0x49,0x79,0x41,0x3E, /* > ? @ */
    0x7E,0x11,0x11,0x11,0x7E, 0x7F,0x49,0x49,0x49,0x36, 0x3E,0x41,0x41,0x41,0x22, /* A B C */
    0x7F,0x41,0x41,0x22,0x1C, 0x7F,0x49,0x49,0x49,0x41, 0x7F,0x09,0x09,0x09,0x01, /* D E F */
    0x3E,0x41,0x49,0x49,0x7A, 0x7F,0x08,0x08,0x08,0x7F, 0x00,0x41,0x7F,0x41,0x00, /* G H I */
    0x20,0x40,0x41,0x3F,0x01, 0x7F,0x08,0x14,0x22,0x41, 0x7F,0x40,0x40,0x40,0x40, /* J K L */
    0x7F,0x02,0x0C,0x02,0x7F, 0x7F,0x04,0x08,0x10,0x7F, 0x3E,0x41,0x41,0x41,0x3E, /* M N O */
    0x7F,0x09,0x09,0x09,0x06, 0x3E,0x41,0x51,0x21,0x5E, 0x7F,0x09,0x19,0x29,0x46, /* P Q R */
    0x46,0x49,0x49,0x49,0x31, 0x01,0x01,0x7F,0x01,0x01, 0x3F,0x40,0x40,0x40,0x3F, /* S T U */
    0x1F,0x20,0x40,0x20,0x1F, 0x3F,0x40,0x38,0x40,0x3F, 0x63,0x14,0x08,0x14,0x63, /* V W X */
    0x07,0x08,0x70,0x08,0x07, 0x61,0x51,0x49,0x45,0x43                            /* Y Z   */
};

/* Write text at a line (0..3) and column in characters (0..20). */
__attribute__((unused))
static void oled_text(uint32_t line, uint32_t col, const char *s) {
    oled_goto(line, col * 6u);
    i2c_start();
    i2c_write(OLED_ADDR << 1);
    i2c_write(0x40);
    for (uint32_t c; (c = rd8(s)) != 0u && col < 21u; ++s, ++col) {
        if (c >= 'a' && c <= 'z') c -= 32u;
        if (c < 32u || c > 90u) c = '?';
        const uint8_t *g = &font[(c - 32u) * 5u];
        for (int i = 0; i < 5; ++i) i2c_write(rd8(g + i));
        i2c_write(0x00);                     /* 1-pixel gap */
    }
    i2c_stop();
}

/* Double-size text: each 5x7 glyph becomes 10x14 and spans two pages.
 * line 0 = pages 0-1 (top half), line 1 = pages 2-3 (bottom half);
 * col counts double-width characters (0..9, 10 per line). */
static uint32_t stretch(uint32_t b) {        /* bit i -> bits 2i and 2i+1 */
    uint32_t r = 0;
    for (int i = 0; i < 8; ++i)
        if ((b >> i) & 1u) r |= 3u << (2 * i);
    return r;
}
static void oled_text2x(uint32_t line, uint32_t col, const char *s) {
    for (uint32_t half = 0; half < 2u; ++half) {          /* top page, then bottom */
        oled_goto(line * 2u + half, col * 12u);
        i2c_start();
        i2c_write(OLED_ADDR << 1);
        i2c_write(0x40);
        uint32_t x = col;
        for (const char *p = s; x < 10u; ++p, ++x) {
            uint32_t c = rd8(p);
            if (c == 0u) break;
            if (c >= 'a' && c <= 'z') c -= 32u;
            if (c < 32u || c > 90u) c = '?';
            const uint8_t *g = &font[(c - 32u) * 5u];
            for (int i = 0; i < 5; ++i) {
                uint32_t v = (stretch(rd8(g + i)) >> (8u * half)) & 0xFFu;
                i2c_write(v);                              /* each column twice */
                i2c_write(v);
            }
            i2c_write(0x00);                               /* 2-pixel gap */
            i2c_write(0x00);
        }
        i2c_stop();
    }
}

/* Unsigned number (0..99999) to text, padded with spaces to 5 characters. */
static void num_to_text(uint32_t v, char *out) {
    static const uint32_t pow10[5] = {10000u, 1000u, 100u, 10u, 1u};
    int started = 0, n = 0;
    for (int i = 0; i < 5; ++i) {
        uint32_t d = 0;
        while (v >= pow10[i]) { v -= pow10[i]; ++d; }
        if (d || started || i == 4) { out[n++] = (char)('0' + d); started = 1; }
    }
    while (n < 5) out[n++] = ' ';            /* overwrite old digits */
    out[n] = 0;
}

int main(void) {
    uart_puts("\nSHAKTI OLED demo (double size)\n");
    oled_init();
    leds_write(acked ? LED0 : LED3);
    uart_puts(acked ? "OLED found at 0x3C\n" : "OLED did not ACK: check wiring\n");

    oled_text2x(0, 0, "SHAKTI");             /* top half */

    char buf[8];
    for (uint32_t count = 0;; ++count) {
        num_to_text(count, buf);
        oled_text2x(1, 0, "N:");             /* bottom half */
        oled_text2x(1, 2, buf);
        delay_ms(200);
    }
}
