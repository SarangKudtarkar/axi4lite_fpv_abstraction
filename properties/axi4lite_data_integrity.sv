// Response-code integrity for ANY address (supported or not).
module axi4lite_data_integrity (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  localparam int unsigned NUM_REGS = 4;
  logic        aw_h, w_h, wr_ok, rd_ok;
  logic [31:0] aw_a;
  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY, ar_fire = ARVALID && ARREADY;
  wire commit = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin aw_h <= 0; w_h <= 0; aw_a <= '0; wr_ok <= 0; rd_ok <= 0; end
    else begin
      if (aw_fire) aw_a <= AWADDR;
      aw_h <= !commit && (aw_h || aw_fire);
      w_h  <= !commit && (w_h  || w_fire);
      if (commit)  wr_ok <= c_addr[31:2] < 30'(NUM_REGS);
      if (ar_fire) rd_ok <= ARADDR[31:2] < 30'(NUM_REGS);
    end

  a_bresp_correct: assert property (disable iff (!ARESETn) BVALID |-> BRESP == (wr_ok ? 2'b00 : 2'b10));
  a_rresp_correct: assert property (disable iff (!ARESETn) RVALID |-> RRESP == (rd_ok ? 2'b00 : 2'b10));
  a_unsupported_rdata: assert property (disable iff (!ARESETn) RVALID && !rd_ok |-> RDATA == 32'h0);
  c_unsupported_wr: cover property (disable iff (!ARESETn) BVALID && !wr_ok);
  c_unsupported_rd: cover property (disable iff (!ARESETn) RVALID && !rd_ok);
endmodule

bind axi4lite_fpv_top axi4lite_data_integrity u_resp (.*);
