// Bug 20: Incorrect RRESP
// Violated assertion : a_rresp_correct   (expected: counterexample)
// Root cause         : last register answers SLVERR
// Counterexample     : read word 3 returns SLVERR
// Corrected behaviour: RRESP depends on decode hit  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs exact address
module bug20_wrong_rresp (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(20)) u_buggy (.*);
endmodule
