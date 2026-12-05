module axi4lite_coverage (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY, b_fire = BVALID && BREADY;
  wire ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;
  logic        aw_h, w_h, rd_h, wrote;
  logic [31:0] last_wa;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; rd_h <= 0; wrote <= 0; last_wa <= '0; end
    else begin
      aw_h <= !b_fire && (aw_h || aw_fire);
      w_h  <= !b_fire && (w_h  || w_fire);
      rd_h <= ar_fire || (rd_h && !r_fire);
      if (aw_fire) last_wa <= AWADDR;
      if (b_fire && BRESP == 2'b00) wrote <= 1;
    end
  logic busy_q;                       // deliberately NOT reset
  always_ff @(posedge ACLK) busy_q <= aw_h || w_h || rd_h;

  c_aw_hs:        cover property (disable iff (!ARESETn) aw_fire);
  c_w_hs:         cover property (disable iff (!ARESETn) w_fire);
  c_aw_before_w:  cover property (disable iff (!ARESETn) aw_h && !w_h && w_fire);
  c_w_before_aw:  cover property (disable iff (!ARESETn) w_h && !aw_h && aw_fire);
  c_aw_w_same:    cover property (disable iff (!ARESETn) aw_fire && w_fire);
  c_b_resp:       cover property (disable iff (!ARESETn) b_fire);
  c_b_stall:      cover property (disable iff (!ARESETn) BVALID && !BREADY);
  c_ar_hs:        cover property (disable iff (!ARESETn) ar_fire);
  c_r_resp:       cover property (disable iff (!ARESETn) r_fire);
  c_r_stall:      cover property (disable iff (!ARESETn) RVALID && !RREADY);
  c_raw:          cover property (disable iff (!ARESETn) wrote && ar_fire && ARADDR == last_wa);
  c_partial_wr:   cover property (disable iff (!ARESETn) w_fire && WSTRB != 4'h0 && WSTRB != 4'hF);
  c_simul_rw:     cover property (disable iff (!ARESETn) ar_fire && w_fire);
  c_reset_idle:        cover property ($fell(ARESETn) && !busy_q);
  c_reset_outstanding: cover property ($fell(ARESETn) && busy_q);

`ifndef VERILATOR
 `ifdef COV_NAIVE
  // The textbook-looking property. FALSE for a legal slave (W may be late),
  // yet it "passes" if AWVALID never occurs.
  a_vac_naive: assert property (disable iff (!ARESETn) AWVALID && AWREADY |-> ##[1:5] BVALID);
 `endif
  // Correct version: counted from the edge where BOTH halves are held.
  a_resp_after_pair: assert property (disable iff (!ARESETn)
    (aw_h || aw_fire) && (w_h || w_fire) && !BVALID |-> ##[1:5] BVALID);
`endif
`ifdef VACUITY_DEMO
  am_vac_no_aw: assume property (!AWVALID);   // antecedent can never occur
`endif
endmodule

bind axi4lite_fpv_top axi4lite_coverage u_cov (.*);
