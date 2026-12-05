// Bug 14: Incorrect VALID/READY accounting
// Violated assertion : a_r_requires_ar   (expected: counterexample)
// Root cause         : response generated from ARVALID without ARREADY
// Counterexample     : ARVALID held during r_fire (ARREADY low) produces another R
// Corrected behaviour: count only ARVALID && ARREADY  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : hidden if the environment forbids back-to-back AR
module bug14_handshake_without_ready (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(14)) u_buggy (.*);
endmodule
