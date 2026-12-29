`timescale 1ns/1ps
module tb_array;
    reg clk = 0, rst = 0, en = 0, clear = 0;
    reg [15:0] a_in = 0;        
    systolic_array #(.N(2)) dut (
        .clk(clk), .rst(rst), .en(en), .clear(clear),
        .a_in(a_in), .b_in(b_in), .acc_out(acc_out)
    );

    always #5 clk = ~clk;

    task step(input signed [7:0] a0, input signed [7:0] a1,
              input signed [7:0] b0, input signed [7:0] b1);
        begin
            a_in = {a1, a0};
            b_in = {b1, b0};
            @(posedge clk); #1;
            $display("  acc: C00=%0d C01=%0d C10=%0d C11=%0d",
                     $signed(acc_out[31:0]),   $signed(acc_out[63:32]),
                     $signed(acc_out[95:64]),  $signed(acc_out[127:96]));
        end
    endtask

    initial begin
        $dumpfile("tb_array.vcd");
        $dumpvars(0, tb_array);

        rst = 1; en = 0;
        @(posedge clk); #1;
        rst = 0; en = 1;

        $display("cycle 0:"); step(1, 0, 5, 0);
        $display("cycle 1:"); step(2, 3, 7, 6);
        $display("cycle 2:"); step(0, 4, 0, 8);
        $display("cycle 3:"); step(0, 0, 0, 0);

        if ($signed(acc_out[31:0])   == 19 &&
            $signed(acc_out[63:32])  == 22 &&
            $signed(acc_out[95:64])  == 43 &&
            $signed(acc_out[127:96]) == 50)
            $display("ARRAY TEST PASSED: C = [19 22; 43 50]");
        else
            $display("ARRAY TEST FAILED");
        $finish;
    end
endmodule
