// Processing Element (PE) — one cell of the systolic array.
//
// Each PE owns one output element C[i][j] and keeps adding into it.
// A-values enter from the left and leave to the right.
// B-values enter from the top and leave at the bottom.
//
// TODO (Sahil): implement the always block below.
//
// Behaviour, on each rising clock edge:
//   1. If rst is 1:        acc = 0, a_out = 0, b_out = 0.
//   2. Else if clear is 1: acc = 0. (a_out/b_out still forward, see 4.)
//   3. Else if en is 1:    acc = acc + (a_in * b_in).
//   4. If en is 1:         a_out = a_in, b_out = b_in.
//      (Forwarding registers: the neighbour PE sees these values
//       on the NEXT cycle, which is what makes data move step by step.)
//
// Watch out: a_in and b_in are signed. The product of two signed
// 8-bit numbers needs 16 bits, and acc is 32 bits. Verilog will
// get the sign wrong if you are not careful — this is the classic trap.

module pe (
    input  wire        clk,
    input  wire        rst,     // synchronous reset, active high
    input  wire        en,      // 1 = this PE works this cycle
    input  wire        clear,   // 1 = set accumulator to 0
    input  wire signed [7:0]  a_in,
    input  wire signed [7:0]  b_in,
    output reg  signed [7:0]  a_out,
    output reg  signed [7:0]  b_out,
    output reg  signed [31:0] acc
);
 always@(posedge clk) begin
  if(rst==1) begin
   acc<=0;
   a_out<=0;
   b_out<=0;
  end else begin
   if(clear==1) begin
    acc<=0;
   end
   else if (en==1) begin
    acc<=acc+(a_in*b_in);
   end
   if (en==1) begin
    a_out<=a_in;
    b_out<=b_in;
   end  
  end
 end
endmodule
    