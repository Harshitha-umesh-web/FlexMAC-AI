`timescale 1ns/1ps

module matrix4x4 #(
    parameter int DATA_W = 8,
    parameter int ACC_W  = 2*DATA_W + 2,
    parameter int N      = 4
)(
    input  logic clk,
    input  logic rst_n,
    input  logic start,

    // Matrix A: 16 signed INT8 elements
    input  logic signed [(N*N*DATA_W)-1:0] a_flat,

    // Matrix B: 16 signed INT8 elements
    input  logic signed [(N*N*DATA_W)-1:0] b_flat,

    // Matrix C = A x B
    // 16 signed accumulator outputs
    output wire signed [(N*N*ACC_W)-1:0] c_flat,

    output logic busy,
    output logic done,

    // Maximum possible skipped MACs:
    // 4 x 4 x 4 = 64
    output logic [6:0] skip_count
);


    // ====================================================
    // FSM
    // ====================================================

    typedef enum logic [1:0] {
        IDLE,
        CLEAR_ACC,
        COMPUTE,
        DONE_STATE
    } state_t;

    state_t state;
    state_t next_state;


    // k = 0,1,2,3
    logic [1:0] k_idx;


    // ====================================================
    // MAC control
    // ====================================================

    logic pe_clear;
    logic pe_en;


    // ====================================================
    // Unpacked matrices
    // ====================================================

    wire signed [DATA_W-1:0]
        a_mat [0:N-1][0:N-1];

    wire signed [DATA_W-1:0]
        b_mat [0:N-1][0:N-1];


    // Inputs going into each PE
    logic signed [DATA_W-1:0]
        pe_a [0:N-1][0:N-1];

    logic signed [DATA_W-1:0]
        pe_b [0:N-1][0:N-1];


    // Results from each PE
    wire signed [ACC_W-1:0]
        c_mat [0:N-1][0:N-1];


    // Sparsity indication from each PE
    wire zero_skip [0:N-1][0:N-1];


    // Up to 16 skips can happen in one cycle
    logic [4:0] skips_this_cycle;


    // ====================================================
    // Instantiate 16 sparsity-aware MAC PEs
    // ====================================================

    genvar r;
    genvar c;

    generate

        for (r = 0; r < N; r = r + 1) begin : GEN_ROWS

            for (c = 0; c < N; c = c + 1) begin : GEN_COLS

                localparam int IDX = (r*N) + c;


                // ----------------------------------------
                // Unpack matrix A
                // ----------------------------------------

                assign a_mat[r][c] =
                    $signed(
                        a_flat[(IDX*DATA_W) +: DATA_W]
                    );


                // ----------------------------------------
                // Unpack matrix B
                // ----------------------------------------

                assign b_mat[r][c] =
                    $signed(
                        b_flat[(IDX*DATA_W) +: DATA_W]
                    );


                // ----------------------------------------
                // Pack output matrix C
                // ----------------------------------------

                assign c_flat[(IDX*ACC_W) +: ACC_W] =
                    c_mat[r][c];


                // ----------------------------------------
                // Sparsity-aware MAC Processing Element
                // ----------------------------------------

                mac_pe #(
                    .DATA_W (DATA_W),
                    .ACC_W  (ACC_W)
                ) pe (
                    .clk       (clk),
                    .rst_n     (rst_n),
                    .clear     (pe_clear),
                    .en        (pe_en),

                    .a         (pe_a[r][c]),
                    .b         (pe_b[r][c]),

                    .acc       (c_mat[r][c]),
                    .zero_skip (zero_skip[r][c])
                );

            end

        end

    endgenerate


    // ====================================================
    // Operand routing
    //
    // Matrix multiplication:
    //
    // C(i,j) =
    // A(i,0)B(0,j)
    // +
    // A(i,1)B(1,j)
    // +
    // A(i,2)B(2,j)
    // +
    // A(i,3)B(3,j)
    //
    // During compute cycle k:
    //
    // PE(i,j) receives
    //
    // A(i,k)
    // B(k,j)
    //
    // ====================================================

    always_comb begin

        for (int ri = 0; ri < N; ri = ri + 1) begin

            for (int cj = 0; cj < N; cj = cj + 1) begin

                // Defaults
                pe_a[ri][cj] = '0;
                pe_b[ri][cj] = '0;


                if (state == COMPUTE) begin

                    pe_a[ri][cj] =
                        a_mat[ri][k_idx];

                    pe_b[ri][cj] =
                        b_mat[k_idx][cj];

                end

            end

        end

    end


    // ====================================================
    // FSM combinational logic
    // ====================================================

    always_comb begin

        next_state = state;

        pe_clear = 1'b0;
        pe_en    = 1'b0;

        busy = 1'b0;
        done = 1'b0;


        case (state)


            // --------------------------------------------
            // Wait for start
            // --------------------------------------------

            IDLE: begin

                if (start)
                    next_state = CLEAR_ACC;

            end


            // --------------------------------------------
            // Clear all 16 PE accumulators
            // --------------------------------------------

            CLEAR_ACC: begin

                busy = 1'b1;

                pe_clear = 1'b1;

                next_state = COMPUTE;

            end


            // --------------------------------------------
            // Four matrix accumulation cycles
            //
            // k = 0
            // k = 1
            // k = 2
            // k = 3
            // --------------------------------------------

            COMPUTE: begin

                busy  = 1'b1;
                pe_en = 1'b1;


                if (k_idx == N-1)
                    next_state = DONE_STATE;

            end


            // --------------------------------------------
            // Result ready
            // --------------------------------------------

            DONE_STATE: begin

                done = 1'b1;

                next_state = IDLE;

            end


            default: begin

                next_state = IDLE;

            end

        endcase

    end


    // ====================================================
    // FSM state register
    // ====================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

        end
        else begin

            state <= next_state;

        end

    end


    // ====================================================
    // Matrix multiplication k counter
    //
    // 0 -> 1 -> 2 -> 3
    // ====================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            k_idx <= 2'd0;

        end

        else if (state == CLEAR_ACC) begin

            k_idx <= 2'd0;

        end

        else if (state == COMPUTE) begin

            if (k_idx < N-1)
                k_idx <= k_idx + 1'b1;

        end

        else begin

            k_idx <= 2'd0;

        end

    end


    // ====================================================
    // Count skipped MACs in current compute cycle
    //
    // IMPORTANT:
    // Loop variables are local to this always_comb.
    //
    // This fixes the Xcelium multiple-driver error.
    // ====================================================

    always_comb begin

        skips_this_cycle = 5'd0;


        for (int si = 0; si < N; si = si + 1) begin

            for (int sj = 0; sj < N; sj = sj + 1) begin

                if (zero_skip[si][sj]) begin

                    skips_this_cycle =
                        skips_this_cycle + 1'b1;

                end

            end

        end

    end


    // ====================================================
    // Total sparsity skip counter
    //
    // Maximum:
    //
    // 16 PEs x 4 compute cycles = 64
    //
    // ====================================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            skip_count <= 7'd0;

        end

        else if (state == CLEAR_ACC) begin

            skip_count <= 7'd0;

        end

        else if (state == COMPUTE) begin

            skip_count <=
                skip_count + skips_this_cycle;

        end

    end


endmodule
