// Directed test of the full accelerator, N=4.
//   A = [ 1  2  3  4]    B = identity    =>    C = A
//       [ 5  6  7  8]
//       [-1 -2 -3 -4]
//       [10 20 30 40]
// The output ready signal is deliberately dropped for some cycles
// (backpressure), so stall_cycles should be greater than 0, while
// compute_cycles should be exactly 10.
//
// Run: iverilog -o sim_top pe.v systolic_array.v accelerator.v tb_top.v
//      vvp sim_top
`timescale 1ns/1ps
module tb_top;
    reg clk = 0, rst = 1;
    reg in_valid = 0;
    wire in_ready;
    reg [31:0] in_data = 0;
    wire out_valid;
    reg out_ready = 1;
    wire [127:0] out_data;
    wire busy, done;
    wire [31:0] total_cycles, compute_cycles, stall_cycles;

    accelerator #(.N(4)) dut (
        .clk(clk), .rst(rst),
        .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data),
        .out_valid(out_valid), .out_ready(out_ready), .out_data(out_data),
        .busy(busy), .done(done),
        .total_cycles(total_cycles), .compute_cycles(compute_cycles),
        .stall_cycles(stall_cycles)
    );

    always #5 clk = ~clk;

    // Backpressure pattern: ready, ready, not-ready, repeating.
    integer cycle = 0;
    always @(posedge clk) begin
        cycle <= cycle + 1;
        out_ready <= (cycle % 3 != 2);
    end

    // Capture output rows whenever a transfer happens.
    reg [127:0] got [0:3];
    integer got_count = 0;
    always @(posedge clk) begin
        if (out_valid && out_ready) begin
            got[got_count] <= out_data;
            got_count <= got_count + 1;
            $display("  out row %0d: %0d %0d %0d %0d", got_count,
                     $signed(out_data[31:0]),   $signed(out_data[63:32]),
                     $signed(out_data[95:64]),  $signed(out_data[127:96]));
        end
    end

    task send_row(input signed [7:0] v0, input signed [7:0] v1,
                  input signed [7:0] v2, input signed [7:0] v3);
        begin
            in_data = {v3, v2, v1, v0};
            in_valid = 1;
            @(posedge clk);
            while (!in_ready) @(posedge clk);
            #1 in_valid = 0;
        end
    endtask

    integer errors;
    initial begin
        $dumpfile("tb_top.vcd");
        $dumpvars(0, tb_top);
        repeat (2) @(posedge clk);
        #1 rst = 0;
        wait (in_ready);   // controller has reached LOAD

        // A rows
        send_row(1, 2, 3, 4);
        send_row(5, 6, 7, 8);
        send_row(-1, -2, -3, -4);
        send_row(10, 20, 30, 40);
        // B rows (identity)
        send_row(1, 0, 0, 0);
        send_row(0, 1, 0, 0);
        send_row(0, 0, 1, 0);
        send_row(0, 0, 0, 1);

        wait (done);
        @(posedge clk); #1;

        errors = 0;
        if (got_count != 4) errors = errors + 1;
        if ($signed(got[0][31:0]) !== 1   || $signed(got[0][127:96]) !== 4)   errors = errors + 1;
        if ($signed(got[1][31:0]) !== 5   || $signed(got[1][127:96]) !== 8)   errors = errors + 1;
        if ($signed(got[2][31:0]) !== -1  || $signed(got[2][127:96]) !== -4)  errors = errors + 1;
        if ($signed(got[3][31:0]) !== 10  || $signed(got[3][127:96]) !== 40)  errors = errors + 1;
        if (compute_cycles !== 10) errors = errors + 1;

        $display("counters: total=%0d compute=%0d stall=%0d",
                 total_cycles, compute_cycles, stall_cycles);
        if (errors == 0)
            $display("TOP TEST PASSED");
        else
            $display("TOP TEST FAILED (%0d errors)", errors);
        $finish;
    end

    initial begin
        #100000;
        $display("TOP TEST FAILED: timeout");
        $finish;
    end
endmodule
