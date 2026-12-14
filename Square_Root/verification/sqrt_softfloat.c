#include <stdio.h>
#include <stdint.h>
#include <inttypes.h>
#include "softfloat.h"

#define RANDOM_TESTS 20000

static uint32_t rng_state = 0x12345678;
static unsigned long long total_tests = 0;

/* Reproducible 32-bit random number generator */

static uint32_t random32(void)
{
    rng_state ^= rng_state << 13;
    rng_state ^= rng_state >> 17;
    rng_state ^= rng_state << 5;

    return rng_state;
}

/* RTL rounding mode to SoftFloat rounding mode */

static const uint_fast8_t rounding_map[5] = {
    softfloat_round_near_even,
    softfloat_round_minMag,
    softfloat_round_max,
    softfloat_round_min,
    softfloat_round_near_maxMag
};

/* Generate expected result for one input and rounding mode */

static void generate_test(uint32_t input, unsigned int rm)
{
    float32_t A;
    float32_t Y;

    A.v = input;

    softfloat_roundingMode = rounding_map[rm];

    /* Clear exception flags before every operation */

    softfloat_exceptionFlags = 0;

    /* Execute IEEE 754 square root */

    Y = f32_sqrt(A);

    /* Write test vector */

    printf("%08" PRIX32 " %01X %08" PRIX32 " %02X\n",
           input,
           rm,
           (uint32_t)Y.v,
           (unsigned int)softfloat_exceptionFlags);

    total_tests++;
}

/* Test all five rounding modes */

static void test_all_modes(uint32_t input)
{
    for (unsigned int rm = 0; rm < 5; rm++)
    {
        generate_test(input, rm);
    }
}

int main(void)
{
    softfloat_detectTininess =
        softfloat_tininess_afterRounding;

    /* =====================================
       1. Directed special-case testing
       ===================================== */

    uint32_t directed_tests[] = {

        0x00000000,   // +0
        0x80000000,   // -0

        0x7F800000,   // +Infinity
        0xFF800000,   // -Infinity

        0x7FC00000,   // Quiet NaN
        0xFFC00000,   // Negative quiet NaN
        0x7FC12345,   // Quiet NaN with payload

        0x7F800001,   // Signaling NaN
        0xFF800001,   // Negative signaling NaN

        0x00000001,   // Minimum positive subnormal
        0x00000002,
        0x00000004,
        0x00000100,

        0x00400000,
        0x007FFFFF,   // Maximum positive subnormal

        0x80000001,   // Negative subnormal
        0x807FFFFF,

        0x00800000,   // Minimum positive normal
        0x00800001,

        0x7F7FFFFF,   // Maximum positive normal

        0x3F800000,   // 1.0
        0x40000000,   // 2.0
        0x40400000,   // 3.0
        0x40800000,   // 4.0
        0x41100000,   // 9.0
        0x41800000,   // 16.0
        0x41C80000,   // 25.0
        0x42C80000,   // 100.0

        0x3F000000,   // 0.5
        0x3E800000,   // 0.25

        0x3F7FFFFF,   // Just below 1.0
        0x3F800001,   // Just above 1.0

        0x407FFFFF,   // Just below 4.0
        0x40800001,   // Just above 4.0

        0xBF800000,   // -1.0
        0xC0800000,   // -4.0
        0xFF7FFFFF    // Maximum magnitude negative finite
    };

    unsigned int directed_count =
        sizeof(directed_tests) / sizeof(directed_tests[0]);

    for (unsigned int i = 0; i < directed_count; i++)
    {
        test_all_modes(directed_tests[i]);
    }

    /* =====================================
       2. Exponent and fraction boundary tests
       ===================================== */

    uint32_t fractions[] = {

        0x000000,
        0x000001,
        0x000002,
        0x200000,
        0x3FFFFF,
        0x400000,
        0x7FFFFE,
        0x7FFFFF
    };

    for (unsigned int exp = 0; exp <= 255; exp++)
    {
        for (unsigned int f = 0; f < 8; f++)
        {
            uint32_t positive =
                ((uint32_t)exp << 23) | fractions[f];

            uint32_t negative =
                positive | 0x80000000u;

            test_all_modes(positive);
            test_all_modes(negative);
        }
    }

    /* =====================================
       3. Randomized testing
       ===================================== */

    for (unsigned int i = 0; i < RANDOM_TESTS; i++)
    {
        /* Random IEEE 754 bit pattern */

        test_all_modes(random32());

        /* Random positive finite normal number */

        uint32_t exp = 1u + (random32() % 254u);

        uint32_t normal =
            (exp << 23) |
            (random32() & 0x007FFFFFu);

        test_all_modes(normal);

        /* Random positive subnormal number */

        uint32_t subnormal =
            random32() & 0x007FFFFFu;

        if (subnormal == 0)
            subnormal = 1;

        test_all_modes(subnormal);

        /* Random negative finite normal number */

        test_all_modes(normal | 0x80000000u);
    }

    fprintf(stderr,
            "Total test vectors generated: %llu\n",
            total_tests);

    return 0;
}
