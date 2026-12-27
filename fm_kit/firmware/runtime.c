/* Minimal memset/memcpy/memmove/memcmp for -nostdlib builds. GCC may call these
 * implicitly (struct copies, array initialisers). Reads use rd8() so no
 * byte/halfword loads are emitted. */
#include <stddef.h>
#include "kit.h"

void *memset(void *d, int c, size_t n) {
    unsigned char *p = d;
    while (n--) *p++ = (unsigned char)c;
    return d;
}
void *memcpy(void *d, const void *s, size_t n) {
    unsigned char *p = d;
    const unsigned char *q = s;
    while (n--) *p++ = (unsigned char)rd8(q++);
    return d;
}
void *memmove(void *d, const void *s, size_t n) {
    unsigned char *p = d;
    const unsigned char *q = s;
    if (p < q) { while (n--) *p++ = (unsigned char)rd8(q++); }
    else { p += n; q += n; while (n--) *--p = (unsigned char)rd8(--q); }
    return d;
}
int memcmp(const void *a, const void *b, size_t n) {
    const unsigned char *p = a, *q = b;
    for (; n--; ++p, ++q) {
        int d = (int)rd8(p) - (int)rd8(q);
        if (d) return d;
    }
    return 0;
}
