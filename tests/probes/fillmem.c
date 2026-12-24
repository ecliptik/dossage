/* fillmem.c -- fill all free memory with junk, then exit, so that the next
 * program finds what a DOS session really leaves behind instead of zeros.
 * Use: FILLMEM [n]   n = 0 pseudo-random bytes, else every byte is n
 * Run it, then the program under test, in the same DOS session. Try several
 * fillings (0, 1, 170): one fault here showed with 170 only. The DPMI host
 * must not clear memory: checked with CWSDPMI in DOSBox-X.
 * Build: i586-pc-msdosdjgpp-gcc -O2 -Wall -o FILLMEM.EXE fillmem.c
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv)
{
    int n = argc > 1 ? atoi(argv[1]) : 0;
    size_t size = 1024 * 1024, total = 0;
    unsigned long r = 12345;
    while (size >= 4096) {
        unsigned char *p = malloc(size);
        if (!p) { size /= 2; continue; }
        if (n) memset(p, n, size);
        else {
            unsigned long *q = (unsigned long *)p;
            size_t i;
            for (i = 0; i < size / 4; i++) { r = r * 1103515245UL + 12345; q[i] = r ^ (r >> 16); }
        }
        total += size;
        if (total > 200UL * 1024 * 1024) break;
    }
    printf("fillmem: %lu KB filled with %s\n", (unsigned long)(total / 1024), n ? "one byte value" : "random bytes");
    return 0;
}
