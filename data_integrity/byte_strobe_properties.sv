module byte_strobe_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  logic [31:0] ref_data, exp_rdata;
  logic        chk_read, sel_commit;
  logic [3:0]  commit_strb;
  axi4lite_ref_model u_ref (.aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
    .ar_fire(ARVALID && ARREADY), .r_fire(RVALID && RREADY), .*);

  for (genvar i = 0; i < 4; i++) begin : g_lane
    a_lane: assert property (disable iff (!ARESETn)
      RVALID && chk_read |-> RDATA[i*8 +: 8] == exp_rdata[i*8 +: 8]);
  end

  logic [3:0] last_strb;
  logic       have_wr, rd_after;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin last_strb <= '0; have_wr <= 0; rd_after <= 0; end
    else begin
      if (sel_commit) begin last_strb <= commit_strb; have_wr <= 1; end
      if (ARVALID && ARREADY) rd_after <= have_wr && ARADDR[31:2] == sym_addr[31:2];
    end
  wire seen = RVALID && chk_read && rd_after;
  c_strb_full:    cover property (disable iff (!ARESETn) seen && last_strb == 4'b1111);
  c_strb_partial: cover property (disable iff (!ARESETn) seen && last_strb == 4'b0011);
  c_strb_single:  cover property (disable iff (!ARESETn) seen && last_strb == 4'b0100);
  c_strb_multi:   cover property (disable iff (!ARESETn) seen && last_strb == 4'b1010);
  c_strb_zero:    cover property (disable iff (!ARESETn) seen && last_strb == 4'b0000);
endmodule

bind axi4lite_fpv_top byte_strobe_properties u_strb (.*);
