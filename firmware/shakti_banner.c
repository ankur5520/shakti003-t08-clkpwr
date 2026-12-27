/* SPDX-License-Identifier: GPL-3.0-or-later */
/* Freestanding RV32I demo for the Verilog-reduced SHAKTI FPGA Mini SoC.
 * UART strings are packed into words to avoid unsupported byte memory loads.
 * No printf, libc, multiplication, division, interrupts or cycle CSRs needed.
 */
#include <stdint.h>
#include "banner_text.h"
#define REG32(a) (*(volatile uint32_t *)(a))
#define GPIO_DIR  REG32(0x00040100u)
#define GPIO_DATA REG32(0x00040108u)
#define UART_DATA REG32(0x00011304u)
#define UART_STAT REG32(0x0001130cu)
#define GREEN (1u<<7)
#define BLUE (1u<<8)
#define RED (1u<<14)
#ifndef BANNER_DELAY_LOOPS
#define BANNER_DELAY_LOOPS 300000u
#endif
/* An initialized volatile bound prevents compile-time folding of the sum.
 * It also exercises startup copying of initialized RAM data. */
static volatile uint32_t upper_bound = 10u;
static uint32_t demo_cycle;
static void uart_char(uint32_t value) {
    while (UART_STAT & 2u) { }
    UART_DATA = value & 255u;
}
static void uart_words(const volatile uint32_t *words) {
    for (;;) {
        uint32_t packed = *words++;
        for (uint32_t i=0;i<4u;++i) {
            uint32_t ch = packed & 255u;
            if (!ch) return;
            uart_char(ch);
            packed >>= 8;
        }
    }
}
/* Artwork from IIT Madras boot.h, encoded as 5-bit run counts and
 * 3-bit character indices; all array accesses remain aligned word reads. */
static void uart_logo(void) {
    const volatile uint32_t *source=logo_runs;
    for (;;) {
        uint32_t packed=*source++;
        for (uint32_t i=0;i<4u;++i) {
            uint32_t token=packed&255u;
            if (!token) return;
            uint32_t ch=((const volatile uint32_t *)logo_alphabet)[token&7u];
            uint32_t count=token>>3;
            while (count--) uart_char(ch);
            packed>>=8;
        }
    }
}
/* This demonstration prints only 0..99. Repeated subtraction needs no DIV. */
static void uart_decimal(uint32_t value) {
    uint32_t tens=0;
    while(value>=10u) { value-=10u; ++tens; }
    if(tens) uart_char(48u+tens);
    uart_char(48u+value);
}
static void uart_hex_byte(uint32_t value) {
    for (int32_t shift=4;shift>=0;shift-=4) {
        uint32_t digit=(value>>(uint32_t)shift)&15u;
        uart_char(digit<10u ? 48u+digit : 65u+digit-10u);
    }
}
static void delay(void) {
    for (volatile uint32_t n=BANNER_DELAY_LOOPS;n;n--) {
        __asm__ volatile("nop");
    }
}
int main(void) {
    GPIO_DIR=GREEN|BLUE|RED;
    for (;;) {
        GPIO_DATA=BLUE;
        uart_words(text_clear);
        uart_logo();
        uart_words(text_heading);
        if (++demo_cycle>99u) demo_cycle=1u;
        uart_words(text_cycle);uart_decimal(demo_cycle);
        uart_words(text_sum);
        uint32_t sum=0;
        for (uint32_t n=1u;n<=upper_bound;++n) {
            sum+=n;
            uart_decimal(n);
            if (n<upper_bound) uart_words(text_plus);
        }
        uart_words(text_result);uart_decimal(sum);
        uart_words(text_hex);uart_hex_byte(sum);
        if (sum!=55u) {
            GPIO_DATA=RED;uart_words(text_fail);
            for (;;) { }
        }
        GPIO_DATA=GREEN;uart_words(text_pass);
        delay();
    }
}
