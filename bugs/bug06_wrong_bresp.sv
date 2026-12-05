// Bug 06: Incorrect BRESP
// Violated assertion : a_bresp_correct   (expected: counterexample)
// Root cause         : partial-strobe writes answered SLVERR
// Counterexample     : supported address, WSTRB=0001, BRESP=SLVERR
// Corrected behaviour: BRESP depends on address decode only  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs response relation; lost if response block is cut
module bug06_wrong_bresp (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(6)) u_buggy (.*);
endmodule
