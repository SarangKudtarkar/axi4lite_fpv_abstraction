module blackbox_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  // Provable with a black-boxed register bank: depends on the interface only.
  a_bb_rvalid_after_ar: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY |=> RVALID);
  // NOT safely provable with an arbitrary black box: depends on storage.
  logic never_written;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) never_written <= 1'b1;
    else if (WVALID && WREADY) never_written <= 1'b0;
  a_bb_reset_value: assert property (disable iff (!ARESETn)
    never_written && ARVALID && ARREADY && ARADDR == sym_addr && sym_addr < 32'd16
    |=> RDATA == 32'h0);
endmodule

bind axi4lite_fpv_top blackbox_props u_bb (.*);
