
module pe (
    input  wire        clk,
    input  wire        rst,   
    input  wire        en,     
    input  wire        clear,  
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
    
