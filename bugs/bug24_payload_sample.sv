// Bug 24: Payload changes during VALID backpressure corrupt the buffer
// Violated assertion : a_sym_rdata   (expected: counterexample)
// Root cause         : W buffer follows WVALID without WREADY
// Counterexample     : W buffered, next W waits, AW arrives, newer data written
// Corrected behaviour: sample payload only on handshake  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : needs exact data
module bug24_payload_sample (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(24)) u_buggy (.*);
endmodule
