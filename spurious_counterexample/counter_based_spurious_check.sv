// 1. Simulation relation: both abstractions can follow every concrete step
//    when their free inputs are chosen from the concrete signals.
module sp_check_top (input logic ACLK, RESETn_tool, AWVALID, WVALID, BREADY);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  logic AWREADY, WREADY, BVALID, aw_taken, w_taken, commit;
  sp_concrete u_c (.*);

  logic a_awr, a_wr, a_bv, r_awr, r_wr, r_bv;
  logic [1:0] a_cnt;
  sp_abstract u_a (.ACLK, .ARESETn, .AWVALID, .WVALID, .BREADY,
                   .ready_aw(AWREADY), .ready_w(WREADY), .go(commit),
                   .AWREADY(a_awr), .WREADY(a_wr), .BVALID(a_bv), .cnt(a_cnt));
  sp_refined  u_r (.ACLK, .ARESETn, .AWVALID, .WVALID, .BREADY,
                   .ready_aw(AWREADY), .ready_w(WREADY), .go(commit),
                   .AWREADY(r_awr), .WREADY(r_wr), .BVALID(r_bv));

  a_sim_abs_outputs: assert property (disable iff (!ARESETn) a_awr == AWREADY && a_wr == WREADY && a_bv == BVALID);
  a_sim_abs_state:   assert property (disable iff (!ARESETn) a_cnt == 2'(aw_taken) + 2'(w_taken));
  a_sim_ref_outputs: assert property (disable iff (!ARESETn) r_awr == AWREADY && r_wr == WREADY && r_bv == BVALID);
  a_sim_ref_state:   assert property (disable iff (!ARESETn) u_r.f_aw == aw_taken && u_r.f_w == w_taken);
endmodule

// 2. Replay: drive the CONCRETE model with the master-side stimulus of the
//    abstract counterexample (one AW, never any W). Edit the two assigns to
//    replay a different trace from your tool.
module sp_replay_top (input logic ACLK, RESETn_tool);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  logic [3:0] step;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) step <= '0;
    else if (step != 4'hF) step <= step + 4'd1;

  wire AWVALID = (step == 4'd1);
  wire WVALID  = 1'b0;
  wire BREADY  = 1'b0;
  logic AWREADY, WREADY, BVALID, aw_taken, w_taken, commit;
  sp_concrete u_c (.*);

  a_replay_no_bvalid:    assert property (disable iff (!ARESETn) !BVALID);
  c_replay_aw_accepted:  cover  property (disable iff (!ARESETn) AWVALID && AWREADY);
  c_replay_end:          cover  property (disable iff (!ARESETn) step == 4'hF);
endmodule
