// Bug 27: Outstanding counter off by one
// Violated assertion : a_ar_single   (expected: counterexample)
// Root cause         : up to two reads admitted instead of one
// Counterexample     : second AR accepted while first R pending
// Corrected behaviour: ARREADY only with zero outstanding  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible: counters
module bug27_counter_off_by_one (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(27)) u_buggy (.*);
endmodule
