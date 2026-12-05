module mem_top (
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

  axi4lite_slave_memory u_dut (
    .ACLK, .ARESETn,
    .AWVALID, .AWREADY, .AWADDR, .WVALID, .WREADY, .WDATA, .WSTRB,
    .BVALID, .BREADY, .BRESP, .ARVALID, .ARREADY, .ARADDR,
    .RVALID, .RREADY, .RDATA, .RRESP);

  axi4lite_master_assumptions u_env (.*);
  mem_props                   u_mem (.*);
endmodule
