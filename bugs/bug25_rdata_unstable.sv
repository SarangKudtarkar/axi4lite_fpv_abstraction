// Bug 25: Response payload changes during backpressure
// Violated assertion : a_rdata_stable   (expected: counterexample)
// Root cause         : RDATA follows live storage while RVALID
// Counterexample     : read stalled while the same word is written
// Corrected behaviour: register RDATA at AR handshake  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : hidden at transaction level if restored
module bug25_rdata_unstable (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(25)) u_buggy (.*);
endmodule
