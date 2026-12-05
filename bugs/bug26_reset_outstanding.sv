// Bug 26: Outstanding transaction mishandled during reset
// Violated assertion : a_b_requires_aw   (expected: counterexample)
// Root cause         : aw_pend not cleared by reset
// Counterexample     : AW accepted, reset, W alone gets a response
// Corrected behaviour: reset clears all transaction state  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs a free mid-run reset
module bug26_reset_outstanding (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(26)) u_buggy (.*);
endmodule
