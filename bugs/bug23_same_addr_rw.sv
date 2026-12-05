// Bug 23: Same-address read/write mishandled
// Violated assertion : a_sym_rdata   (expected: counterexample)
// Root cause         : read forwards raw WDATA ignoring strobes
// Counterexample     : partial write and read of same word on one edge
// Corrected behaviour: return the pre-write value  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs symbolic address and data
module bug23_same_addr_rw (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(23)) u_buggy (.*);
endmodule
