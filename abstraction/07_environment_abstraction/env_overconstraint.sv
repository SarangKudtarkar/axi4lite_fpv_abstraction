// DELIBERATELY WRONG assumptions. Never include this in a sign-off run.
module env_overconstraint (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
`ifdef OVERCONSTRAIN_BREADY
  // "the master is always ready" - removes all B backpressure
  am_bad_bready: assume property (disable iff (!ARESETn) BVALID |-> BREADY);
`endif
`ifdef OVERCONSTRAIN_AWW
  // "address and data always come together"
  am_bad_aww: assume property (disable iff (!ARESETn) AWVALID == WVALID);
`endif
  // Covers that expose the over-constraint
  c_env_b_backpressure: cover property (disable iff (!ARESETn) BVALID && !BREADY);
  c_env_aw_before_w:    cover property (disable iff (!ARESETn) AWVALID && AWREADY && !WVALID);
endmodule

bind axi4lite_fpv_top env_overconstraint u_oc (.*);
