// Two modules on purpose:
//   axi4lite_master_assumptions : ONLY assume properties (environment contract)
//   axi4lite_protocol_sva       : ONLY assert properties (slave obligations)

module axi4lite_master_assumptions (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  am_aw_hold: assume property (disable iff (!ARESETn)
    AWVALID && !AWREADY |=> AWVALID && $stable(AWADDR));
  am_w_hold: assume property (disable iff (!ARESETn)
    WVALID && !WREADY |=> WVALID && $stable(WDATA) && $stable(WSTRB));
  am_ar_hold: assume property (disable iff (!ARESETn)
    ARVALID && !ARREADY |=> ARVALID && $stable(ARADDR));
  am_reset_quiet: assume property (
    !ARESETn |-> !AWVALID && !WVALID && !ARVALID);
  // No assumption on BREADY/RREADY, on AW/W ordering, or on addresses.
endmodule

module axi4lite_protocol_sva (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  wire aw_fire = AWVALID && AWREADY;
  wire w_fire  = WVALID  && WREADY;
  wire b_fire  = BVALID  && BREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire r_fire  = RVALID  && RREADY;

  // Accepted-but-not-yet-responded counts, saturating at 0 and 7.
  function automatic logic [2:0] upd(logic [2:0] c, logic inc, logic dec);
    if (inc && !dec && c != 3'd7) return c + 3'd1;
    if (dec && !inc && c != 3'd0) return c - 3'd1;
    return c;
  endfunction

  logic [2:0] aw_out, w_out, ar_out;
  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      aw_out <= '0; w_out <= '0; ar_out <= '0;
    end else begin
      aw_out <= upd(aw_out, aw_fire, b_fire);
      w_out  <= upd(w_out,  w_fire,  b_fire);
      ar_out <= upd(ar_out, ar_fire, r_fire);
    end
  end

  // VALID retention and response payload stability
  a_bvalid_hold:  assert property (disable iff (!ARESETn) BVALID && !BREADY |=> BVALID);
  a_bresp_stable: assert property (disable iff (!ARESETn) BVALID && !BREADY |=> $stable(BRESP));
  a_rvalid_hold:  assert property (disable iff (!ARESETn) RVALID && !RREADY |=> RVALID);
  a_rdata_stable: assert property (disable iff (!ARESETn) RVALID && !RREADY |=> $stable(RDATA));
  a_rresp_stable: assert property (disable iff (!ARESETn) RVALID && !RREADY |=> $stable(RRESP));

  // A response needs its request(s), accepted in an EARLIER cycle
  a_b_requires_aw: assert property (disable iff (!ARESETn) BVALID |-> aw_out != 0);
  a_b_requires_w:  assert property (disable iff (!ARESETn) BVALID |-> w_out  != 0);
  a_r_requires_ar: assert property (disable iff (!ARESETn) RVALID |-> ar_out != 0);

  // Design contract: single outstanding per direction (not an AXI rule)
  a_aw_single: assert property (disable iff (!ARESETn) aw_fire |-> aw_out == 0);
  a_w_single:  assert property (disable iff (!ARESETn) w_fire  |-> w_out  == 0);
  a_ar_single: assert property (disable iff (!ARESETn) ar_fire |-> ar_out == 0);

  // AXI response encodings: EXOKAY is not allowed in AXI4-Lite
  a_bresp_legal: assert property (disable iff (!ARESETn) BVALID |-> BRESP != 2'b01);
  a_rresp_legal: assert property (disable iff (!ARESETn) RVALID |-> RRESP != 2'b01);
endmodule
