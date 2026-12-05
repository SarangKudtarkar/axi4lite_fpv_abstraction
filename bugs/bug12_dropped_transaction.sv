// Bug 12: Transaction dropped under backpressure
// Violated assertion : a_wr_bounded   (expected: counterexample)
// Root cause         : W beat accepted during a stalled read is discarded
// Counterexample     : RVALID stalled, W accepted, never any B
// Corrected behaviour: store every accepted beat  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible: counters
module bug12_dropped_transaction (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(12)) u_buggy (.*);
endmodule
