// Bug 13: RVALID without AR
// Violated assertion : a_r_requires_ar   (expected: counterexample)
// Root cause         : a write commit also raises RVALID
// Counterexample     : write with no read, RVALID rises
// Corrected behaviour: only AR handshake raises RVALID  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible at transaction level
module bug13_response_without_request (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(13)) u_buggy (.*);
endmodule
