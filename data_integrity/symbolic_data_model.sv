// Independent reference model for the register at the symbolic address.
// It observes ONLY master payloads and handshake events; it never reads RDATA,
// BRESP or any internal DUT signal.
// Timing contract: a write takes effect on the edge that accepts the second of
// AW/W; a read observes the value before the edge that accepts AR.
module axi4lite_ref_model (
  input  logic        ACLK, ARESETn,
  input  logic        aw_fire, w_fire, ar_fire, r_fire,
  input  logic [31:0] AWADDR, WDATA, ARADDR, sym_addr,
  input  logic [3:0]  WSTRB,
  output logic [31:0] ref_data,     // modelled register content
  output logic [31:0] exp_rdata,    // expectation for the read in flight
  output logic        chk_read,     // read in flight targets sym_addr
  output logic        sel_commit,   // a write to sym_addr takes effect now
  output logic [3:0]  commit_strb
);
  logic        aw_h, w_h;
  logic [31:0] aw_a, w_d, exp_next;
  logic [3:0]  w_s;
  wire commit = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;
  wire [31:0] c_data = w_h ? w_d : WDATA;
  assign commit_strb = w_h ? w_s : WSTRB;
  assign sel_commit  = commit && c_addr[31:2] == sym_addr[31:2];

  always_comb begin
    exp_next = ref_data;
    if (sel_commit)
      for (int i = 0; i < 4; i++)
        if (commit_strb[i]) exp_next[i*8 +: 8] = c_data[i*8 +: 8];
  end

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_h <= 0; w_h <= 0; aw_a <= '0; w_d <= '0; w_s <= '0;
      ref_data <= '0; exp_rdata <= '0; chk_read <= 0;
    end else begin
      if (aw_fire) aw_a <= AWADDR;
      if (w_fire)  begin w_d <= WDATA; w_s <= WSTRB; end
      aw_h <= !commit && (aw_h || aw_fire);
      w_h  <= !commit && (w_h  || w_fire);
      ref_data <= exp_next;
      if (ar_fire) begin
        chk_read  <= ARADDR[31:2] == sym_addr[31:2];
        exp_rdata <= ref_data;
      end else if (r_fire) chk_read <= 0;
    end
endmodule
