// Only four events survive: write accepted / completed, read accepted /
// completed. Nothing here looks at VALID without READY.
module txn_abstraction (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire b_fire = BVALID && BREADY, ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;

  logic aw_h, w_h, wr_open, rd_open;
  wire  wr_accepted  = (aw_h || aw_fire) && (w_h || w_fire);
  wire  wr_completed = b_fire;
  wire  rd_accepted  = ar_fire;
  wire  rd_completed = r_fire;

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; wr_open <= 0; rd_open <= 0; end
    else begin
      aw_h <= wr_accepted ? 1'b0 : (aw_h || aw_fire);
      w_h  <= wr_accepted ? 1'b0 : (w_h  || w_fire);
      wr_open <= wr_accepted || (wr_open && !wr_completed);
      rd_open <= rd_accepted || (rd_open && !rd_completed);
    end

  a_txn_wr_order:  assert property (disable iff (!ARESETn) wr_completed |-> wr_open);
  a_txn_rd_order:  assert property (disable iff (!ARESETn) rd_completed |-> rd_open);
  a_txn_wr_single: assert property (disable iff (!ARESETn) wr_accepted |-> !wr_open);
  a_txn_rd_single: assert property (disable iff (!ARESETn) rd_accepted |-> !rd_open);
  c_txn_wr: cover property (disable iff (!ARESETn) wr_completed);
  c_txn_rd: cover property (disable iff (!ARESETn) rd_completed);
endmodule

bind axi4lite_fpv_top txn_abstraction u_txn (.*);
