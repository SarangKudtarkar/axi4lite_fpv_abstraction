// Bug 07: Incorrect RDATA
// Violated assertion : a_sym_rdata   (expected: counterexample)
// Root cause         : read index has bit 0 inverted
// Counterexample     : write word 0, read word 0, word 1 returned
// Corrected behaviour: read the decoded word  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : may survive data-class abstraction
module bug07_wrong_rdata (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(7)) u_buggy (.*);
endmodule
