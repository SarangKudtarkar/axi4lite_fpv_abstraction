// Bug 21: Incorrect byte-lane update
// Violated assertion : a_sym_rdata   (expected: counterexample)
// Root cause         : strobe bits applied in reverse order
// Counterexample     : WSTRB=0001 updates byte 3
// Corrected behaviour: strobe i controls byte i  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : hidden by data classes for full-word writes
module bug21_byte_lane (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(21)) u_buggy (.*);
endmodule
