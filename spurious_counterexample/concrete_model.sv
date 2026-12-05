// Concrete write channel. SP_BUG=1 injects a GENUINE bug (response after AW only).
`ifndef SP_BUG
  `define SP_BUG 0
`endif
module sp_concrete #(parameter bit BUG = `SP_BUG) (
  input  logic ACLK, ARESETn, AWVALID, WVALID, BREADY,
  output logic AWREADY, WREADY, BVALID,
  output logic aw_taken, w_taken, commit
);
  assign AWREADY = ARESETn && !aw_taken && !BVALID;
  assign WREADY  = ARESETn && !w_taken  && !BVALID;
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire have_aw = aw_taken || aw_fire, have_w = w_taken || w_fire;
  assign commit = !BVALID && have_aw && (have_w || BUG);
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_taken <= 0; w_taken <= 0; BVALID <= 0; end
    else begin
      aw_taken <= !commit && have_aw;
      w_taken  <= !commit && have_w;
      BVALID   <= commit || (BVALID && !BREADY);
    end
endmodule

// The property, written against handshakes only, shared by every model.
module sp_observer (
  input logic ACLK, ARESETn, aw_fire, w_fire, b_fire, BVALID
);
  logic seen_aw, seen_w;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin seen_aw <= 0; seen_w <= 0; end
    else begin
      seen_aw <= !b_fire && (seen_aw || aw_fire);
      seen_w  <= !b_fire && (seen_w  || w_fire);
    end
  a_bvalid_needs_both: assert property (@(posedge ACLK) disable iff (!ARESETn) BVALID |-> seen_aw && seen_w);
  c_bvalid:            cover  property (@(posedge ACLK) disable iff (!ARESETn) b_fire);
endmodule

module sp_concrete_top (input logic ACLK, RESETn_tool, AWVALID, WVALID, BREADY);
  wire ARESETn = RESETn_tool;
  logic AWREADY, WREADY, BVALID, aw_taken, w_taken, commit;
  sp_concrete u_c (.*);
  sp_observer u_obs (.ACLK, .ARESETn, .aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
                     .b_fire(BVALID && BREADY), .BVALID);
endmodule
