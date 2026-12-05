module axi4lite_reset_properties (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  // No "disable iff" here: these describe behaviour DURING reset.
  a_rst_bvalid: assert property (!ARESETn |-> !BVALID);
  a_rst_rvalid: assert property (!ARESETn |-> !RVALID);
  // Design contract (AXI does not require READY low in reset)
  a_rst_ready:  assert property (!ARESETn |-> !AWREADY && !WREADY && !ARREADY);
  // First cycle out of reset: nothing outstanding may survive
  a_rst_exit:   assert property ($rose(ARESETn) |-> !BVALID && !RVALID);
endmodule
