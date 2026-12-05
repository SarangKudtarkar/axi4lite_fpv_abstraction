// AXI4-Lite slave backed by a word memory. The array is NOT reset: contents are
// unknown until written (this is deliberate, see abstraction/04).
`ifndef MEM_DEPTH
  `define MEM_DEPTH 256
`endif
`ifndef RAM_MODULE
  `define RAM_MODULE axi4lite_ram
`endif

module axi4lite_ram #(
  parameter int unsigned DEPTH = 256,
  parameter int unsigned IW = (DEPTH > 1) ? $clog2(DEPTH) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          wr_en,
  input  logic [IW-1:0] wr_idx,
  input  logic [31:0]   wr_data,
  input  logic [3:0]    wr_strb,
  input  logic [IW-1:0] rd_idx,
  output logic [31:0]   rd_data
);
  logic [31:0] mem [DEPTH];

  always_ff @(posedge ACLK) begin
    if (ARESETn && wr_en)
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) mem[wr_idx][b*8 +: 8] <= wr_data[b*8 +: 8];
  end

  assign rd_data = mem[rd_idx];
endmodule

module axi4lite_slave_memory #(
  parameter int unsigned DEPTH = `MEM_DEPTH   // power of two
) (
  input  logic        ACLK,
  input  logic        ARESETn,
  input  logic        AWVALID,
  output logic        AWREADY,
  input  logic [31:0] AWADDR,
  input  logic        WVALID,
  output logic        WREADY,
  input  logic [31:0] WDATA,
  input  logic [3:0]  WSTRB,
  output logic        BVALID,
  input  logic        BREADY,
  output logic [1:0]  BRESP,
  input  logic        ARVALID,
  output logic        ARREADY,
  input  logic [31:0] ARADDR,
  output logic        RVALID,
  input  logic        RREADY,
  output logic [31:0] RDATA,
  output logic [1:0]  RRESP
);
  localparam int unsigned IW = (DEPTH > 1) ? $clog2(DEPTH) : 1;
  logic          wr_en;
  logic [IW-1:0] wr_idx, rd_idx;
  logic [31:0]   wr_data, rd_data;
  logic [3:0]    wr_strb;

  axi4lite_slave_if #(.NUM_WORDS(DEPTH)) u_if (.*);
  `RAM_MODULE       #(.DEPTH(DEPTH))     u_ram (.*);
endmodule
