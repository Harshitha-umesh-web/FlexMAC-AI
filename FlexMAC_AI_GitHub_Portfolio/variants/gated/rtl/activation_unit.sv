`timescale 1ns/1ps

module activation_unit #(
    parameter int ACC_W = 18,
    parameter int OUT_W = 8
)(
    input  logic signed [ACC_W-1:0] acc_in,
    input  logic                    relu_en,

    output logic signed [OUT_W-1:0] data_out
);

    localparam logic signed [ACC_W-1:0] MAX_INT8 = 127;
    localparam logic signed [ACC_W-1:0] MIN_INT8 = -128;

    always_comb begin

        // --------------------------------------------------
        // ReLU + saturation mode
        // --------------------------------------------------
        if (relu_en) begin

            if (acc_in < 0)
                data_out = 8'sd0;

            else if (acc_in > MAX_INT8)
                data_out = 8'sd127;

            else
                data_out = acc_in[OUT_W-1:0];

        end

        // --------------------------------------------------
        // Signed INT8 saturation mode
        // --------------------------------------------------
        else begin

            if (acc_in > MAX_INT8)
                data_out = 8'sd127;

            else if (acc_in < MIN_INT8)
                data_out = -8'sd128;

            else
                data_out = acc_in[OUT_W-1:0];

        end

    end

endmodule
