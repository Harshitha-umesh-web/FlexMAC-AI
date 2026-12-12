`timescale 1ns/1ps

module tb_power_activity;

    logic clk;
    logic rst_n;

    logic write_en;
    logic matrix_sel;
    logic [3:0] index;
    logic signed [7:0] data_in;

    logic start;
    logic relu_en;

    logic [1:0] byte_sel;
    logic read_status;

    logic [7:0] data_out;

    logic busy;
    logic done;

    integer sparse_mode;
    integer run_num;

    string vcd_name;


    // ==================================================
    // DUT
    // ==================================================

    flexmac_top dut (
        .clk         (clk),
        .rst_n       (rst_n),

        .write_en    (write_en),
        .matrix_sel  (matrix_sel),
        .index       (index),
        .data_in     (data_in),

        .start       (start),
        .relu_en     (relu_en),

        .byte_sel    (byte_sel),
        .read_status (read_status),

        .data_out    (data_out),

        .busy        (busy),
        .done        (done)
    );


    // ==================================================
    // 100 MHz clock
    // ==================================================

    initial begin

        clk = 1'b0;

        forever #5 clk = ~clk;

    end


    // ==================================================
    // Write one matrix element
    // ==================================================

    task automatic write_value(
        input bit matrix,
        input integer element_index,
        input integer signed value
    );

        begin

            @(negedge clk);

            matrix_sel = matrix;
            index      = element_index[3:0];
            data_in    = value;
            write_en   = 1'b1;

            @(negedge clk);

            write_en   = 1'b0;

        end

    endtask


    // ==================================================
    // Load dense matrices
    //
    // All operands are non-zero.
    // Expected skip count = 0
    // ==================================================

    task automatic load_dense;

        begin

            // Matrix A

            write_value(0,  0,  1);
            write_value(0,  1,  2);
            write_value(0,  2,  3);
            write_value(0,  3,  4);

            write_value(0,  4,  5);
            write_value(0,  5,  6);
            write_value(0,  6,  7);
            write_value(0,  7,  8);

            write_value(0,  8, -1);
            write_value(0,  9,  2);
            write_value(0, 10, -3);
            write_value(0, 11,  4);

            write_value(0, 12,  2);
            write_value(0, 13, -2);
            write_value(0, 14,  1);
            write_value(0, 15,  3);


            // Matrix B

            write_value(1,  0,  1);
            write_value(1,  1,  2);
            write_value(1,  2,  1);
            write_value(1,  3,  1);

            write_value(1,  4,  2);
            write_value(1,  5,  1);
            write_value(1,  6,  3);
            write_value(1,  7, -1);

            write_value(1,  8,  1);
            write_value(1,  9, -2);
            write_value(1, 10,  2);
            write_value(1, 11,  2);

            write_value(1, 12,  3);
            write_value(1, 13,  1);
            write_value(1, 14, -1);
            write_value(1, 15,  2);

        end

    endtask


    // ==================================================
    // Load highly sparse matrices
    //
    // Only four useful MAC operations remain.
    // Expected skip count = 60/64
    // ==================================================

    task automatic load_sparse;

        integer idx;

        begin

            // First explicitly clear A and B

            for (idx = 0; idx < 16; idx = idx + 1)
                write_value(0, idx, 0);

            for (idx = 0; idx < 16; idx = idx + 1)
                write_value(1, idx, 0);


            // Matrix A non-zero values

            write_value(0,  1,  2);
            write_value(0,  4,  3);
            write_value(0, 10, -4);
            write_value(0, 15,  5);


            // Matrix B non-zero values

            write_value(1,  0,  4);
            write_value(1,  6,  6);
            write_value(1,  9, -3);
            write_value(1, 15,  2);

        end

    endtask


    // ==================================================
    // Perform one accelerator run
    // ==================================================

    task automatic run_accelerator;

        begin

            @(negedge clk);

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;


            wait(done === 1'b1);

            @(posedge clk);

        end

    endtask


    // ==================================================
    // MAIN TEST
    // ==================================================

    initial begin

        rst_n       = 1'b0;

        write_en    = 1'b0;
        matrix_sel  = 1'b0;

        index       = 4'd0;
        data_in     = 8'd0;

        start       = 1'b0;
        relu_en     = 1'b1;

        byte_sel    = 2'b11;
        read_status = 1'b0;


        // --------------------------------------------------
        // Select dense or sparse mode using:
        //
        // +SPARSE=0
        // +SPARSE=1
        // --------------------------------------------------

        if (!$value$plusargs(
            "SPARSE=%d",
            sparse_mode
        ))
            sparse_mode = 0;


        if (sparse_mode == 1)
            vcd_name =
                "../../results/power/sparse_compute.vcd";
        else
            vcd_name =
                "../../results/power/dense_compute.vcd";


        // --------------------------------------------------
        // Set up VCD
        //
        // Dump entire DUT hierarchy but keep recording OFF
        // while matrices are being loaded.
        // --------------------------------------------------

        $dumpfile(vcd_name);

        $dumpvars(
            0,
            dut
        );

        $dumpoff;


        // --------------------------------------------------
        // Reset
        // --------------------------------------------------

        repeat (3) @(posedge clk);

        rst_n = 1'b1;

        repeat (2) @(posedge clk);


        // --------------------------------------------------
        // Load workload BEFORE power capture
        // --------------------------------------------------

        if (sparse_mode == 1) begin

            $display("");
            $display(
                "Loading SPARSE power workload..."
            );

            load_sparse();

        end

        else begin

            $display("");
            $display(
                "Loading DENSE power workload..."
            );

            load_dense();

        end


        // --------------------------------------------------
        // Begin activity recording
        //
        // Run the same computation 20 times so the power
        // activity file contains enough switching events.
        // --------------------------------------------------

        @(negedge clk);

        $dumpon;


        for (
            run_num = 0;
            run_num < 20;
            run_num = run_num + 1
        ) begin

            run_accelerator();

        end


        @(negedge clk);

        $dumpoff;
        $dumpflush;


        // --------------------------------------------------
        // Report final skip count
        // --------------------------------------------------

        $display("");
        $display(
            "=============================================="
        );

        if (sparse_mode == 1)
            $display(
                "SPARSE POWER ACTIVITY COMPLETE"
            );
        else
            $display(
                "DENSE POWER ACTIVITY COMPLETE"
            );


        $display(
            "Final skip_count = %0d",
            dut.skip_count
        );

        $display(
            "VCD file = %s",
            vcd_name
        );

        $display(
            "=============================================="
        );

        $display("");


        $finish;

    end

endmodule
