`timescale 1ns/1ps

module flexmac_top #(
    parameter int DATA_W = 8,
    parameter int ACC_W  = 18,
    parameter int N      = 4
)(
    input  logic                   clk,
    input  logic                   rst_n,

    // ==================================================
    // Matrix loading interface
    //
    // matrix_sel = 0 -> Matrix A
    // matrix_sel = 1 -> Matrix B
    //
    // index selects element 0...15
    // ==================================================

    input  logic                   write_en,
    input  logic                   matrix_sel,
    input  logic [3:0]             index,
    input  logic signed [7:0]      data_in,

    // ==================================================
    // Compute control
    // ==================================================

    input  logic                   start,

    // Activation mode:
    //
    // relu_en = 0
    //     Signed INT8 saturation
    //     Output range = -128 to +127
    //
    // relu_en = 1
    //     ReLU + saturation
    //     Output range = 0 to +127
    //
    input  logic                   relu_en,

    // ==================================================
    // Result read interface
    //
    // Internal accumulator result = 18 bits
    // Sign extended to 24 bits for raw readback.
    //
    // byte_sel:
    //
    // 00 -> Raw result bits [7:0]
    // 01 -> Raw result bits [15:8]
    // 10 -> Raw result bits [23:16]
    // 11 -> Activated / saturated INT8 result
    //
    // read_status = 1:
    // data_out[6:0] returns skip_count
    // ==================================================

    input  logic [1:0]             byte_sel,
    input  logic                   read_status,

    output logic [7:0]             data_out,

    output logic                   busy,
    output logic                   done
);


    // ==================================================
    // Input matrix storage
    //
    // 16 elements for Matrix A
    // 16 elements for Matrix B
    // Each element = signed INT8
    // ==================================================

    logic signed [DATA_W-1:0] a_reg [0:15];
    logic signed [DATA_W-1:0] b_reg [0:15];


    // ==================================================
    // Internal flattened buses to matrix4x4 core
    // ==================================================

    wire signed [(N*N*DATA_W)-1:0] a_flat;
    wire signed [(N*N*DATA_W)-1:0] b_flat;

    wire signed [(N*N*ACC_W)-1:0]  c_flat;


    // ==================================================
    // Sparsity statistics
    //
    // Maximum possible MAC operations:
    //
    // 16 PEs x 4 compute cycles = 64
    //
    // Therefore 7 bits are sufficient.
    // ==================================================

    wire [6:0] skip_count;


    // ==================================================
    // Start edge detector
    //
    // Converts the external start signal into a
    // single-cycle core_start pulse.
    // ==================================================

    logic start_d;

    wire core_start;


    assign core_start =
        start &&
        !start_d &&
        !busy;


    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n)
            start_d <= 1'b0;

        else
            start_d <= start;

    end


    // ==================================================
    // Input matrix register writes
    //
    // Writes are disabled while accelerator is busy.
    // ==================================================

    integer w;


    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            for (w = 0; w < 16; w = w + 1) begin

                a_reg[w] <= '0;
                b_reg[w] <= '0;

            end

        end

        else if (write_en && !busy) begin

            if (matrix_sel == 1'b0)
                a_reg[index] <= data_in;

            else
                b_reg[index] <= data_in;

        end

    end


    // ==================================================
    // Flatten Matrix A and Matrix B
    //
    // Row-major ordering:
    //
    // index 0  -> [0][0]
    // index 1  -> [0][1]
    // ...
    // index 15 -> [3][3]
    // ==================================================

    genvar g;


    generate

        for (g = 0; g < 16; g = g + 1) begin : PACK_INPUTS

            assign a_flat[(g*DATA_W) +: DATA_W] =
                a_reg[g];

            assign b_flat[(g*DATA_W) +: DATA_W] =
                b_reg[g];

        end

    endgenerate


    // ==================================================
    // Verified 4x4 FlexMAC-AI compute core
    //
    // Contains:
    //
    // 16 parallel sparsity-aware MAC processing elements
    // 4 K-dimension compute cycles
    // zero-operand skip detection
    // skip-count monitoring
    // ==================================================

    matrix4x4 #(
        .DATA_W (DATA_W),
        .ACC_W  (ACC_W),
        .N      (N)
    ) core (
        .clk        (clk),
        .rst_n      (rst_n),

        .start      (core_start),

        .a_flat     (a_flat),
        .b_flat     (b_flat),

        .c_flat     (c_flat),

        .busy       (busy),
        .done       (done),

        .skip_count (skip_count)
    );


    // ==================================================
    // Selected result
    //
    // index chooses one of the 16 output matrix elements.
    // ==================================================

    logic signed [ACC_W-1:0] selected_result;


    // ==================================================
    // Raw result is sign-extended from 18 bits
    // to 24 bits so it can be read as three bytes.
    // ==================================================

    logic signed [23:0] selected_result_ext;


    // ==================================================
    // Activated / saturated INT8 result
    // ==================================================

    logic signed [7:0] activated_result;


    // ==================================================
    // Activation / saturation block
    //
    // relu_en = 0:
    //     clamp result to signed INT8 [-128, +127]
    //
    // relu_en = 1:
    //     ReLU negative values to 0
    //     clamp positive values to +127
    // ==================================================

    activation_unit #(
        .ACC_W (ACC_W),
        .OUT_W (8)
    ) activation (
        .acc_in   (selected_result),
        .relu_en  (relu_en),
        .data_out (activated_result)
    );


    // ==================================================
    // Result selection / output interface
    // ==================================================

    always_comb begin

        // ----------------------------------------------
        // Select one of the sixteen 18-bit accumulators
        // ----------------------------------------------

        selected_result =
            $signed(
                c_flat[(index*ACC_W) +: ACC_W]
            );


        // ----------------------------------------------
        // Sign extend 18-bit accumulator result to
        // 24 bits for byte-wise raw result readout.
        // ----------------------------------------------

        selected_result_ext =
            {
                {(24-ACC_W){selected_result[ACC_W-1]}},
                selected_result
            };


        // ----------------------------------------------
        // Status read mode
        // ----------------------------------------------

        if (read_status) begin

            // bit [6:0] = skipped MAC operations
            // bit [7]   = reserved

            data_out =
                {
                    1'b0,
                    skip_count
                };

        end


        // ----------------------------------------------
        // Matrix result read mode
        // ----------------------------------------------

        else begin

            case (byte_sel)

                // Raw accumulator bits [7:0]

                2'b00:
                    data_out =
                        selected_result_ext[7:0];


                // Raw accumulator bits [15:8]

                2'b01:
                    data_out =
                        selected_result_ext[15:8];


                // Raw accumulator bits [23:16]

                2'b10:
                    data_out =
                        selected_result_ext[23:16];


                // AI activation output

                2'b11:
                    data_out =
                        activated_result;


                default:
                    data_out =
                        8'h00;

            endcase

        end

    end


endmodule
