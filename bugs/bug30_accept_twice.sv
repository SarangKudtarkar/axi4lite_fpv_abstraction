// Bug 30: One read request served twice
// Violated assertion : a_no_dup_r   (expected: counterexample)
// Root cause         : request replayed after the first R handshake
// Counterexample     : one AR, two R handshakes
// Corrected behaviour: one response per AR handshake  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible: counters
module bug30_accept_twice (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(30)) u_buggy (.*);
endmodule
