// Bug 28: Counter overflow loses responses
// Violated assertion : a_bvalid_hold   (expected: counterexample)
// Root cause         : 2-bit pending-B counter without admission limit
// Counterexample     : four writes with BREADY low wrap the count to zero
// Corrected behaviour: limit admission to counter capacity  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : counter abstraction must keep wrap behaviour
module bug28_counter_overflow (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(28)) u_buggy (.*);
endmodule
