// Formal harness. RESETn_tool is the reset given to the proof tool;
// mid_reset is a FREE input so reset can strike with transactions outstanding.
// sym_addr is a free signal used as a symbolic constant by the data checkers.
`ifndef DUT_MODULE
  `define DUT_MODULE axi4lite_slave_good
`endif

module axi4lite_fpv_top (
  input logic        ACLK,
  input logic        RESETn_tool,
  input logic        mid_reset,
  input logic        AWVALID,
  input logic [31:0] AWADDR,
  input logic        WVALID,
  input logic [31:0] WDATA,
  input logic [3:0]  WSTRB,
  input logic        BREADY,
  input logic        ARVALID,
  input logic [31:0] ARADDR,
  input logic        RREADY,
  input logic [31:0] sym_addr
);
  wire         ARESETn = RESETn_tool && !mid_reset;
  logic        AWREADY, WREADY, BVALID, ARREADY, RVALID;
  logic [1:0]  BRESP, RRESP;
  logic [31:0] RDATA;

  `DUT_MODULE u_dut (
    .ACLK, .ARESETn,
    .AWVALID, .AWREADY, .AWADDR,
    .WVALID, .WREADY, .WDATA, .WSTRB,
    .BVALID, .BREADY, .BRESP,
    .ARVALID, .ARREADY, .ARADDR,
    .RVALID, .RREADY, .RDATA, .RRESP
  );

  axi4lite_master_assumptions u_env   (.*);
  axi4lite_protocol_sva       u_proto (.*);
  axi4lite_reset_properties   u_rst   (.*);
endmodule
