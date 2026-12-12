`timescale 1ns/1ps

module tb_hw_golden;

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


    integer A [0:15];
    integer B [0:15];

    integer EXPECT_RAW  [0:15];
    integer EXPECT_SAT  [0:15];
    integer EXPECT_RELU [0:15];

    integer expected_skip;


    integer fd;
    integer scan_status;

    integer num_tests;
    integer case_id;

    integer t;
    integer i;

    integer actual_raw;
    integer actual_activation;
    integer actual_skip;

    integer passed_cases;
    integer failed_cases;
    integer total_errors;

    logic case_ok;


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
    // Clock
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
    // Load full A and B matrices
    // ==================================================

    task automatic load_matrices;

        integer idx;

        begin

            for (idx = 0; idx < 16; idx = idx + 1) begin

                write_value(
                    1'b0,
                    idx,
                    A[idx]
                );

            end


            for (idx = 0; idx < 16; idx = idx + 1) begin

                write_value(
                    1'b1,
                    idx,
                    B[idx]
                );

            end

        end

    endtask


    // ==================================================
    // Read raw 24-bit sign-extended result
    // ==================================================

    task automatic read_raw_result(
        input integer element_index,
        output integer signed value
    );

        logic [23:0] raw_temp;

        begin

            index       = element_index[3:0];
            read_status = 1'b0;


            byte_sel = 2'b00;
            #1;
            raw_temp[7:0] = data_out;


            byte_sel = 2'b01;
            #1;
            raw_temp[15:8] = data_out;


            byte_sel = 2'b10;
            #1;
            raw_temp[23:16] = data_out;


            value = $signed(raw_temp);

        end

    endtask


    // ==================================================
    // Read activated INT8 result
    // ==================================================

    task automatic read_activation(
        input integer element_index,
        input bit mode,
        output integer signed value
    );

        begin

            index       = element_index[3:0];
            relu_en     = mode;

            read_status = 1'b0;
            byte_sel    = 2'b11;

            #1;

            value = $signed(data_out);

        end

    endtask


    // ==================================================
    // Read skip count
    // ==================================================

    task automatic read_skip_count(
        output integer value
    );

        begin

            read_status = 1'b1;

            #1;

            value = data_out[6:0];

            read_status = 1'b0;

        end

    endtask


    // ==================================================
    // Main
    // ==================================================

    initial begin

        rst_n       = 1'b0;

        write_en    = 1'b0;
        matrix_sel  = 1'b0;

        index       = 4'd0;
        data_in     = 8'd0;

        start       = 1'b0;
        relu_en     = 1'b0;

        byte_sel    = 2'b00;
        read_status = 1'b0;

        passed_cases = 0;
        failed_cases = 0;
        total_errors = 0;


        repeat (3) @(posedge clk);

        rst_n = 1'b1;

        repeat (2) @(posedge clk);


        // --------------------------------------------------
        // Open Python-generated vector file
        // --------------------------------------------------

        fd = $fopen(
            "../../results/python/hw_golden_vectors.txt",
            "r"
        );


        if (fd == 0) begin

            $display(
                "ERROR: Could not open Python golden vector file."
            );

            $finish;

        end


        scan_status = $fscanf(
            fd,
            "%d",
            num_tests
        );


        $display("");
        $display("========================================================");
        $display(" FLEXMAC-AI PYTHON vs HARDWARE VERIFICATION");
        $display("========================================================");

        $display(
            "Golden test cases: %0d",
            num_tests
        );

        $display("");


        // --------------------------------------------------
        // Execute every Python-generated case
        // --------------------------------------------------

        for (t = 0; t < num_tests; t = t + 1) begin

            scan_status = $fscanf(
                fd,
                "%d",
                case_id
            );


            // Matrix A

            for (i = 0; i < 16; i = i + 1)
                scan_status = $fscanf(
                    fd,
                    "%d",
                    A[i]
                );


            // Matrix B

            for (i = 0; i < 16; i = i + 1)
                scan_status = $fscanf(
                    fd,
                    "%d",
                    B[i]
                );


            // Expected raw results

            for (i = 0; i < 16; i = i + 1)
                scan_status = $fscanf(
                    fd,
                    "%d",
                    EXPECT_RAW[i]
                );


            // Expected signed saturation

            for (i = 0; i < 16; i = i + 1)
                scan_status = $fscanf(
                    fd,
                    "%d",
                    EXPECT_SAT[i]
                );


            // Expected ReLU

            for (i = 0; i < 16; i = i + 1)
                scan_status = $fscanf(
                    fd,
                    "%d",
                    EXPECT_RELU[i]
                );


            scan_status = $fscanf(
                fd,
                "%d",
                expected_skip
            );


            case_ok = 1'b1;


            // ----------------------------------------------
            // Load Python-generated matrices into hardware
            // ----------------------------------------------

            load_matrices();


            // ----------------------------------------------
            // Start accelerator
            // ----------------------------------------------

            @(negedge clk);

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;


            wait(done === 1'b1);

            #1;


            // ----------------------------------------------
            // Check raw accumulator outputs
            // ----------------------------------------------

            for (i = 0; i < 16; i = i + 1) begin

                read_raw_result(
                    i,
                    actual_raw
                );


                if (actual_raw !== EXPECT_RAW[i]) begin

                    $display(
                        "[ERROR] CASE=%0d RAW[%0d] expected=%0d actual=%0d",
                        case_id,
                        i,
                        EXPECT_RAW[i],
                        actual_raw
                    );

                    case_ok = 1'b0;
                    total_errors++;

                end

            end


            // ----------------------------------------------
            // Check signed saturation outputs
            // ----------------------------------------------

            for (i = 0; i < 16; i = i + 1) begin

                read_activation(
                    i,
                    1'b0,
                    actual_activation
                );


                if (actual_activation !== EXPECT_SAT[i]) begin

                    $display(
                        "[ERROR] CASE=%0d SAT[%0d] expected=%0d actual=%0d",
                        case_id,
                        i,
                        EXPECT_SAT[i],
                        actual_activation
                    );

                    case_ok = 1'b0;
                    total_errors++;

                end

            end


            // ----------------------------------------------
            // Check ReLU outputs
            // ----------------------------------------------

            for (i = 0; i < 16; i = i + 1) begin

                read_activation(
                    i,
                    1'b1,
                    actual_activation
                );


                if (actual_activation !== EXPECT_RELU[i]) begin

                    $display(
                        "[ERROR] CASE=%0d RELU[%0d] expected=%0d actual=%0d",
                        case_id,
                        i,
                        EXPECT_RELU[i],
                        actual_activation
                    );

                    case_ok = 1'b0;
                    total_errors++;

                end

            end


            // ----------------------------------------------
            // Check hardware skip count
            // ----------------------------------------------

            read_skip_count(
                actual_skip
            );


            if (actual_skip !== expected_skip) begin

                $display(
                    "[ERROR] CASE=%0d SKIPS expected=%0d actual=%0d",
                    case_id,
                    expected_skip,
                    actual_skip
                );

                case_ok = 1'b0;
                total_errors++;

            end


            // ----------------------------------------------
            // Case result
            // ----------------------------------------------

            if (case_ok) begin

                $display(
                    "[PASS] Python golden case %0d  SKIPS=%0d",
                    case_id,
                    actual_skip
                );

                passed_cases++;

            end

            else begin

                $display(
                    "[FAIL] Python golden case %0d",
                    case_id
                );

                failed_cases++;

            end


            @(posedge clk);
            #1;

        end


        $fclose(fd);


        // ==================================================
        // Summary
        // ==================================================

        $display("");
        $display("========================================================");
        $display(" HARDWARE vs SOFTWARE GOLDEN VERIFICATION SUMMARY");
        $display("========================================================");

        $display(
            "Passed Cases : %0d",
            passed_cases
        );

        $display(
            "Failed Cases : %0d",
            failed_cases
        );

        $display(
            "Total Errors : %0d",
            total_errors
        );


        if (
            failed_cases == 0 &&
            total_errors == 0
        ) begin

            $display("");
            $display(
                ">>> FLEXMAC-AI: HARDWARE MATCHES SOFTWARE GOLDEN MODEL <<<"
            );

        end

        else begin

            $display("");
            $display(
                ">>> FLEXMAC-AI: GOLDEN MODEL MISMATCH DETECTED <<<"
            );

        end


        $display(
            "========================================================"
        );

        $display("");


        $finish;

    end

endmodule
