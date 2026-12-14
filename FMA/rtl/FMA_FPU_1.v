module FMA_FPU_1 (
    input [31:0] A,
    input [31:0] B,
    input [31:0] C,
    input [1:0] rounding_mode,
    output reg [31:0] Y,
    output reg invalid,
    output reg divide_by_zero,
    output reg overflow,
    output reg underflow,
    output reg inexact
);

//input unpack

wire sign_A = A[31];
wire sign_B = B[31];
wire sign_C = C[31];

wire [7:0] exp_A = A[30:23];
wire [7:0] exp_B = B[30:23];
wire [7:0] exp_C = C[30:23];

wire [22:0] frac_A = A[22:0];
wire [22:0] frac_B = B[22:0];
wire [22:0] frac_C = C[22:0];

//special case detection

wire A_is_zero = (exp_A == 8'h00) && (frac_A == 23'b0);
wire A_is_inf = (exp_A == 8'hFF) && (frac_A == 23'b0);
wire A_is_nan = (exp_A == 8'hFF) && (frac_A != 23'b0);

wire B_is_zero = (exp_B == 8'h00) && (frac_B == 23'b0);
wire B_is_inf = (exp_B == 8'hFF) && (frac_B == 23'b0);
wire B_is_nan = (exp_B == 8'hFF) && (frac_B != 23'b0);

wire C_is_zero = (exp_C == 8'h00) && (frac_C == 23'b0);
wire C_is_inf = (exp_C == 8'hFF) && (frac_C == 23'b0);
wire C_is_nan = (exp_C == 8'hFF) && (frac_C != 23'b0);

wire any_nan = A_is_nan || B_is_nan || C_is_nan;
wire invalid_zero_times_inf = (A_is_zero && B_is_inf) || (A_is_inf && B_is_zero);
wire product_is_inf = (A_is_inf && !B_is_nan && !B_is_zero) || (B_is_inf && !A_is_nan && !A_is_zero);;
wire product_is_zero = A_is_zero || B_is_zero;
wire A_is_normal; 
assign A_is_normal = (exp_A != 8'h00) && (exp_A != 8'hFF);
wire A_is_subnormal;
assign A_is_subnormal = (exp_A == 8'h00) && (frac_A != 23'b0);
wire B_is_normal;
assign B_is_normal = (exp_B !=8'h00) && (exp_B != 8'hFF);
wire B_is_subnormal = (exp_B == 8'h00) && (frac_B != 23'b0);
wire C_is_normal = (exp_C != 8'h00) && (exp_C != 8'hFF);
wire C_is_subnormal;
assign C_is_subnormal = (exp_C == 8'h00) && (frac_C != 23'b0);


// signal nan detection

wire A_is_snan = A_is_nan && (frac_A[22] == 1'b0);

wire B_is_snan = B_is_nan && (frac_B[22] == 1'b0);

wire C_is_snan = C_is_nan && (frac_C[22] == 1'b0);

wire any_snan = A_is_snan || B_is_snan || C_is_snan;

// significand generation

wire [23:0] significand_A;
wire [23:0] significand_B;
wire [23:0] significand_C;

assign significand_A = (A_is_normal) ? {1'b1, frac_A} : (A_is_subnormal) ? {1'b0, frac_A} : 24'b0;
assign significand_B = (B_is_normal) ? {1'b1, frac_B} : (B_is_subnormal) ? {1'b0, frac_B} : 24'b0;
assign significand_C = (C_is_normal) ? {1'b1, frac_C} : (C_is_subnormal) ? {1'b0, frac_C} : 24'b0;

//Effective exponent generation

reg signed [9:0] A_eff_exp;
reg signed [9:0] B_eff_exp;
reg signed [9:0] C_eff_exp;

always @ (*)
begin 
    if (A_is_normal)
    A_eff_exp = $signed({2'b00, exp_A}) - 10'sd127;
    else if (A_is_subnormal)
    A_eff_exp = -10'sd126;
    else
    A_eff_exp = 10'sd0;
end

always @ (*)
begin 
    if (B_is_normal)
    B_eff_exp = $signed({2'b00, exp_B}) - 10'sd127;
    else if (B_is_subnormal)
    B_eff_exp = -10'sd126;
    else
    B_eff_exp = 10'sd0;
end

always @ (*)
begin 
    if (C_is_normal)
    C_eff_exp = $signed({2'b00, exp_C}) - 10'sd127;
    else if (C_is_subnormal)
    C_eff_exp = -10'sd126;
    else
    C_eff_exp = 10'sd0;
end

//multiplication

wire [47:0] product_result;

assign product_result = significand_A * significand_B;

// sign result

wire product_sign;
wire invalid_inf_plus_opposite_inf;

assign product_sign = sign_A ^ sign_B;
assign invalid_inf_plus_opposite_inf = product_is_inf && C_is_inf && (product_sign != sign_C);


//exact fixed point representation

wire signed [10:0] product_shift_signed;
wire signed [10:0] C_shift_signed;

assign product_shift_signed = $signed(A_eff_exp) + $signed(B_eff_exp) + 11'sd252;
assign C_shift_signed = $signed(C_eff_exp) + 11'sd275;

// exact fixed point without signed

wire [9:0] product_shift;
wire [9:0] C_shift;

assign product_shift = product_shift_signed;
assign C_shift = C_shift_signed;

// 554 bit representation

wire [553:0] product_exact;
wire [553:0] C_exact;

assign product_exact = {{506{1'b0}}, product_result} << product_shift;

assign C_exact = {{530{1'b0}}, significand_C} << C_shift;

//compare magnitude

wire product_greater;
wire C_greater;
wire magnitude_equal;

assign product_greater = (product_exact > C_exact);
assign C_greater = (C_exact > product_exact);
assign magnitude_equal = (product_exact == C_exact);


//Addition / subtraction

wire same_sign;
wire [554:0] arithematic_result;

assign same_sign = (product_sign == sign_C);
assign arithematic_result = same_sign ? ({1'b0, product_exact} + {1'b0, C_exact}) : 
product_greater ? ({1'b0, product_exact} - {1'b0, C_exact}) : ({1'b0, C_exact} - {1'b0, product_exact});

//exact sign 

wire exact_sign;

assign exact_sign = same_sign ? product_sign : product_greater ? product_sign : C_greater ? sign_C : (rounding_mode == 2'b10);

// exact zero detector

wire exact_zero;

assign exact_zero = (arithematic_result == 555'b0);

// normaliation and rounding

integer msb_index;
integer shift_amount;
integer unbiased_exp;
integer exponent_after_rounding;
integer i;
reg guard_bit;
reg round_bit;
reg sticky_bit;
reg round_increment;
reg [24:0] retained;
reg [24:0] rounded_significand;
reg [23:0] final_significand;
reg overflow_to_infinity;
reg [7:0] exponent_field;

always @ (*)
begin 
    Y = 32'b0;
    msb_index = -1;
    shift_amount = 0;
    unbiased_exp = 0;
    exponent_after_rounding = 0;
    guard_bit = 0;
    round_bit = 0;
    sticky_bit = 0;
    round_increment = 1'b0;
    retained = 25'b0;
    rounded_significand = 25'b0;
    final_significand = 24'b0;
    overflow_to_infinity = 1'b0;
    exponent_field = 8'b0;
    invalid = 1'b0;
    divide_by_zero = 1'b0;
    overflow = 1'b0;
    underflow = 1'b0;
    inexact = 1'b0;

    invalid = any_snan || invalid_zero_times_inf || invalid_inf_plus_opposite_inf;

    //special case handling

    if (any_nan || invalid_zero_times_inf || invalid_inf_plus_opposite_inf)
    begin 
        Y = 32'h7FC00000;
    end
    else if (C_is_inf)
    begin 
        Y = {sign_C, 8'hFF, 23'b0};
    end
    else if (product_is_inf)
    begin 
        Y = {product_sign, 8'hFF, 23'b0};
    end
    else if (exact_zero)
    begin 
        Y = {exact_sign, 31'b0};
    end
    else begin

        // find the most significant set bit

        for (i = 0; i < 555; i = i + 1) begin
            if (arithematic_result[i])
                msb_index = i;
        end

        // unbiased exponent

        unbiased_exp = msb_index - 298;

        if (unbiased_exp >= -126)
            shift_amount = msb_index - 23;
        else
            shift_amount = 149;

        // extract retained bits

        retained = arithematic_result >> shift_amount;

        // extract guard, round and sticky bits

        guard_bit = arithematic_result[shift_amount - 1];

        round_bit = arithematic_result[shift_amount - 2];

        sticky_bit = 1'b0;

        for (i = 0; i < 554; i = i + 1) begin
            if (i < (shift_amount - 2))
              sticky_bit = sticky_bit | arithematic_result[i];
        end


        inexact = guard_bit | round_bit | sticky_bit;

        // underflow detection before rounding

        underflow = (unbiased_exp < -126) && inexact;


        // SELECT ROUNDING INCREMENT
        // 00: RNE
        // 01: RTZ
        // 10: RDN
        // 11: RUP

        case (rounding_mode)
            2'b00: begin
                round_increment = guard_bit && (round_bit || sticky_bit || retained[0]);
            end

            2'b01: begin
                round_increment = 1'b0;
            end

            2'b10: begin
                round_increment = exact_sign && inexact;
            end

            2'b11: begin
                round_increment = !exact_sign && inexact;
            end

            default: begin
                round_increment = 1'b0;
            end

        endcase

        rounded_significand = retained + round_increment;

        // normal result packing

        if (unbiased_exp >= -126) begin

            exponent_after_rounding = unbiased_exp;

            if (rounded_significand[24]) begin

                final_significand = rounded_significand[24:1]; exponent_after_rounding = exponent_after_rounding + 1;

            end

            else begin

                final_significand = rounded_significand[23:0];

            end

            // overflow detection

            if (exponent_after_rounding > 127) begin

                overflow = 1'b1;
                inexact = 1'b1;

                overflow_to_infinity = (rounding_mode == 2'b00) || ((rounding_mode == 2'b10) && exact_sign) 
                || ((rounding_mode == 2'b11) && !exact_sign);


                if (overflow_to_infinity) begin

                    Y = {exact_sign, 8'hFF, 23'b0};

                end

                else begin

                    Y = {exact_sign, 8'hFE, 23'h7FFFFF};

                end

            end

                else begin

                exponent_field = exponent_after_rounding + 127;
                Y = {exact_sign,exponent_field,final_significand[22:0]};

                end

        end

        //subnormal result packing

        else begin

            if (rounded_significand[23]) begin

                Y = {exact_sign, 8'd1, 23'b0};

            end

            // subnormal result packing

        else begin

        if (rounded_significand[23]) begin

        // rounded into smallest normal number

         Y = {exact_sign, 8'd1, 23'b0};

        end

        else begin

        Y = {exact_sign, 8'd0, rounded_significand[22:0]};

        end

        end

        end

    end
end

endmodule
