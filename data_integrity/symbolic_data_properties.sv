module symbolic_data_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  localparam int unsigned NUM_REGS = 4;

  // Symbolic constant: any legal word address, fixed for the whole trace.
  am_sym_stable: assume property (1'b1 |=> $stable(sym_addr));
  am_sym_legal:  assume property (sym_addr[1:0] == 2'b00 && sym_addr[31:2] < 30'(NUM_REGS));
  // Write address, data, strobe and read address are unconstrained.

  logic [31:0] ref_data, exp_rdata;
  logic        chk_read, sel_commit;
  logic [3:0]  commit_strb;
  axi4lite_ref_model u_ref (.aw_fire(AWVALID && AWREADY), .w_fire(WVALID && WREADY),
    .ar_fire(ARVALID && ARREADY), .r_fire(RVALID && RREADY), .*);

  a_sym_rdata:     assert property (disable iff (!ARESETn) RVALID && chk_read |-> RDATA == exp_rdata);
  a_sym_rresp:     assert property (disable iff (!ARESETn) RVALID && chk_read |-> RRESP == 2'b00);
  a_sym_stall:     assert property (disable iff (!ARESETn) RVALID && chk_read && !RREADY |=> $stable(RDATA));

  logic wrote_sym, wrote_other_after;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin wrote_sym <= 0; wrote_other_after <= 0; end
    else begin
      if (sel_commit) wrote_sym <= 1;
      if (wrote_sym && AWVALID && AWREADY && AWADDR[31:2] != sym_addr[31:2]) wrote_other_after <= 1;
    end
  c_sym_raw:          cover property (disable iff (!ARESETn) wrote_sym && RVALID && chk_read && RDATA != 32'h0);
  c_sym_other_addr:   cover property (disable iff (!ARESETn) wrote_other_after && RVALID && chk_read);
  c_sym_read_stalled: cover property (disable iff (!ARESETn) RVALID && chk_read && !RREADY);
  c_sym_rw_same_edge: cover property (disable iff (!ARESETn) sel_commit && ARVALID && ARREADY && ARADDR[31:2] == sym_addr[31:2]);
endmodule

bind axi4lite_fpv_top symbolic_data_properties u_data (.*);
