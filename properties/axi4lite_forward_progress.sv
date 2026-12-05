// Acceptance progress: an idle slave must not withhold READY (design contract).
module axi4lite_forward_progress (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  logic aw_h, w_h;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; end
    else begin
      aw_h <= (aw_h || (AWVALID && AWREADY)) && !(BVALID && BREADY);
      w_h  <= (w_h  || (WVALID  && WREADY )) && !(BVALID && BREADY);
    end
  a_aw_ready_idle: assert property (disable iff (!ARESETn) !aw_h && !BVALID |-> AWREADY);
  a_w_ready_idle:  assert property (disable iff (!ARESETn) !w_h  && !BVALID |-> WREADY);
  a_ar_ready_idle: assert property (disable iff (!ARESETn) !RVALID |-> ARREADY);
endmodule

bind axi4lite_fpv_top axi4lite_forward_progress u_accept (.*);
