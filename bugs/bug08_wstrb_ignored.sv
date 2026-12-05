// Bug 08: WSTRB ignored
// Violated assertion : a_sym_rdata   (expected: counterexample)
// Root cause         : all four lanes always written
// Counterexample     : WSTRB=0000 changes the register
// Corrected behaviour: write only strobed lanes  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs exact bytes
module bug08_wstrb_ignored (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(8)) u_buggy (.*);
endmodule
