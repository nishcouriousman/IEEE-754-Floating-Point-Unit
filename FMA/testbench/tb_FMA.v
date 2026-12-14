`timescale 1ns/1ps

module tb_FMA;

    reg [31:0] A, B, C;
    reg [1:0] rounding_mode;

    wire [31:0] Y;
    wire invalid;
    wire divide_by_zero;
    wire overflow;
    wire underflow;
    wire inexact;

    reg [31:0] expected_Y;
    reg [7:0] expected_flags;

    integer fd;
    integer scan_result;
    integer test_count;
    integer pass_count;
    integer fail_count;

    reg [31:0] actual_flags;
    reg result_match;

    FMA_FPU_1 dut (
        .A(A),
        .B(B),
        .C(C),
        .rounding_mode(rounding_mode),
        .Y(Y),
        .invalid(invalid),
        .divide_by_zero(divide_by_zero),
        .overflow(overflow),
        .underflow(underflow),
        .inexact(inexact)
    );

    initial begin

        test_count = 0;
        pass_count = 0;
        fail_count = 0;

        fd = $fopen("vectors.txt", "r");

        if (fd == 0) begin
            $display("ERROR: Cannot open vectors.txt");
            $finish;
        end

        while (!$feof(fd)) begin

            scan_result = $fscanf(
                fd, "%h %h %h %d %h %h\n",
                A, B, C, rounding_mode,
                expected_Y, expected_flags
            );

            if (scan_result == 6) begin

                #1;

                test_count = test_count + 1;

                actual_flags = {
                    3'b000,
                    invalid,
                    divide_by_zero,
                    overflow,
                    underflow,
                    inexact
                };

                result_match = (Y === expected_Y);

                // NaN payloads can differ between implementations.
                if ((Y[30:23] == 8'hFF) && (Y[22:0] != 0) &&
                    (expected_Y[30:23] == 8'hFF) &&
                    (expected_Y[22:0] != 0))
                    result_match = 1'b1;

                if (result_match &&
                    (actual_flags[4:0] === expected_flags[4:0])) begin

                    pass_count = pass_count + 1;

                end else begin

                    fail_count = fail_count + 1;

                    if (fail_count <= 20) begin

                        $display("--------------------------------");
                        $display("FAIL TEST %0d", test_count);
                        $display("A              = %h", A);
                        $display("B              = %h", B);
                        $display("C              = %h", C);
                        $display("Rounding mode  = %d", rounding_mode);
                        $display("RTL result     = %h", Y);
                        $display("Expected result= %h", expected_Y);
                        $display("RTL flags      = %h", actual_flags[4:0]);
                        $display("Expected flags = %h", expected_flags[4:0]);

                    end

                end

            end

        end

        $fclose(fd);

        $display("");
        $display("========== VERIFICATION SUMMARY ==========");
        $display("Total tests : %0d", test_count);
        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);
        $display("===========================================");

        $finish;

    end

endmodule
