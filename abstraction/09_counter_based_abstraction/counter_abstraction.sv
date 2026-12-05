// Concrete: answer exactly LAT cycles after a request (deep counter).
// Abstract (CNT_ABSTRACT): the counter becomes the 2-valued phase IDLE/WAIT and
// the completion cycle is chosen freely (go).
`ifndef CNT_LAT
  `define CNT_LAT 200
`endif
module cnt_top (
  input logic ACLK,
  input logic RESETn_tool,
  input logic req,
  input logic go
);
  default clocking @(posedge ACLK); endclocking
  wire ARESETn = RESETn_tool;
  localparam int unsigned LAT = `CNT_LAT;
  localparam int unsigned W = $clog2(LAT + 4);
  logic busy, resp;
  wire accept = req && !busy;

`ifdef CNT_ABSTRACT
  wire finish = busy && go;
`else
  logic [W-1:0] cnt;
  wire finish = busy && cnt == W'(LAT - 1);
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) cnt <= '0;
    else cnt <= (busy && !finish) ? cnt + W'(1) : '0;
`endif

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin busy <= 0; resp <= 0; end
    else begin
      busy <= accept || (busy && !finish);
      resp <= finish;
    end

  logic [W-1:0] age;   // monitor
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) age <= '0;
    else if (!busy || finish) age <= '0;
    else if (age != '1) age <= age + W'(1);

  a_cnt_resp_needs_req: assert property (disable iff (!ARESETn) resp |-> $past(busy));
`ifndef CNT_LIVENESS
  a_cnt_bounded:        assert property (disable iff (!ARESETn) busy |-> age < W'(LAT));
`endif
`ifndef CNT_ABSTRACT
  // Helper invariant relating monitor and design counters (aids induction)
  a_cnt_helper: assert property (disable iff (!ARESETn) busy |-> age == cnt);
`endif
`ifdef CNT_LIVENESS
 `ifdef CNT_ABSTRACT
  am_fair_go: assume property (disable iff (!ARESETn) busy |-> s_eventually go);
 `endif
  a_cnt_live: assert property (disable iff (!ARESETn) accept |=> s_eventually resp);
`endif
  c_cnt_resp: cover property (disable iff (!ARESETn) resp);
endmodule
