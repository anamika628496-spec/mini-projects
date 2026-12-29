// Top level: controller + valid/ready streaming + cycle counters.
//
// How one job runs, in order:
//   IDLE    : waiting. Moves to LOAD automatically.
//   LOAD    : accepts 2N rows on the input stream. First N rows are
//             A (row 0 first), next N rows are B. One row per
//             transfer, N signed 8-bit values packed per row:
//             value k of a row sits in bits [k*8 +: 8].
//   COMPUTE : feeds the array with skewing for 3N-2 cycles.
//             Row i of A starts i cycles late, column j of B
//             starts j cycles late.
//   OUTPUT  : sends N rows of C on the output stream, row 0 first.
//             Each row packs N signed 32-bit values:
//             value k sits in bits [k*32 +: 32]. The row is held
//             stable while out_valid=1 and out_ready=0.
//   DONE    : one cycle, done=1. Then back to IDLE for the next job.
//
// Counters (measured by the hardware itself, reset each job):
//   total_cycles   : cycles spent in LOAD + COMPUTE + OUTPUT
//   compute_cycles : cycles spent in COMPUTE (should be 3N-2)
//   stall_cycles   : cycles wasted waiting: input not valid during
//                    LOAD, or output not accepted during OUTPUT

module accelerator #(
    parameter N = 4
) (
    input  wire clk,
    input  wire rst,
    // Input stream (rows of A, then rows of B)
    input  wire              in_valid,
    output wire              in_ready,
    input  wire [N*8-1:0]    in_data,
    // Output stream (rows of C)
    output wire              out_valid,
    input  wire              out_ready,
    output reg  [N*32-1:0]   out_data,
    // Status and counters
    output wire              busy,
    output wire              done,
    output reg  [31:0]       total_cycles,
    output reg  [31:0]       compute_cycles,
    output reg  [31:0]       stall_cycles
);
    localparam IDLE = 0, LOAD = 1, COMPUTE = 2, OUTPUT = 3, DONE = 4;
    reg [2:0] state;

    reg [N*N*8-1:0] a_store;   // A[i][k] at bits [(i*N+k)*8 +: 8]
    reg [N*N*8-1:0] b_store;   // B[k][j] at bits [(k*N+j)*8 +: 8]

    reg [31:0] load_count;     // 0 .. 2N-1
    reg [31:0] comp_cycle;     // 0 .. 3N-3
    reg [31:0] out_count;      // 0 .. N-1

    wire [N*N*32-1:0] acc_out;
    reg  [N*8-1:0]    a_edge;
    reg  [N*8-1:0]    b_edge;

    assign in_ready  = (state == LOAD);
    assign out_valid = (state == OUTPUT);
    assign busy      = (state != IDLE);
    assign done      = (state == DONE);

    systolic_array #(.N(N)) u_array (
        .clk(clk), .rst(rst),
        .en(state == COMPUTE),
        .clear(state == LOAD),
        .a_in(a_edge), .b_in(b_edge),
        .acc_out(acc_out)
    );

    // Skewed feeding: during compute cycle t, row i must present
    // A[i][t-i] (or 0 before it starts / after it ends), and
    // column j must present B[t-j][j].
    integer i, j, k;
    always @* begin
        a_edge = 0;
        b_edge = 0;
        for (i = 0; i < N; i = i + 1) begin
            k = comp_cycle - i;
            if (k >= 0 && k < N)
                a_edge[i*8 +: 8] = a_store[(i*N+k)*8 +: 8];
        end
        for (j = 0; j < N; j = j + 1) begin
            k = comp_cycle - j;
            if (k >= 0 && k < N)
                b_edge[j*8 +: 8] = b_store[(k*N+j)*8 +: 8];
        end
    end

    // Output row: C[out_count][0..N-1] from the accumulators.
    integer m;
    always @* begin
        out_data = 0;
        for (m = 0; m < N; m = m + 1)
            out_data[m*32 +: 32] = acc_out[(out_count*N+m)*32 +: 32];
    end

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            load_count <= 0; comp_cycle <= 0; out_count <= 0;
            total_cycles <= 0; compute_cycles <= 0; stall_cycles <= 0;
        end else begin
            case (state)
                IDLE: begin
                    load_count <= 0; comp_cycle <= 0; out_count <= 0;
                    total_cycles <= 0; compute_cycles <= 0; stall_cycles <= 0;
                    state <= LOAD;
                end
                LOAD: begin
                    total_cycles <= total_cycles + 1;
                    if (in_valid && in_ready) begin
                        if (load_count < N)
                            a_store[load_count*N*8 +: N*8] <= in_data;
                        else
                            b_store[(load_count-N)*N*8 +: N*8] <= in_data;
                        if (load_count == 2*N-1) begin
                            comp_cycle <= 0;
                            state <= COMPUTE;
                        end else
                            load_count <= load_count + 1;
                    end else
                        stall_cycles <= stall_cycles + 1;
                end
                COMPUTE: begin
                    total_cycles <= total_cycles + 1;
                    compute_cycles <= compute_cycles + 1;
                    if (comp_cycle == 3*N-3) begin
                        out_count <= 0;
                        state <= OUTPUT;
                    end else
                        comp_cycle <= comp_cycle + 1;
                end
                OUTPUT: begin
                    total_cycles <= total_cycles + 1;
                    if (out_valid && out_ready) begin
                        if (out_count == N-1)
                            state <= DONE;
                        else
                            out_count <= out_count + 1;
                    end else
                        stall_cycles <= stall_cycles + 1;
                end
                DONE: state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule
