// "Noise": state that no AXI property depends on. It sits beside the DUT so we
// can compare a property whose cone includes it with properties whose cone
// does not.
module coi_noise (
`include "axi4lite_ports.svh"
);
  logic [31:0] cycle_cnt, lfsr, wr_beats;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin cycle_cnt <= '0; lfsr <= 32'h1; wr_beats <= '0; end
    else begin
      cycle_cnt <= cycle_cnt + 32'd1;
      lfsr      <= {lfsr[30:0], lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0]};
      if (WVALID && WREADY) wr_beats <= wr_beats + 32'd1;
    end

  // Property whose cone is the noise only: the AXI logic is outside it.
  a_coi_lfsr_nonzero: assert property (@(posedge ACLK) disable iff (!ARESETn) lfsr != 32'h0);
endmodule

module coi_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking
  // Write response correctness: cone = write FSM + write decoder
  a_coi_bresp: assert property (disable iff (!ARESETn)
    BVALID && !BREADY |=> BVALID && $stable(BRESP));
  // Read response correctness: cone = read FSM + read data path
  a_coi_rresp: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY |=> RVALID);
  // Register update correctness: cone = write FSM + decoder + register 0
  a_coi_reg0_update: assert property (disable iff (!ARESETn)
    AWVALID && AWREADY && WVALID && WREADY && AWADDR == 32'h0 && WSTRB == 4'hF
    |=> axi4lite_fpv_top.u_dut.u_regs.regs[0] == $past(WDATA));
endmodule

bind axi4lite_fpv_top coi_noise u_coi_noise (.*);
bind axi4lite_fpv_top coi_props u_coi_props (.*);
