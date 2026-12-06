/* positive_control.c — proves the ctgrind/valgrind constant-time test is SENSITIVE.
 * Marks a key as "secret" (CLASSIFY) then deliberately branches on it.
 * Under valgrind this MUST report "Conditional jump ... depends on uninitialised value".
 * If it does, the 0-error results for the real algorithms are meaningful. */
#include <valgrind/memcheck.h>
#include <stdio.h>
int main(void){
    unsigned char secret[32];
    for (int i = 0; i < 32; i++) secret[i] = (unsigned char)i;
    VALGRIND_MAKE_MEM_UNDEFINED(secret, 32);   /* == OQS_TEST_CT_CLASSIFY */
    volatile int sink = 0;
    if (secret[0] & 1) sink = 1; else sink = 2; /* deliberate secret-dependent branch */
    printf("sink=%d\n", sink);
    return 0;
}
