// Bug 22: Read-after-write corruption
// Violated assertion : a_sym_rdata   (expected: counterexample)
// Root cause         : storage updated one cycle after the B handshake
// Counterexample     : AR right after b_fire returns old value
// Corrected behaviour: commit no later than the response  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs cycle accuracy
module bug22_read_after_write (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(22)) u_buggy (.*);
endmodule
