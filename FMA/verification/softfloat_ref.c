#include <stdio.h>
#include <stdint.h>
#include "softfloat.h"

int main()
{
    uint32_t A = 0x3F800000;  // 1.0
    uint32_t B = 0x40000000;  // 2.0
    uint32_t C = 0x40400000;  // 3.0

    float32_t a = { .v = A };
    float32_t b = { .v = B };
    float32_t c = { .v = C };

    // Round to nearest, ties to even
    softfloat_roundingMode = softfloat_round_near_even;

    // Clear previous exception flags
    softfloat_exceptionFlags = 0;

    // Fused multiply-add
    float32_t result = f32_mulAdd(a, b, c);

    printf("A      = %08X\n", A);
    printf("B      = %08X\n", B);
    printf("C      = %08X\n", C);
    printf("Result = %08X\n", result.v);
    printf("Flags  = %02X\n", softfloat_exceptionFlags);

    return 0;
}
