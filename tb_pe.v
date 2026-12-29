`timescale 1ns/1ps
module tb_pe;
    reg clk = 0, rst = 0, en = 0, clear = 0;
    reg signed [7:0] a_in = 0, b_in = 0;
    wire signed [7:0] a_out, b_out;
    wire signed [31:0] acc;
    integer errors = 0;

    pe dut (.clk(clk), .rst(rst), .en(en), .clear(clear),
            .a_in(a_in), .b_in(b_in),
            .a_out(a_out), .b_out(b_out), .acc(acc));

    always #5 clk = ~clk;

    task check(input signed [31:0] exp_acc,
               input signed [7:0] exp_a, input signed [7:0] exp_b,
               input [127:0] name);
        begin
            if (acc !== exp_acc || a_out !== exp_a || b_out !== exp_b) begin
                errors = errors + 1;
                $display("FAIL %0s: acc=%0d (exp %0d) a_out=%0d (exp %0d) b_out=%0d (exp %0d)",
                         name, acc, exp_acc, a_out, exp_a, b_out, exp_b);
            end else begin
                $display("PASS %0s: acc=%0d a_out=%0d b_out=%0d", name, acc, a_out, b_out);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_pe.vcd");
        $dumpvars(0, tb_pe);

        // Reset
        rst = 1; en = 1; a_in = 9; b_in = 9;
        @(posedge clk); #1; check(0, 0, 0, "reset wins over en");
        rst = 0;

        // Cycle: 2*3 = 6
        en = 1; a_in = 2; b_in = 3;
        @(posedge clk); #1; check(6, 2, 3, "2*3");

        // Cycle: 6 + (-1*4) = 2
        a_in = -1; b_in = 4;
        @(posedge clk); #1; check(2, -1, 4, "-1*4");

        // Cycle: 2 + (5*0) = 2
        a_in = 5; b_in = 0;
        @(posedge clk); #1; check(2, 5, 0, "5*0");

        // en=0: everything freezes
        en = 0; a_in = 100; b_in = 100;
        @(posedge clk); #1; check(2, 5, 0, "en=0 freeze");

        // clear with en=1: acc resets, forwarding still happens
        en = 1; clear = 1; a_in = 7; b_in = 8;
        @(posedge clk); #1; check(0, 7, 8, "clear+forward");
        clear = 0;

        // Signed extremes: (-128)*(-128) = 16384
        a_in = -128; b_in = -128;
        @(posedge clk); #1; check(16384, -128, -128, "min*min");

        // 16384 + (127 * -128) = 16384 - 16256 = 128
        a_in = 127; b_in = -128;
        @(posedge clk); #1; check(128, 127, -128, "max*min");

        if (errors == 0) $display("ALL PE TESTS PASSED");
        else $display("%0d PE TEST(S) FAILED", errors);
        $finish;
    end
endmodule
