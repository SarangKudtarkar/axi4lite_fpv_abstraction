// Bug 17: W accepted but AW dropped
// Violated assertion : a_wr_bounded   (expected: counterexample)
// Root cause         : AW arriving after W is not recorded
// Counterexample     : W, later AW, no B
// Corrected behaviour: commit when the second half arrives  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : looks legal in a grouped FSM
module bug17_aw_dropped (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(17)) u_buggy (.*);
endmodule
