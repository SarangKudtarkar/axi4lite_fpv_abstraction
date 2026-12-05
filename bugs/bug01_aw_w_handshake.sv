// Bug 01: Incorrect AWREADY: stays high while an address is pending
// Violated assertion : a_aw_single   (expected: counterexample)
// Root cause         : AWREADY ignores aw_pend
// Counterexample     : AW accepted, no W yet, second AW accepted and overwrites the first
// Corrected behaviour: AWREADY = !aw_pend && !BVALID  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : visible: protocol, counters
module bug01_aw_w_handshake (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(1)) u_buggy (.*);
endmodule
