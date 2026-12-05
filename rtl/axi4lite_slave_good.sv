// Corrected reference AXI4-Lite slave.
//
// Architecture: SINGLE OUTSTANDING write and SINGLE OUTSTANDING read.
//   * AW and W are accepted independently, in either order or together.
//   * A write commits on the clock edge where the second of AW/W is accepted;
//     BVALID is high in the following cycle and held until BREADY.
//   * No new AW/W is accepted while BVALID is high.
//   * A read samples storage on the AR handshake edge; RVALID is high in the
//     following cycle and held until RREADY.
//   * Same-cycle write commit and read of the same word returns the OLD value.
//   * Word index >= NUM_WORDS: response SLVERR, no write, RDATA = 0.
//   * AxPROT is not implemented (see README limitations).

`ifndef REGBANK_MODULE
  `define REGBANK_MODULE axi4lite_regbank
`endif

module axi4lite_slave_if #(
  parameter int unsigned NUM_WORDS = 4,
  parameter int unsigned IW = (NUM_WORDS > 1) ? $clog2(NUM_WORDS) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          AWVALID,
  output logic          AWREADY,
  input  logic [31:0]   AWADDR,
  input  logic          WVALID,
  output logic          WREADY,
  input  logic [31:0]   WDATA,
  input  logic [3:0]    WSTRB,
  output logic          BVALID,
  input  logic          BREADY,
  output logic [1:0]    BRESP,
  input  logic          ARVALID,
  output logic          ARREADY,
  input  logic [31:0]   ARADDR,
  output logic          RVALID,
  input  logic          RREADY,
  output logic [31:0]   RDATA,
  output logic [1:0]    RRESP,
  // storage side
  output logic          wr_en,
  output logic [IW-1:0] wr_idx,
  output logic [31:0]   wr_data,
  output logic [3:0]    wr_strb,
  output logic [IW-1:0] rd_idx,
  input  logic [31:0]   rd_data
);
  localparam logic [1:0] OKAY = 2'b00, SLVERR = 2'b10;

  logic        aw_pend, w_pend;
  logic [31:0] awaddr_q, wdata_q;
  logic [3:0]  wstrb_q;

  assign AWREADY = ARESETn && !aw_pend && !BVALID;
  assign WREADY  = ARESETn && !w_pend  && !BVALID;
  assign ARREADY = ARESETn && !RVALID;

  wire aw_fire = AWVALID && AWREADY;
  wire w_fire  = WVALID  && WREADY;
  wire b_fire  = BVALID  && BREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire r_fire  = RVALID  && RREADY;

  wire do_write = (aw_pend || aw_fire) && (w_pend || w_fire) && !BVALID;

  logic [31:0] wr_addr;
  logic        wr_hit, rd_hit;
  assign wr_addr = aw_pend ? awaddr_q : AWADDR;
  assign wr_data = w_pend  ? wdata_q  : WDATA;
  assign wr_strb = w_pend  ? wstrb_q  : WSTRB;

  axi4lite_addr_decoder #(.NUM_WORDS(NUM_WORDS)) u_wdec (.addr(wr_addr), .hit(wr_hit), .idx(wr_idx));
  axi4lite_addr_decoder #(.NUM_WORDS(NUM_WORDS)) u_rdec (.addr(ARADDR),  .hit(rd_hit), .idx(rd_idx));

  assign wr_en = do_write && wr_hit;

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      aw_pend <= 1'b0; w_pend <= 1'b0;
      awaddr_q <= '0;  wdata_q <= '0; wstrb_q <= '0;
      BVALID <= 1'b0;  BRESP <= OKAY;
      RVALID <= 1'b0;  RRESP <= OKAY; RDATA <= '0;
    end else begin
      if (aw_fire) awaddr_q <= AWADDR;
      if (w_fire)  begin wdata_q <= WDATA; wstrb_q <= WSTRB; end

      if (do_write) begin
        aw_pend <= 1'b0;
        w_pend  <= 1'b0;
        BVALID  <= 1'b1;
        BRESP   <= wr_hit ? OKAY : SLVERR;
      end else begin
        if (aw_fire) aw_pend <= 1'b1;
        if (w_fire)  w_pend  <= 1'b1;
        if (b_fire)  BVALID  <= 1'b0;
      end

      if (ar_fire) begin
        RVALID <= 1'b1;
        RDATA  <= rd_hit ? rd_data : 32'h0;
        RRESP  <= rd_hit ? OKAY : SLVERR;
      end else if (r_fire) begin
        RVALID <= 1'b0;
      end
    end
  end
endmodule

module axi4lite_slave_good #(
  parameter int unsigned NUM_REGS = 4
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
  localparam int unsigned IW = (NUM_REGS > 1) ? $clog2(NUM_REGS) : 1;
  logic          wr_en;
  logic [IW-1:0] wr_idx, rd_idx;
  logic [31:0]   wr_data, rd_data;
  logic [3:0]    wr_strb;

  axi4lite_slave_if #(.NUM_WORDS(NUM_REGS)) u_if (.*);
  `REGBANK_MODULE   #(.NUM_REGS(NUM_REGS))  u_regs (.*);
endmodule
