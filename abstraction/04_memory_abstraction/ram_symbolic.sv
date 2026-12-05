// Symbolic-address memory: one word stored exactly (address chosen freely by
// the tool), all other words arbitrary. Contents are not reset, like the RAM.
module axi4lite_ram_symbolic #(
  parameter int unsigned DEPTH = 256,
  parameter int unsigned IW = (DEPTH > 1) ? $clog2(DEPTH) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          wr_en,
  input  logic [IW-1:0] wr_idx,
  input  logic [31:0]   wr_data,
  input  logic [3:0]    wr_strb,
  input  logic [IW-1:0] rd_idx,
  output logic [31:0]   rd_data
);
  logic [IW-1:0] tracked_idx;   // free symbolic constant
  logic [31:0]   free_data;     // free
  logic [31:0]   word_q;        // no reset: arbitrary until written

  am_tracked_stable: assume property (@(posedge ACLK) 1'b1 |=> $stable(tracked_idx));

  always_ff @(posedge ACLK)
    if (ARESETn && wr_en && wr_idx == tracked_idx)
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) word_q[b*8 +: 8] <= wr_data[b*8 +: 8];

  assign rd_data = (rd_idx == tracked_idx) ? word_q : free_data;
endmodule
