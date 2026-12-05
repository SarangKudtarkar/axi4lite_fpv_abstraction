// Bug 19: Missing B response
// Violated assertion : a_wr_bounded   (expected: counterexample)
// Root cause         : no response for zero-strobe writes
// Counterexample     : WSTRB=0000 write never answered
// Corrected behaviour: respond to every accepted write  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : invisible to safety-only transaction properties
module bug19_b_missing (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(19)) u_buggy (.*);
endmodule
