`ifndef FP_MAX_LAT
  `define FP_MAX_LAT 2
`endif
module fp_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  localparam int unsigned CW = 4;
  localparam logic [3:0] MAX_LAT = `FP_MAX_LAT;

  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY, b_fire = BVALID && BREADY;
  wire ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;

  logic [CW-1:0] aw_acc, w_acc, wr_asm, b_done, ar_acc, r_done;
  logic [2:0]    aw_out, w_out, ar_out;
  logic          pair_open, wr_assemble;
  logic [3:0]    wr_wait, rd_wait;

  fp_counter #(.CW(CW)) u_cnt (.bvalid(BVALID), .rvalid(RVALID), .*);

  // ---- BOUNDED progress (safety): VALID within MAX_LAT cycles -------------
  a_wr_bounded: assert property (disable iff (!ARESETn) pair_open && !BVALID |-> wr_wait < MAX_LAT);
  a_rd_bounded: assert property (disable iff (!ARESETn) ar_out != 0 && !RVALID |-> rd_wait < MAX_LAT);

  // ---- no premature / unrequested response --------------------------------
  a_b_needs_pair: assert property (disable iff (!ARESETn) BVALID |-> pair_open);
  a_r_needs_req:  assert property (disable iff (!ARESETn) RVALID |-> ar_out != 0);

  // ---- no duplicate response (single outstanding) -------------------------
  a_no_dup_b: assert property (disable iff (!ARESETn) b_fire |=> !BVALID);
  a_no_dup_r: assert property (disable iff (!ARESETn) r_fire |=> !RVALID);

  // ---- no lost transaction: conservation between counters -----------------
  a_wr_conserve: assert property (disable iff (!ARESETn) CW'(wr_asm - b_done) == CW'(pair_open));
  a_rd_conserve: assert property (disable iff (!ARESETn) CW'(ar_acc - r_done) == CW'(ar_out));

  // ---- counter health: outstanding limits, no overflow/underflow ----------
  a_aw_out_bound: assert property (disable iff (!ARESETn) aw_out <= 3'd1);
  a_w_out_bound:  assert property (disable iff (!ARESETn) w_out  <= 3'd1);
  a_ar_out_bound: assert property (disable iff (!ARESETn) ar_out <= 3'd1);

  // ---- covers -------------------------------------------------------------
  c_fp_aw_then_w:  cover property (disable iff (!ARESETn) aw_out != 0 && w_out == 0 && w_fire);
  c_fp_w_then_aw:  cover property (disable iff (!ARESETn) w_out != 0 && aw_out == 0 && aw_fire);
  c_fp_aw_with_w:  cover property (disable iff (!ARESETn) aw_fire && w_fire);
  c_fp_b_stall:    cover property (disable iff (!ARESETn) BVALID && !BREADY);
  c_fp_r_stall:    cover property (disable iff (!ARESETn) RVALID && !RREADY);
  c_fp_wrap:       cover property (disable iff (!ARESETn) b_done == 4'hF && b_fire);
  c_fp_simul_inc_dec: cover property (disable iff (!ARESETn) ar_fire && b_fire);

`ifdef FPV_LIVENESS
  // ---- UNBOUNDED progress (liveness). Fairness is about the MASTER only. ---
 `ifndef FP_NO_BREADY_FAIRNESS
  am_fair_bready: assume property (disable iff (!ARESETn) BVALID |-> s_eventually BREADY);
 `endif
  am_fair_rready: assume property (disable iff (!ARESETn) RVALID |-> s_eventually RREADY);
  am_fair_wdata:  assume property (disable iff (!ARESETn) aw_out != 0 && w_out == 0 |-> s_eventually WVALID);
  am_fair_waddr:  assume property (disable iff (!ARESETn) w_out != 0 && aw_out == 0 |-> s_eventually AWVALID);

  a_live_bvalid:    assert property (disable iff (!ARESETn) pair_open  |-> s_eventually BVALID);
  a_live_bdone:     assert property (disable iff (!ARESETn) pair_open  |-> s_eventually b_fire);
  a_live_aw_to_b:   assert property (disable iff (!ARESETn) aw_out != 0 |-> s_eventually b_fire);
  a_live_w_to_b:    assert property (disable iff (!ARESETn) w_out  != 0 |-> s_eventually b_fire);
  a_live_ar_to_r:   assert property (disable iff (!ARESETn) ar_out != 0 |-> s_eventually r_fire);
  a_live_aw_accept: assert property (disable iff (!ARESETn) AWVALID |-> s_eventually AWREADY);
  a_live_w_accept:  assert property (disable iff (!ARESETn) WVALID  |-> s_eventually WREADY);
  a_live_ar_accept: assert property (disable iff (!ARESETn) ARVALID |-> s_eventually ARREADY);
`endif
endmodule

bind axi4lite_fpv_top fp_properties u_fp (.*);
