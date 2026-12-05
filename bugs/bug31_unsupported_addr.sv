// Bug 31: Incorrect unsupported-address handling
// Violated assertion : a_bresp_correct   (expected: counterexample)
// Root cause         : decoder ignores upper address bits
// Counterexample     : write to 0x10 aliases word 0 and returns OKAY
// Corrected behaviour: full-width range check, SLVERR  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : hidden if addresses are constrained to the legal range
module bug31_unsupported_addr (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(31)) u_buggy (.*);
endmodule
