// Behavioural replacement for axi4lite_regbank: exactly ONE register is kept
// (tracked_idx, a symbolic constant); every other read is arbitrary.
// tracked_idx and free_data are intentionally undriven: the formal tool treats
// them as free signals (a simulator would not).
module axi4lite_regbank_abstract #(
  parameter int unsigned NUM_REGS = 4,
  parameter int unsigned IW = (NUM_REGS > 1) ? $clog2(NUM_REGS) : 1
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
  logic [IW-1:0] tracked_idx;   // free, held stable by assumption
  logic [31:0]   free_data;     // free every cycle
  logic [31:0]   tracked_q;

  am_tracked_stable: assume property (@(posedge ACLK) 1'b1 |=> $stable(tracked_idx));

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) tracked_q <= '0;
    else if (wr_en && wr_idx == tracked_idx)
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) tracked_q[b*8 +: 8] <= wr_data[b*8 +: 8];

  assign rd_data = (rd_idx == tracked_idx) ? tracked_q : free_data;
endmodule
