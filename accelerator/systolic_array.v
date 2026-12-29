module systolic_array #(
    parameter N = 4
) (
    input  wire clk,
    input  wire rst,
    input  wire en,
    input  wire clear,
    input  wire [N*8-1:0]    a_in,
    input  wire [N*8-1:0]    b_in,
    output wire [N*N*32-1:0] acc_out
);
    wire [N*(N+1)*8-1:0] a_h;
    wire [(N+1)*N*8-1:0] b_v;

    genvar i, j;
    generate
        
        for (i = 0; i < N; i = i + 1) begin : a_edge
            assign a_h[(i*(N+1)+0)*8 +: 8] = a_in[i*8 +: 8];
        end
      
        for (j = 0; j < N; j = j + 1) begin : b_edge
            assign b_v[(0*N+j)*8 +: 8] = b_in[j*8 +: 8];
        end
        
        for (i = 0; i < N; i = i + 1) begin : row
            for (j = 0; j < N; j = j + 1) begin : col
                pe u_pe (
                    .clk   (clk),
                    .rst   (rst),
                    .en    (en),
                    .clear (clear),
                    .a_in  (a_h[(i*(N+1)+j)*8 +: 8]),
                    .b_in  (b_v[(i*N+j)*8 +: 8]),
                    .a_out (a_h[(i*(N+1)+j+1)*8 +: 8]),
                    .b_out (b_v[((i+1)*N+j)*8 +: 8]),
                    .acc   (acc_out[(i*N+j)*32 +: 32])
                );
            end
        end
    endgenerate
endmodule
