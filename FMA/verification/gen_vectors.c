#include <stdio.h>
#include <stdint.h>
#include "softfloat.h"

#define RANDOM_TESTS 10000

uint32_t random_state = 0x12345678;

uint32_t random32(void)
{
    random_state ^= random_state << 13;
    random_state ^= random_state >> 17;
    random_state ^= random_state << 5;
    return random_state;
}

void generate_test(FILE *fp, uint32_t A, uint32_t B,
                   uint32_t C, uint8_t rm)
{
    float32_t a = { .v = A };
    float32_t b = { .v = B };
    float32_t c = { .v = C };

    switch (rm) {
        case 0: softfloat_roundingMode = softfloat_round_near_even; break;
        case 1: softfloat_roundingMode = softfloat_round_minMag;    break;
        case 2: softfloat_roundingMode = softfloat_round_min;       break;
        case 3: softfloat_roundingMode = softfloat_round_max;       break;
    }

    softfloat_exceptionFlags = 0;

    float32_t result = f32_mulAdd(a, b, c);

    fprintf(fp, "%08X %08X %08X %u %08X %02X\n",
            A, B, C, rm, result.v, softfloat_exceptionFlags);
}

int main(void)
{
    FILE *fp = fopen("vectors.txt", "w");

    if (!fp) {
        perror("vectors.txt");
        return 1;
    }

    // Directed IEEE 754 test patterns
    uint32_t values[] = {
        0x00000000, // +0
        0x80000000, // -0
        0x00000001, // Smallest positive subnormal
        0x007FFFFF, // Largest positive subnormal
        0x00800000, // Smallest positive normal
        0x3F800000, // +1
        0xBF800000, // -1
        0x40000000, // +2
        0x40400000, // +3
        0x7F7FFFFF, // Largest finite positive
        0xFF7FFFFF, // Largest finite negative
        0x7F800000, // +Infinity
        0xFF800000, // -Infinity
        0x7FC00000, // Quiet NaN
        0x7F800001, // Signaling NaN
        0x3F000000  // +0.5
    };

    int count = sizeof(values) / sizeof(values[0]);

    // Directed combinations
    for (int i = 0; i < count; i++) {
        for (int j = 0; j < count; j++) {
            for (int k = 0; k < count; k++) {
                for (int rm = 0; rm < 4; rm++) {
                    generate_test(fp, values[i], values[j],
                                  values[k], rm);
                }
            }
        }
    }

    // Random tests: 10,000 for each rounding mode
    for (int rm = 0; rm < 4; rm++) {
        for (int i = 0; i < RANDOM_TESTS; i++) {
            uint32_t A = random32();
            uint32_t B = random32();
            uint32_t C = random32();

            generate_test(fp, A, B, C, rm);
        }
    }

    fclose(fp);

    printf("Test vectors generated successfully.\n");
    printf("Directed combinations: %d\n", count * count * count * 4);
    printf("Random combinations:   %d\n", 4 * RANDOM_TESTS);
    printf("Total test vectors:     %d\n",
           count * count * count * 4 + 4 * RANDOM_TESTS);

    return 0;
}
