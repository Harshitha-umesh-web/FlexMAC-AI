`timescale 1ns/1ps

module mac_pe #(
    parameter int DATA_W = 8,
    parameter int ACC_W  = 2*DATA_W + 2
)(
    input  logic                         clk,
    input  logic                         rst_n,
    input  logic                         clear,
    input  logic                         en,

    input  logic signed [DATA_W-1:0]     a,
    input  logic signed [DATA_W-1:0]     b,

    output logic signed [ACC_W-1:0]      acc,
    output logic                         zero_skip
);

    logic signed [DATA_W-1:0] a_gated;
    logic signed [DATA_W-1:0] b_gated;

    logic signed [(2*DATA_W)-1:0] product;


    // Sparsity-aware zero detection and operand gating
    always_comb begin

        zero_skip = 1'b0;

        a_gated = '0;
        b_gated = '0;

        if (en) begin

            if ((a == '0) || (b == '0)) begin

                zero_skip = 1'b1;

            end
            else begin

                a_gated = a;
                b_gated = b;

            end

        end

    end


    // Signed multiplication
    always_comb begin

        product = a_gated * b_gated;

    end


    // Accumulator
    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            acc <= '0;

        end
        else if (clear) begin

            acc <= '0;

        end
        else if (en && !zero_skip) begin

            acc <= acc +
                   {{(ACC_W-(2*DATA_W)){product[(2*DATA_W)-1]}},
                    product};

        end

    end

endmodule
