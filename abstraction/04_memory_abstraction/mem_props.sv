`ifndef MEM_DEPTH
  `define MEM_DEPTH 256
`endif
// Reference for ONE symbolic word. "known" marks bytes written since reset;
// only known bytes may be compared (uninitialised memory is unconstrained).
module mem_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  am_sym_stable: assume property (1'b1 |=> $stable(sym_addr));
  am_sym_legal:  assume property (sym_addr[1:0] == 2'b00 && sym_addr[31:2] < 30'(`MEM_DEPTH));

  logic        aw_h, w_h;
  logic [31:0] aw_a, w_d;
  logic [3:0]  w_s, known, exp_known;
  logic [31:0] ref_d, exp_d;
  logic        chk;

  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire ar_fire = ARVALID && ARREADY, r_fire = RVALID && RREADY;
  wire commit  = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;
  wire [31:0] c_data = w_h  ? w_d  : WDATA;
  wire [3:0]  c_strb = w_h  ? w_s  : WSTRB;
  wire c_sel = commit && c_addr[31:2] == sym_addr[31:2];

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_h <= 0; w_h <= 0; aw_a <= '0; w_d <= '0; w_s <= '0;
      known <= '0; ref_d <= '0; chk <= 0; exp_d <= '0; exp_known <= '0;
    end else begin
      if (aw_fire) aw_a <= AWADDR;
      if (w_fire)  begin w_d <= WDATA; w_s <= WSTRB; end
      aw_h <= commit ? 1'b0 : (aw_h || aw_fire);
      w_h  <= commit ? 1'b0 : (w_h  || w_fire);
      if (c_sel)
        for (int b = 0; b < 4; b++)
          if (c_strb[b]) begin ref_d[b*8 +: 8] <= c_data[b*8 +: 8]; known[b] <= 1'b1; end
      if (ar_fire) begin
        chk <= ARADDR[31:2] == sym_addr[31:2];
        exp_d <= ref_d; exp_known <= known;     // read-before-write on a tie
      end else if (r_fire) chk <= 0;
    end

  for (genvar b = 0; b < 4; b++) begin : g_lane
    a_mem_raw: assert property (disable iff (!ARESETn)
      RVALID && chk && exp_known[b] |-> RDATA[b*8 +: 8] == exp_d[b*8 +: 8]);
  end

  c_mem_partial_then_read: cover property (disable iff (!ARESETn) RVALID && chk && exp_known == 4'b0101);
  c_mem_full_read:         cover property (disable iff (!ARESETn) RVALID && chk && exp_known == 4'hF);
  c_mem_same_cycle_rw:     cover property (disable iff (!ARESETn) c_sel && ar_fire && ARADDR[31:2] == sym_addr[31:2]);
  c_mem_uninit_read:       cover property (disable iff (!ARESETn) RVALID && chk && exp_known == 4'h0);

`ifdef MEM_UNINIT_DEMO
  // WRONG on purpose: assumes memory powers up as zero. Expected CEX.
  a_mem_uninit_is_zero: assert property (disable iff (!ARESETn)
    RVALID && chk && exp_known == 4'h0 |-> RDATA == 32'h0);
`endif
endmodule
