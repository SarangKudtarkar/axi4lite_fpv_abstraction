// Bug 18: BVALID generated prematurely
// Violated assertion : a_b_requires_w   (expected: counterexample)
// Root cause         : response raised on AW alone
// Counterexample     : AW only, BVALID high
// Corrected behaviour: require both halves  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : abstract counter of halves cannot prove it
module bug18_bvalid_premature (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(18)) u_buggy (.*);
endmodule
