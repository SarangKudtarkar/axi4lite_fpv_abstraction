// Counter abstraction: only the NUMBER of accepted halves is remembered.
// READY and the response cycle are free, so the model over-approximates.
module sp_abstract (
  input  logic ACLK, ARESETn, AWVALID, WVALID, BREADY,
  input  logic ready_aw, ready_w, go,
  output logic AWREADY, WREADY, BVALID,
  output logic [1:0] cnt
);
  assign AWREADY = ARESETn && !BVALID && ready_aw;
  assign WREADY  = ARESETn && !BVALID && ready_w;
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire [2:0] sum = 3'(cnt) + 3'(aw_fire) + 3'(w_fire);
  wire [1:0] nxt = (sum > 3'd2) ? 2'd2 : sum[1:0];
  wire commit = !BVALID && nxt != 2'd0 && go;       // which half? forgotten
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin cnt <= '0; BVALID <= 0; end
    else begin
      cnt    <= commit ? 2'd0 : nxt;
      BVALID <= commit || (BVALID && !BREADY);
    end
endmodule

module sp_abstract_top (input logic ACLK, RESETn_tool, AWVALID, WVALID, BREADY, ready_aw, ready_w, go);
  wire ARESETn = RESETn_tool;
  logic AWREADY, WREADY, BVALID;
`ifdef SP_REFINED
  sp_refined u_a (.*);
`else
  logic [1:0] cnt;
  sp_abstract u_a (.*);
`endif
  sp_observer u_obs (.ACLK, .ARESETn, .aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
                     .b_fire(BVALID && BREADY), .BVALID);
endmodule
