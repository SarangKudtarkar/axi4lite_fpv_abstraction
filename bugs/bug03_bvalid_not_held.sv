// Bug 03: BVALID deasserted before BREADY
// Violated assertion : a_bvalid_hold   (expected: counterexample)
// Root cause         : BVALID is a one-cycle pulse
// Counterexample     : BREADY low in the BVALID cycle, BVALID falls
// Corrected behaviour: hold BVALID until b_fire  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : hidden at transaction level and by BREADY over-constraint
module bug03_bvalid_not_held (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(3)) u_buggy (.*);
endmodule
