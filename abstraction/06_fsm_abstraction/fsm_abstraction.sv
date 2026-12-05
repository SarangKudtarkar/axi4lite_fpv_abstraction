// Concrete write-collection FSM. With FSM_BUG defined it has an illegal arc
// HAVE_AW -> HAVE_W (the accepted address is silently forgotten).
module wr_fsm_concrete (
  input  logic       ACLK,
  input  logic       ARESETn,
  input  logic       aw_fire,
  input  logic       w_fire,
  input  logic       b_fire,
  output logic [1:0] state
);
  localparam logic [1:0] IDLE = 2'd0, HAVE_AW = 2'd1, HAVE_W = 2'd2, RESP = 2'd3;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) state <= IDLE;
    else case (state)
      IDLE:    if (aw_fire && w_fire) state <= RESP;
               else if (aw_fire)      state <= HAVE_AW;
               else if (w_fire)       state <= HAVE_W;
      HAVE_AW: if (w_fire)            state <= RESP;
`ifdef FSM_BUG
               else if (aw_fire)      state <= HAVE_W;   // illegal arc
`endif
      HAVE_W:  if (aw_fire)           state <= RESP;
      default: if (b_fire)            state <= IDLE;
    endcase
endmodule

module fsm_abs_top (
  input logic ACLK,
  input logic RESETn_tool,
  input logic aw_fire,
  input logic w_fire,
  input logic b_fire
);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  logic [1:0] state;
  wr_fsm_concrete u_fsm (.*);

  // Grouped (abstract) view: HAVE_AW and HAVE_W merge into COLLECT
  typedef enum logic [1:0] {A_IDLE, A_COLLECT, A_RESP} astate_e;
  astate_e a;
  assign a = (state == 2'd0) ? A_IDLE : (state == 2'd3) ? A_RESP : A_COLLECT;

  // Environment: matches the READY behaviour of the slave. The second AW in
  // HAVE_AW is left legal on purpose so that the buggy arc is stimulated.
  am_resp:   assume property (state == 2'd3 |-> !aw_fire && !w_fire);
  am_b:      assume property (state != 2'd3 |-> !b_fire);
  am_have_w: assume property (state == 2'd2 |-> !w_fire);

  a_abs_idle:    assert property (disable iff (!ARESETn) a == A_IDLE    |=> a inside {A_IDLE, A_COLLECT, A_RESP});
  a_abs_collect: assert property (disable iff (!ARESETn) a == A_COLLECT |=> a inside {A_COLLECT, A_RESP});
  a_abs_resp:    assert property (disable iff (!ARESETn) a == A_RESP    |=> a inside {A_RESP, A_IDLE});

  a_con_have_aw: assert property (disable iff (!ARESETn) state == 2'd1 |=> state inside {2'd1, 2'd3});
  a_con_have_w:  assert property (disable iff (!ARESETn) state == 2'd2 |=> state inside {2'd2, 2'd3});

  c_fsm_aw_first: cover property (disable iff (!ARESETn) state == 2'd1 && w_fire);
  c_fsm_w_first:  cover property (disable iff (!ARESETn) state == 2'd2 && aw_fire);
endmodule
