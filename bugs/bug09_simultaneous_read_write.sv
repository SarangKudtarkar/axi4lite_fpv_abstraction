// Bug 09: Simultaneous read/write: read response dropped
// Violated assertion : a_rd_bounded   (expected: counterexample)
// Root cause         : RVALID not set when a write commits on the AR edge
// Counterexample     : AR accepted on a write-commit edge, no R ever
// Corrected behaviour: read and write paths are independent  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible: counters
module bug09_simultaneous_read_write (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(9)) u_buggy (.*);
endmodule
