// Bug 02: Assumes AW and W arrive together
// Violated assertion : a_wr_bounded   (expected: counterexample)
// Root cause         : write commits only when aw_fire and w_fire coincide
// Counterexample     : AW alone then W alone: both accepted, never any B
// Corrected behaviour: buffer each half and commit when both are held  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : hidden by over-constraint AWVALID==WVALID
module bug02_aw_w_ordering (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(2)) u_buggy (.*);
endmodule
