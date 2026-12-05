// Bug 04: RVALID deasserted before RREADY
// Violated assertion : a_rvalid_hold   (expected: counterexample)
// Root cause         : RVALID is a one-cycle pulse
// Counterexample     : RREADY low in the RVALID cycle, RVALID falls
// Corrected behaviour: hold RVALID until r_fire  (see rtl/axi4lite_slave_good.sv)
// Abstraction note   : hidden at transaction level
module bug04_rvalid_not_held (
  input  logic        ACLK,    input  logic        ARESETn,
  input  logic        AWVALID, output logic        AWREADY, input  logic [31:0] AWADDR,
  input  logic        WVALID,  output logic        WREADY,  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,  input  logic        BREADY,  output logic [1:0]  BRESP,
  input  logic        ARVALID, output logic        ARREADY, input  logic [31:0] ARADDR,
  output logic        RVALID,  input  logic        RREADY,  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  axi4lite_slave_buggy #(.BUG(4)) u_buggy (.*);
endmodule
