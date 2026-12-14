module FPSR_fpu(
    input [31:0] A,
    input [2:0] rounding_mode,
    output [4:0] exception_flags,
    output [31:0] Y
);

// unpack

wire sign;
wire [7:0] exp_A;
wire [22:0] frac_A;
assign sign = A[31];
assign exp_A = A[30:23];
assign frac_A = A[22:0];

// special case detection

wire A_is_inf;
wire A_is_nan;
wire A_is_normal;
wire A_is_subnormal;
wire A_is_zero;

assign A_is_inf = (exp_A == 8'hFF) && (frac_A == 23'b0);
assign A_is_zero = (exp_A == 8'b0) && (frac_A == 23'b0);
assign A_is_nan = (exp_A == 8'hFF) && (frac_A != 23'b0);
assign A_is_subnormal = (exp_A == 8'b0) && (frac_A != 23'b0);
assign A_is_normal = (exp_A != 8'h00) && (exp_A != 8'hFF);

//significand operation

wire [23:0] significand_A;

assign significand_A = A_is_normal ? {1'b1, frac_A} : A_is_subnormal ? {1'b0, frac_A} : 24'b0;

// significand normalization

wire [23:0] normalized_significand;
integer i;
reg [4:0] shift_amount;

always @(*)
begin
    shift_amount = 5'd24;
    for (i = 0; i <= 23; i = i + 1)
    begin
        if (significand_A[i] == 1'b1)
        begin
        shift_amount = 23 - i;
        end
    end
end

assign normalized_significand = significand_A << shift_amount;

// exponent mangement 

wire signed [8:0] unbiased_exp;
wire signed [8:0] normalized_exp;

assign unbiased_exp = (exp_A == 8'b0) ? -9'sd126 : $signed({1'b0, exp_A}) - 9'sd127;
assign normalized_exp = unbiased_exp - $signed({4'b0000, shift_amount});

// Even odd / odd detection

wire even;
wire odd;

assign even = (normalized_exp[0] == 1'b0);
assign odd = (normalized_exp[0] == 1'b1);

//significand management according to the odd exponent

wire [24:0] adjusted_significand;

assign adjusted_significand = (odd) ? {normalized_significand, 1'b0}: {1'b0, normalized_significand};

// exponent adjustment

wire signed[8:0] adjusted_exp;

assign adjusted_exp = odd ? normalized_exp - 9'sd1 : normalized_exp;

// square root exponent

wire signed[8:0] square_root_exponent;

assign square_root_exponent = adjusted_exp >>> 1;

// Significand extension

wire [51:0] radicand;

assign radicand = {adjusted_significand, 27'b0};

// square root execution

integer j;
reg [1:0] pair;
reg signed[29:0] R;
reg [25:0] Q;
reg signed [29:0] T;
reg signed [29:0] D;

always @ (*)
begin
R = 30'sd0;
Q = 26'd0;

    for (j = 25; j >= 0; j = j - 1)
    begin 
        pair = radicand[2*j +: 2];

    T = (R <<< 2) + $signed({28'b0, pair});
    if (R >= 30'sd0)
    begin 
        D = {2'b00, Q, 2'b01};
        R = T - D;
    end
    else
    begin 
        D = {2'b00, Q, 2'b11};
        R = T + D;
    end
    if (R >= 30'sd0)
    Q = {Q[24:0], 1'b1};
    else
    Q = {Q[24:0], 1'b0};
    end
    if (R < 30'sd0)
    R = R + $signed({3'b000, Q, 1'b1});
end

// Result significand extraction

wire [23:0] result_significand;

assign result_significand = Q[25:2];

// Guard, round and sticky bit extraction

wire guard_bit;
wire round_bit;
wire sticky_bit;

assign guard_bit = Q[1];
assign round_bit = Q[0];
assign sticky_bit = (R != 30'sd0);

// IEEE 754 Rounding

// Round to nearest
reg increment;
wire lsb;
wire inexact;

assign lsb = result_significand[0];
assign inexact = guard_bit | round_bit | sticky_bit;

always @ (*)
begin

case (rounding_mode)

     3'b000 : increment = guard_bit & (round_bit | sticky_bit | lsb);

// Round to zero

    3'b001 : increment = 1'b0;

// Round to +ve infinity

    3'b011 : increment = ~sign & inexact;

// Round to -ve infinty

    3'b010 : increment = sign & inexact;

// Round to nearest

    3'b100 : increment  = guard_bit;
    default : increment = guard_bit & (round_bit | sticky_bit | lsb);

endcase

end

// Rounded singnificand Normalization

wire [24:0] rounded_significand;

assign rounded_significand = {1'b0, result_significand} + increment;

// post rounding normalization

wire rounding_carry;
wire [23:0] final_significand;

assign rounding_carry = rounded_significand[24];
assign final_significand = rounding_carry ? rounded_significand[24:1] : rounded_significand[23:0];

// Final exponent adjustment

wire signed [8:0] final_unbiased_exp;

assign final_unbiased_exp = square_root_exponent + $signed({8'b0, rounding_carry});

// exponent unbiasing

wire signed [8:0] biased_exp;
wire [7:0] result_exponent;

assign biased_exp = final_unbiased_exp + 9'sd127;
assign result_exponent = biased_exp[7:0];

// fraction extraction

wire [22:0] result_fraction;

assign result_fraction = final_significand[22:0];

// normal result sign;
wire result_sign;

assign result_sign = 1'b0;

//special case handeling

wire negative_invalid;
wire [31:0] quite_nan;
wire signaling_nan;
wire invalid_flag;
wire div_by_zero_flag;
wire overflow_flag;
wire underflow_flag;
wire inexact_flag;

assign signaling_nan = A_is_nan & ~frac_A[22];

assign invalid_flag = negative_invalid | signaling_nan;

assign negative_invalid = sign & ~A_is_zero & ~A_is_nan;

assign quite_nan = {sign, 8'hFF, 1'b1, frac_A[21:0]};

assign div_by_zero_flag = 1'b0;

assign overflow_flag = 1'b0;

assign underflow_flag = 1'b0;

assign inexact_flag = ~sign & (A_is_normal | A_is_subnormal) & inexact;

// Normal result packing

wire [31:0] normal_result;

assign normal_result = {result_sign, result_exponent, result_fraction};

// Final result selection

assign Y = A_is_nan ? quite_nan : A_is_zero ? A : negative_invalid ? 32'h7FC00000 :
 A_is_inf ? 32'h7F800000 : normal_result;

// Exception flag packing

assign exception_flags = {
    invalid_flag,
    div_by_zero_flag,
    overflow_flag,
    underflow_flag,
    inexact_flag
};

endmodule
