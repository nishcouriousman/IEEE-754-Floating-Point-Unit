`timescale 1ns/1ps

module tb_FPSR_fpu;

// ====================================================
// DUT INPUTS AND OUTPUTS
// ====================================================

reg [31:0] A;
reg [2:0] rounding_mode;

wire [31:0] Y;
wire [4:0] exception_flags;

FPSR_fpu DUT (
    .A(A),
    .rounding_mode(rounding_mode),
    .exception_flags(exception_flags),
    .Y(Y)
);

// ====================================================
// SOFTFLOAT REFERENCE DATA
// ====================================================

reg [31:0] expected_Y;
reg [4:0] expected_flags;
reg [2:0] vector_rounding_mode;

// ====================================================
// FILE HANDLING
// ====================================================

integer file;
integer status;
integer line_status;

reg [1023:0] line;

// ====================================================
// VERIFICATION COUNTERS
// ====================================================

integer total;
integer passed;
integer failed;

integer result_errors;
integer flag_errors;
integer nan_differences;

integer mode_total [0:4];
integer mode_passed [0:4];
integer mode_failed [0:4];

integer i;

reg result_match;
reg flag_match;
reg strict_nan;

// ====================================================
// ROUNDING MODE TRANSLATION
// ====================================================

// Existing vector encoding:
// 010 = Positive infinity
// 011 = Negative infinity

// Modified RTL encoding:
// 010 = Negative infinity
// 011 = Positive infinity

function [2:0] translate_rounding;
    input [2:0] mode;

    begin
        case (mode)

            3'b000: translate_rounding = 3'b000;
            3'b001: translate_rounding = 3'b001;

            3'b010: translate_rounding = 3'b011;
            3'b011: translate_rounding = 3'b010;

            3'b100: translate_rounding = 3'b100;

            default: translate_rounding = 3'bxxx;

        endcase
    end

endfunction

// ====================================================
// QUIET NaN DETECTION
// ====================================================

function is_qnan;
    input [31:0] value;

    begin
        is_qnan =
            (value[30:23] == 8'hFF) &&
            (value[22] == 1'b1);
    end

endfunction

// ====================================================
// MAIN VERIFICATION
// ====================================================

initial begin

    A = 32'b0;
    rounding_mode = 3'b0;

    total = 0;
    passed = 0;
    failed = 0;

    result_errors = 0;
    flag_errors = 0;
    nan_differences = 0;

    strict_nan = $test$plusargs("STRICT_NAN");

    for (i = 0; i < 5; i = i + 1)
    begin
        mode_total[i] = 0;
        mode_passed[i] = 0;
        mode_failed[i] = 0;
    end

    // Open SoftFloat test vectors

    file = $fopen("sqrt_vectors.txt", "r");

    if (file == 0)
    begin
        $fatal(1, "Cannot open sqrt_vectors.txt");
    end

    $display("==========================================");
    $display("    IEEE 754 FP32 SQUARE ROOT TEST");
    $display("    Reference: Berkeley SoftFloat");
    $display("==========================================");

    $display("RTL rounding mode encoding:");
    $display("000 : RNE");
    $display("001 : RTZ");
    $display("010 : RDN");
    $display("011 : RUP");
    $display("100 : RMM");

    $display("==========================================");

    // Read first complete line

    line_status = $fgets(line, file);

    while (line_status > 0)
    begin

        // Extract data from the line

        status = $sscanf(
            line,
            "%h %h %h %h",
            A,
            vector_rounding_mode,
            expected_Y,
            expected_flags
        );

        if (status != 4)
        begin
            $fatal(
                1,
                "Malformed vector after test %0d",
                total
            );
        end

        // Validate rounding mode

        if (vector_rounding_mode > 3'd4)
        begin
            $fatal(1, "Invalid rounding mode");
        end

        // Translate existing test-vector encoding
        // into the modified RTL encoding

        rounding_mode =
            translate_rounding(vector_rounding_mode);

        // Wait for combinational datapath

        #1;

        total = total + 1;

        mode_total[rounding_mode] =
            mode_total[rounding_mode] + 1;

        // ====================================================
        // RESULT COMPARISON
        // ====================================================

        result_match = (Y === expected_Y);

        // Accept valid quiet NaN representation differences

        if (!strict_nan &&
            (is_qnan(expected_Y) === 1'b1) &&
            (is_qnan(Y) === 1'b1) &&
            ((^Y) !== 1'bx))
        begin

            if (Y !== expected_Y)
            begin
                nan_differences =
                    nan_differences + 1;
            end

            result_match = 1'b1;

        end

        // ====================================================
        // EXCEPTION FLAG COMPARISON
        // ====================================================

        flag_match =
            (exception_flags === expected_flags);

        // ====================================================
        // PASS / FAIL EVALUATION
        // ====================================================

        if (result_match && flag_match)
        begin

            passed = passed + 1;

            mode_passed[rounding_mode] =
                mode_passed[rounding_mode] + 1;

        end

        else
        begin

            failed = failed + 1;

            mode_failed[rounding_mode] =
                mode_failed[rounding_mode] + 1;

            if (!result_match)
                result_errors = result_errors + 1;

            if (!flag_match)
                flag_errors = flag_errors + 1;

            // Display first 50 failures

            if (failed <= 50)
            begin

                $display("--------------------------------");

                $display("FAILED TEST     : %0d", total);
                $display("Input A         : %h", A);

                $display("Vector mode     : %b",
                         vector_rounding_mode);

                $display("RTL mode        : %b",
                         rounding_mode);

                $display("Expected Y      : %h",
                         expected_Y);

                $display("Actual Y        : %h", Y);

                $display("Expected flags  : %b",
                         expected_flags);

                $display("Actual flags    : %b",
                         exception_flags);

                $display("Guard bit       : %b",
                         DUT.guard_bit);

                $display("Round bit       : %b",
                         DUT.round_bit);

                $display("Sticky bit      : %b",
                         DUT.sticky_bit);

                $display("Increment       : %b",
                         DUT.increment);

                $display("Partial root Q  : %h",
                         DUT.Q);

                $display("Remainder R     : %h",
                         DUT.R);

            end

        end

        // Progress report

        if ((total % 50000) == 0)
        begin

            $display(
                "Progress: %0d tests | Passed: %0d | Failed: %0d",
                total,
                passed,
                failed
            );

        end

        // Read next complete line
        // Stops automatically at end of file

        line_status = $fgets(line, file);

    end

    $fclose(file);

    // ====================================================
    // FINAL VERIFICATION REPORT
    // ====================================================

    $display("");
    $display("==========================================");
    $display("        FINAL VERIFICATION REPORT");
    $display("==========================================");

    $display("Total tests       : %0d", total);
    $display("Passed tests      : %0d", passed);
    $display("Failed tests      : %0d", failed);

    $display("Result errors     : %0d", result_errors);
    $display("Flag errors       : %0d", flag_errors);

    $display("Accepted NaN differences : %0d",
             nan_differences);

    if (total > 0)
    begin

        $display("Success rate      : %0.4f%%",
                 (100.0 * passed) / total);

    end

    $display("");
    $display("==========================================");
    $display("         ROUNDING MODE STATISTICS");
    $display("==========================================");

    $display("RNE | Total: %0d | Passed: %0d | Failed: %0d",
             mode_total[0],
             mode_passed[0],
             mode_failed[0]);

    $display("RTZ | Total: %0d | Passed: %0d | Failed: %0d",
             mode_total[1],
             mode_passed[1],
             mode_failed[1]);

    $display("RDN | Total: %0d | Passed: %0d | Failed: %0d",
             mode_total[2],
             mode_passed[2],
             mode_failed[2]);

    $display("RUP | Total: %0d | Passed: %0d | Failed: %0d",
             mode_total[3],
             mode_passed[3],
             mode_failed[3]);

    $display("RMM | Total: %0d | Passed: %0d | Failed: %0d",
             mode_total[4],
             mode_passed[4],
             mode_failed[4]);

    $display("==========================================");

    // Ensure the complete test suite was executed

    if (total != 420665)
    begin

        $fatal(
            1,
            "Incorrect test count: expected 420665, received %0d",
            total
        );

    end

    if (failed == 0)
    begin

        $display("ALL TESTS PASSED");
        $display("FP32 SQUARE ROOT VERIFICATION SUCCESSFUL");

        $finish;

    end

    else
    begin

        $fatal(1, "VERIFICATION FAILED");

    end

end

endmodule
