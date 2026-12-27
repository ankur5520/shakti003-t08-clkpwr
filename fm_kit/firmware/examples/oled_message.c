/* oled_message.c - show a message on the OLED of the VSDSquadron FM kit,
 * running on the SHAKTI E-class RISC-V processor inside the FPGA.
 *
 * Build and flash (from the project folder):
 *     make flash APP=firmware/examples/oled_message.c
 *
 * The OLED is a 128x32 SSD1306 on I2C address 0x3C, wired to FPGA pins 36
 * (SCL) and 37 (SDA). This program drives the two I2C lines itself
 * ("bit-banging") through the kit's GPIO register:
 *   - a line is pulled LOW by turning its output on (the output level is 0);
 *   - a line is released HIGH by turning its output off; the pull-up
 *     resistor on the OLED module then pulls it up.
 *
 * The screen holds 4 lines of 21 characters (each character is 5x7 pixels
 * plus a 1-pixel gap). The message is word-wrapped onto those 4 lines and
 * every line is centred. The words pop up one at a time, WORD_DELAY_MS apart.
 *
 * Board LEDs: LED0 blinks = the OLED answered; LED3 blinks = no answer
 * (check the OLED connection). Press SW0 to play the message again.
 *
 * Change MESSAGE below to show your own text (up to about 80 characters),
 * and WORD_DELAY_MS to make the words appear faster or slower.
 */
#include "kit.h"

#define MESSAGE "Chip Design for high school using SHAKTI Microprocessor on VSDSquadron FPGA Kit"

#ifndef WORD_DELAY_MS
#define WORD_DELAY_MS 350u /* pause after each word appears */
#endif
#ifndef POWER_UP_MS
#define POWER_UP_MS 500u   /* let the OLED power up before talking to it */
#endif
#define OLED_ADDR   0x3Cu  /* 7-bit I2C address (0x78 on the wire)       */
#define I2C_HALF    30u    /* clock ticks per half bit: well under 100 kHz */
#define COLS        21u    /* characters per line  (128 / 6)             */
#define ROWS        4u     /* lines on the screen  (32 / 8)              */

/* ---- 1. I2C, bit by bit ------------------------------------------------- */
static uint32_t oe;        /* copy of the GPIO output-enable register */

static void pull_low(uint32_t pin) { oe |= pin;  GPIO_OE = oe; delay_ticks(I2C_HALF); }
static void release(uint32_t pin)  { oe &= ~pin; GPIO_OE = oe; delay_ticks(I2C_HALF); }

static void i2c_start(void) {           /* SDA falls while SCL is high */
    release(OLED_SDA); release(OLED_SCL);
    pull_low(OLED_SDA);
    pull_low(OLED_SCL);
}

static void i2c_stop(void) {            /* SDA rises while SCL is high */
    pull_low(OLED_SDA);
    release(OLED_SCL);
    release(OLED_SDA);
}

/* Send 8 bits, most significant first; return 1 if the OLED acknowledged. */
static uint32_t i2c_write(uint32_t byte) {
    for (int i = 7; i >= 0; --i) {
        if ((byte >> i) & 1u) release(OLED_SDA); else pull_low(OLED_SDA);
        release(OLED_SCL);              /* OLED reads the bit while SCL is high */
        pull_low(OLED_SCL);
    }
    release(OLED_SDA);                  /* 9th clock: OLED pulls SDA low = ACK */
    release(OLED_SCL);
    uint32_t ack = (gpio_read() & OLED_SDA) == 0u;
    pull_low(OLED_SCL);
    return ack;
}

/* ---- 2. SSD1306 OLED controller ----------------------------------------- */
static uint32_t oled_found = 1;

static void oled_cmd(uint32_t c) {
    i2c_start();
    oled_found &= i2c_write(OLED_ADDR << 1);   /* address + write */
    i2c_write(0x00);                           /* next byte is a command */
    i2c_write(c);
    i2c_stop();
}

/* 128x32 panel, charge pump on, page addressing, display on */
static const uint32_t init_cmds[] = {
    0xAE, 0xD5, 0x80, 0xA8, 0x1F, 0xD3, 0x00, 0x40, 0x8D, 0x14, 0x20, 0x02, 0xA1,
    0xC8, 0xDA, 0x02, 0x81, 0x8F, 0xD9, 0xF1, 0xDB, 0x40, 0xA4, 0xA6, 0x2E, 0xAF
};

/* Move the write position to a line (page 0..3) and pixel column (0..127). */
static void oled_goto(uint32_t page, uint32_t x) {
    oled_cmd(0xB0 | (page & 3u));
    oled_cmd(0x00 | (x & 0x0Fu));
    oled_cmd(0x10 | (x >> 4));
}

static void oled_clear(void) {
    for (uint32_t page = 0; page < ROWS; ++page) {
        oled_goto(page, 0);
        i2c_start();
        i2c_write(OLED_ADDR << 1);
        i2c_write(0x40);                       /* next bytes are pixels */
        for (int x = 0; x < 128; ++x) i2c_write(0x00);
        i2c_stop();
    }
}

static void oled_init(void) {
    gpio_write(OLED_SCL | OLED_SDA, 0);        /* outputs only ever drive low */
    release(OLED_SDA); release(OLED_SCL);
    delay_ms(POWER_UP_MS);
    for (uint32_t i = 0; i < sizeof init_cmds / sizeof init_cmds[0]; ++i)
        oled_cmd(init_cmds[i]);
    oled_clear();
}

/* ---- 3. 5x7 font, ASCII 32..126 (upper and lower case) ------------------
 * Each character is 5 columns; in each column byte, bit 0 is the top pixel
 * and bit 7 the bottom one (used only by the tails of g, j, p, q and y).
 * Read it with rd8(): this SHAKTI build has no byte-load instruction.     */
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
    0x07,0x08,0x70,0x08,0x07, 0x61,0x51,0x49,0x45,0x43, 0x00,0x7F,0x41,0x41,0x00, /* Y Z [ */
    0x02,0x04,0x08,0x10,0x20, 0x00,0x41,0x41,0x7F,0x00, 0x04,0x02,0x01,0x02,0x04, /* \ ] ^ */
    0x40,0x40,0x40,0x40,0x40, 0x00,0x01,0x02,0x04,0x00, 0x20,0x54,0x54,0x54,0x78, /* _ ` a */
    0x7F,0x48,0x44,0x44,0x38, 0x38,0x44,0x44,0x44,0x20, 0x38,0x44,0x44,0x48,0x7F, /* b c d */
    0x38,0x54,0x54,0x54,0x18, 0x08,0x7E,0x09,0x01,0x02, 0x18,0xA4,0xA4,0xA4,0x7C, /* e f g */
    0x7F,0x08,0x04,0x04,0x78, 0x00,0x44,0x7D,0x40,0x00, 0x40,0x80,0x84,0x7D,0x00, /* h i j */
    0x7F,0x10,0x28,0x44,0x00, 0x00,0x41,0x7F,0x40,0x00, 0x7C,0x04,0x18,0x04,0x78, /* k l m */
    0x7C,0x08,0x04,0x04,0x78, 0x38,0x44,0x44,0x44,0x38, 0xFC,0x24,0x24,0x24,0x18, /* n o p */
    0x18,0x24,0x24,0x24,0xFC, 0x7C,0x08,0x04,0x04,0x08, 0x48,0x54,0x54,0x54,0x20, /* q r s */
    0x04,0x3F,0x44,0x40,0x20, 0x3C,0x40,0x40,0x20,0x7C, 0x1C,0x20,0x40,0x20,0x1C, /* t u v */
    0x3C,0x40,0x30,0x40,0x3C, 0x44,0x28,0x10,0x28,0x44, 0x1C,0xA0,0xA0,0xA0,0x7C, /* w x y */
    0x44,0x64,0x54,0x4C,0x44, 0x00,0x08,0x36,0x41,0x00, 0x00,0x00,0x7F,0x00,0x00, /* z { | */
    0x00,0x41,0x36,0x08,0x00, 0x08,0x04,0x08,0x10,0x08                            /* } ~   */
};

/* Draw n characters of s at line `page`, starting at pixel column x. */
static void oled_chars(uint32_t page, uint32_t x, const char *s, uint32_t n) {
    oled_goto(page, x);
    i2c_start();
    i2c_write(OLED_ADDR << 1);
    i2c_write(0x40);
    for (uint32_t k = 0; k < n; ++k) {
        uint32_t c = rd8(s + k);
        if (c < 32u || c > 126u) c = '?';
        const uint8_t *glyph = &font[(c - 32u) * 5u];
        for (int i = 0; i < 5; ++i) i2c_write(rd8(glyph + i));
        if (k + 1u < n) i2c_write(0x00);       /* 1-pixel gap between characters */
    }
    i2c_stop();
}

/* ---- 4. Word wrap ---------------------------------------------------------
 * Splits the message into at most ROWS lines of up to COLS characters,
 * breaking at spaces. A word longer than a line is cut. For each line it
 * records where it starts in the message and how many characters it has.  */
static uint32_t wrap(const char *s, uint32_t start[], uint32_t len[]) {
    uint32_t lines = 0, i = 0;
    while (lines < ROWS) {
        while (rd8(s + i) == ' ') ++i;         /* skip spaces at a line start */
        if (rd8(s + i) == 0u) break;           /* end of message */
        uint32_t first = i, end = i, j = i;
        for (;;) {
            uint32_t w = j;                    /* find the end of the next word */
            while (rd8(s + w) != 0u && rd8(s + w) != ' ') ++w;
            if (w - first > COLS) {            /* the word does not fit */
                if (end == first) end = first + COLS;
                break;
            }
            end = w;                           /* the word fits on this line */
            if (rd8(s + w) == 0u) break;
            j = w + 1u;
        }
        start[lines] = first;
        len[lines] = end - first;
        ++lines;
        i = end;
    }
    return lines;
}

/* ---- 5. Show the message, one word at a time ----------------------------- */
static void show_message(const char *msg) {
    uint32_t start[ROWS], len[ROWS];
    uint32_t lines = wrap(msg, start, len);
    uint32_t top = (ROWS - lines) >> 1;        /* centre the block vertically */

    for (uint32_t r = 0; r < lines; ++r) {
        const char *line = msg + start[r];
        uint32_t width = len[r] * 6u - 1u;     /* pixels used by this line */
        uint32_t x = (128u - width) >> 1;      /* centre the line horizontally */

        uint32_t k = 0;
        while (k < len[r]) {
            while (k < len[r] && rd8(line + k) == ' ') ++k;   /* skip spaces */
            uint32_t w = k;                                   /* find the word's end */
            while (w < len[r] && rd8(line + w) != ' ') ++w;
            if (w > k) {
                oled_chars(top + r, x + k * 6u, line + k, w - k);  /* draw the word */
                delay_ms(WORD_DELAY_MS);
            }
            k = w;
        }
    }
}

/* ---- 6. Main program ------------------------------------------------------ */
int main(void) {
    static const char message[] = MESSAGE;

    oled_init();
    for (;;) {
        show_message(message);

        /* Blink the status LED until SW0 is pressed, then play it again. */
        uint32_t led = oled_found ? LED0 : LED3;
        for (uint32_t t = 0; !(buttons() & SW0); ++t) {
            leds_write(((t >> 3) & 1u) ? 0u : led);   /* 400 ms on, 400 ms off */
            delay_ms(50);
        }
        leds_write(0);
        while (buttons() & SW0) delay_ms(20);         /* wait for release */
        oled_clear();
        delay_ms(300);
    }
}
