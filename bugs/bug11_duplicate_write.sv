// Bug 11: Duplicate B response
// Violated assertion : a_no_dup_b   (expected: counterexample)
// Root cause         : B response replayed once after b_fire
// Counterexample     : one write, two B handshakes
// Corrected behaviour: clear BVALID on b_fire  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible: counters, transaction level
module bug11_duplicate_write (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(11)) u_buggy (.*);
endmodule
