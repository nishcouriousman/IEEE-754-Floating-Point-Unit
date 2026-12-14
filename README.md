# IEEE-754 Floating-Point Arithmetic Units

Independent design and verification of IEEE-754 single-precision
floating-point arithmetic units using Verilog HDL and Berkeley SoftFloat.

## Verification Results

| Arithmetic Unit | Total Tests | Passed | Failed |
|---|---:|---:|---:|
| Fused Multiply-Add | 56,384 | 56,384 | 0 |
| Floating-Point Square Root | 420,665 | 420,665 | 0 |
| **Total** | **477,049** | **477,049** | **0** |

## Fused Multiply-Add (FMA)

Implementation of the floating-point operation Y = A × B + C.

- IEEE-754 single-precision arithmetic
- Significand multiplication and alignment
- Exponent processing
- Normalization and rounding
- Exception handling
- Reference-model-based verification

[RTL Source](FMA/rtl/FMA_FPU_1.v) |
[Testbench](FMA/testbench/tb_FMA.v) |
[Verification Report](FMA/results/verification_report.txt)

## Floating-Point Square Root

IEEE-754 single-precision square-root implementation using
the non-restoring square-root algorithm.

- Normal and subnormal operand handling
- Significand normalization
- Exponent processing
- Rounding and exception handling
- Five supported rounding modes

### Rounding Mode Verification

| Rounding Mode | Tests Passed | Failed |
|---|---:|---:|
| RNE | 84,133 | 0 |
| RTZ | 84,133 | 0 |
| RDN | 84,133 | 0 |
| RUP | 84,133 | 0 |
| RMM | 84,133 | 0 |

The square-root testbench accepts valid quiet NaN representation
differences. A total of 160,180 such differences were accepted.
All exception flag comparisons passed.

[RTL Source](Square_Root/rtl/FPSR_fpu.v) |
[Testbench](Square_Root/testbench/tb_FPSR_fpu.v) |
[Verification Report](Square_Root/results/verification_report.txt)

## Reproduce Verification

Install the simulator:

    sudo apt install iverilog

Run both verification environments:

    ./run_all_verification.sh

Run individual verification environments:

    ./FMA/run_verification.sh
    ./Square_Root/run_verification.sh

The repository includes pre-generated SoftFloat reference vectors,
C reference generators, Verilog testbenches and simulation reports.

## Verification Environment

- Icarus Verilog 12.0
- GCC 13.3.0
- Ubuntu
- Berkeley SoftFloat

SoftFloat commit:

    afdc157e71f0d97508301ac0965defead49c679b

Reference:
https://github.com/ucb-bar/berkeley-softfloat-3

## Limitations

The reported results demonstrate agreement with the reference model
under the implemented testbench comparison policies for the tested
vectors. They do not constitute exhaustive formal verification or
complete IEEE-754 compliance certification.

## Author

Nishant

BS Electronic Systems, IIT Madras

Independent digital hardware design and verification.
