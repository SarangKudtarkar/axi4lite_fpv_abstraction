// Bug 05: Incorrect address decoding between write and read
// Violated assertion : a_sym_rdata   (expected: counterexample)
// Root cause         : write index taken from address bits [4:3]
// Counterexample     : write word 1, read word 1, old value returned
// Corrected behaviour: both paths decode bits [3:2]  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs exact data and address; data classes may miss it
module bug05_read_write_address_mismatch (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(5)) u_buggy (.*);
endmodule
