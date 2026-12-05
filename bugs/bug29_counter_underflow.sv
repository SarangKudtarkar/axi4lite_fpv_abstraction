// Bug 29: Counter underflow creates responses
// Violated assertion : a_b_requires_aw   (expected: counterexample)
// Root cause         : count decrements on BREADY without BVALID
// Counterexample     : BREADY high while idle, count wraps to 3
// Corrected behaviour: decrement only on b_fire  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : saturating abstract counters hide it
module bug29_counter_underflow (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(29)) u_buggy (.*);
endmodule
