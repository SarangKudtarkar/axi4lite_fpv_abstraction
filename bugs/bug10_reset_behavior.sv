// Bug 10: Incorrect reset behaviour
// Violated assertion : a_rst_bvalid   (expected: counterexample)
// Root cause         : BVALID reset value is 1
// Counterexample     : during reset BVALID is high
// Corrected behaviour: clear BVALID in reset  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : invisible if reset is only applied initially and not checked
module bug10_reset_behavior (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(10)) u_buggy (.*);
endmodule
