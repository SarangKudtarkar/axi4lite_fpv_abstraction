// Bug-injection variant of the reference slave. NEVER the default DUT.
// Parameter BUG selects one fault (numbers = bugs/bug_manifest.txt).
// BUG=0 behaves like the reference.
module axi4lite_slave_buggy #(
  parameter int BUG = 0,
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
  localparam logic [1:0] OKAY = 2'b00, SLVERR = 2'b10;

  logic        aw_pend, w_pend, bvalid_r, rvalid_r;
  logic [31:0] awaddr_q, wdata_q, araddr_q, rdata_r;
  logic [3:0]  wstrb_q;
  logic [31:0] regs [NUM_REGS];
  logic [1:0]  bcnt, rcnt;
  logic        dup_b, dup_r, late_en;
  logic [1:0]  late_idx;
  logic [31:0] late_data;
  logic [3:0]  late_strb;

  assign BVALID = (BUG == 28 || BUG == 29) ? (bcnt != 2'd0) : bvalid_r;
  assign RVALID = rvalid_r;

  wire block_b = BVALID && BUG != 28;
  assign AWREADY = ARESETn && (!aw_pend || BUG == 1)  && !block_b;
  assign WREADY  = ARESETn && (!w_pend  || BUG == 15) && !block_b;
  assign ARREADY = ARESETn && (BUG == 27 ? rcnt <= 2'd1 : !RVALID);

  wire aw_fire = AWVALID && AWREADY;
  wire w_fire  = WVALID  && WREADY;
  wire b_fire  = BVALID  && BREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire r_fire  = RVALID  && RREADY;

  // which accepted beats are actually recorded
  wire aw_take = aw_fire && !(BUG == 17 && w_pend);
  wire w_take  = w_fire  && !(BUG == 16 && aw_pend) && !(BUG == 12 && RVALID && !RREADY);
  wire have_aw = aw_pend || aw_take;
  wire have_w  = w_pend  || w_take;

  logic do_write;
  always_comb begin
    do_write = have_aw && have_w && !block_b;
    if (BUG == 2)  do_write = aw_fire && w_fire && !block_b;
    if (BUG == 18) do_write = have_aw && !block_b;
  end

  wire [31:0] wr_addr = aw_pend ? awaddr_q : AWADDR;
  wire [31:0] wr_data = w_pend  ? wdata_q  : WDATA;
  wire [3:0]  wr_strb = w_pend  ? wstrb_q  : WSTRB;
  wire wr_hit = (BUG == 31) ? 1'b1 : ({2'b00, wr_addr[31:2]} < 32'(NUM_REGS));
  wire rd_hit = ({2'b00, ARADDR[31:2]} < 32'(NUM_REGS));
  wire [1:0] wr_idx = (BUG == 5) ? wr_addr[4:3] : wr_addr[3:2];
  wire [1:0] rd_idx = (BUG == 7) ? (ARADDR[3:2] ^ 2'b01) : ARADDR[3:2];

  logic [3:0] eff_strb;
  always_comb begin
    eff_strb = wr_strb;
    if (BUG == 8)  eff_strb = 4'hF;
    if (BUG == 21) eff_strb = {wr_strb[0], wr_strb[1], wr_strb[2], wr_strb[3]};
  end

  logic [31:0] rd_val;
  always_comb begin
    rd_val = regs[rd_idx];
    if (BUG == 23 && do_write && wr_hit && wr_idx == rd_idx) rd_val = wr_data;
    if (!rd_hit) rd_val = 32'h0;
  end

  assign RDATA = (BUG == 25 && rvalid_r && araddr_q[31:4] == 28'h0) ? regs[araddr_q[3:2]] : rdata_r;

  wire rd_start = ar_fire && !(BUG == 9 && do_write);

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      if (BUG != 26) aw_pend <= 1'b0;
      w_pend <= 1'b0; awaddr_q <= '0; wdata_q <= '0; wstrb_q <= '0; araddr_q <= '0;
      bvalid_r <= (BUG == 10); BRESP <= OKAY;
      rvalid_r <= 1'b0; rdata_r <= '0; RRESP <= OKAY;
      bcnt <= '0; rcnt <= '0; dup_b <= 0; dup_r <= 0;
      late_en <= 0; late_idx <= '0; late_data <= '0; late_strb <= '0;
      for (int r = 0; r < NUM_REGS; r++) regs[r] <= '0;
    end else begin
      // ---- write halves
      if (aw_take) awaddr_q <= AWADDR;
      if (w_take || (BUG == 24 && w_pend && WVALID)) begin wdata_q <= WDATA; wstrb_q <= WSTRB; end
      aw_pend <= !do_write && have_aw;
      w_pend  <= !do_write && have_w;

      // ---- storage
      if (BUG == 22) begin
        if (do_write && wr_hit) begin late_idx <= wr_idx; late_data <= wr_data; late_strb <= eff_strb; end
        late_en <= b_fire && BRESP == OKAY;
        if (late_en)
          for (int b = 0; b < 4; b++)
            if (late_strb[b]) regs[late_idx][b*8 +: 8] <= late_data[b*8 +: 8];
      end else if (do_write && wr_hit) begin
        for (int b = 0; b < 4; b++)
          if (eff_strb[b]) regs[wr_idx][b*8 +: 8] <= wr_data[b*8 +: 8];
      end

      // ---- write response
      if (do_write && !(BUG == 19 && wr_strb == 4'h0)) begin
        bvalid_r <= 1'b1;
        BRESP <= !wr_hit ? SLVERR : (BUG == 6 && wr_strb != 4'hF) ? SLVERR : OKAY;
      end else if (b_fire || BUG == 3) begin
        bvalid_r <= 1'b0;
      end
      if (BUG == 11) begin
        dup_b <= b_fire && !dup_b;
        if (b_fire && !dup_b)  bvalid_r <= 1'b1;
        else if (b_fire)       bvalid_r <= 1'b0;
      end
      if (BUG == 28) bcnt <= bcnt + 2'(do_write) - 2'(b_fire);
      if (BUG == 29) bcnt <= bcnt + 2'(do_write) - 2'(BREADY);

      // ---- read channel
      if (rd_start) begin
        rvalid_r <= 1'b1;
        araddr_q <= ARADDR;
        rdata_r  <= rd_val;
        RRESP    <= !rd_hit ? SLVERR : (BUG == 20 && rd_idx == 2'd3) ? SLVERR : OKAY;
      end else if (r_fire || BUG == 4) begin
        rvalid_r <= 1'b0;
      end
      if (BUG == 13 && do_write) rvalid_r <= 1'b1;
      if (BUG == 14 && r_fire && ARVALID) rvalid_r <= 1'b1;
      if (BUG == 30) begin
        dup_r <= r_fire && !dup_r;
        if (r_fire && !dup_r) rvalid_r <= 1'b1;
      end
      rcnt <= rcnt + 2'(ar_fire) - 2'(r_fire && rcnt != 2'd0);
    end
  end
endmodule
