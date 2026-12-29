`timescale 1ns/1ps
module tb_regression;
    parameter N = 4;
    parameter TESTS = 100;

    reg clk = 0, rst = 1;
    reg in_valid = 0;
    wire in_ready;
    reg [N*8-1:0] in_data = 0;
    wire out_valid;
    reg out_ready = 1;
    wire [N*32-1:0] out_data;
    wire busy, done;
    wire [31:0] total_cycles, compute_cycles, stall_cycles;

    accelerator #(.N(N)) dut (
        .clk(clk), .rst(rst),
        .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data),
        .out_valid(out_valid), .out_ready(out_ready), .out_data(out_data),
        .busy(busy), .done(done),
        .total_cycles(total_cycles), .compute_cycles(compute_cycles),
        .stall_cycles(stall_cycles)
    );

    always #5 clk = ~clk;

    
    integer seed = 32'h12345678;
    always @(negedge clk)
        out_ready <= (($random(seed) % 4) != 0);

    reg signed [7:0]  A [0:N*N-1];
    reg signed [7:0]  B [0:N*N-1];
    reg signed [31:0] Cexp [0:N*N-1];
    reg signed [31:0] Cgot [0:N*N-1];
    integer got_rows = 0;
    integer m;
    always @(posedge clk) begin
        if (out_valid && out_ready) begin
            for (m = 0; m < N; m = m + 1)
                Cgot[got_rows*N+m] <= $signed(out_data[m*32 +: 32]);
            got_rows <= got_rows + 1;
        end
    end

    function signed [7:0] rand_byte;
        input dummy;
        integer r;
        begin
            r = $random(seed) % 256;
            if (r < 0) r = r + 256;
            rand_byte = r - 128;
        end
    endfunction

    task send_row(input integer which, input integer row);
        integer k;
        begin
            
            if (($random(seed) % 4) == 0) @(negedge clk);
            @(negedge clk);
            for (k = 0; k < N; k = k + 1)
                in_data[k*8 +: 8] = (which == 0) ? A[row*N+k] : B[row*N+k];
            in_valid = 1;
            while (!in_ready) @(negedge clk);
            @(posedge clk);         
            @(negedge clk);
            in_valid = 0;
        end
    endtask

    integer i, j, k, t;
    integer pass_count = 0, fail_count = 0;
    integer errors;

    task run_one(input integer test_id);
        begin
           
            for (i = 0; i < N; i = i + 1)
                for (j = 0; j < N; j = j + 1) begin
                    Cexp[i*N+j] = 0;
                    for (k = 0; k < N; k = k + 1)
                        Cexp[i*N+j] = Cexp[i*N+j] + A[i*N+k] * B[k*N+j];
                end

            rst = 1; in_valid = 0; got_rows = 0;
            repeat (2) @(posedge clk);
            @(negedge clk) rst = 0;

            for (i = 0; i < N; i = i + 1) send_row(0, i);
            for (i = 0; i < N; i = i + 1) send_row(1, i);

            wait (done);
            @(posedge clk); #1;

            errors = 0;
            if (got_rows != N) errors = errors + 1;
            for (i = 0; i < N*N; i = i + 1)
                if (Cgot[i] !== Cexp[i]) errors = errors + 1;
            if (compute_cycles !== 3*N-2) errors = errors + 1;

            if (errors == 0)
                pass_count = pass_count + 1;
            else begin
                fail_count = fail_count + 1;
                $display("FAIL test %0d (errors=%0d, got_rows=%0d, compute=%0d)",
                         test_id, errors, got_rows, compute_cycles);
            end
        end
    endtask

    initial begin
        
        for (i = 0; i < N*N; i = i + 1) begin A[i] = 0; B[i] = rand_byte(0); end
        run_one(0);
   
        for (i = 0; i < N; i = i + 1)
            for (j = 0; j < N; j = j + 1) begin
                A[i*N+j] = rand_byte(0);
                B[i*N+j] = (i == j) ? 1 : 0;
            end
        run_one(1);
        
        for (i = 0; i < N*N; i = i + 1) begin A[i] = -128; B[i] = 127; end
        run_one(2);
       
        for (i = 0; i < N*N; i = i + 1) begin A[i] = -128; B[i] = -128; end
        run_one(3);

        
        for (t = 0; t < TESTS; t = t + 1) begin
            for (i = 0; i < N*N; i = i + 1) begin
                A[i] = rand_byte(0);
                B[i] = rand_byte(0);
            end
            run_one(100 + t);
        end

        $display("REGRESSION N=%0d: %0d passed, %0d failed (4 directed + %0d random)",
                 N, pass_count, fail_count, TESTS);
        if (fail_count == 0)
            $display("REGRESSION PASSED");
        else
            $display("REGRESSION FAILED");
        $finish;
    end

    initial begin
        #5000000;
        $display("REGRESSION FAILED: timeout");
        $finish;
    end
endmodule
