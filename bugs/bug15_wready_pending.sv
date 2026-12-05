// Bug 15: Incorrect WREADY: stays high while data is pending
// Violated assertion : a_w_single   (expected: counterexample)
// Root cause         : WREADY ignores w_pend
// Counterexample     : two W beats accepted before AW
// Corrected behaviour: WREADY = !w_pend && !BVALID  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible: protocol, counters
module bug15_wready_pending (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(15)) u_buggy (.*);
endmodule
