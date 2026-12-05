// Cutpoints (applied with stopat in run.tcl):
//   interface <- register bank      : u_dut.u_if.rd_data
//   interface <- address decoder    : u_dut.u_if.wr_hit
// Response generation is what remains and is what we prove.
module cutpoint_props (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  // Independent of the cut signals' values: survives any cut.
  a_cp_read_latency: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY |=> RVALID);

  // Needs the register bank relation: fails when rd_data is free.
  a_cp_unwritten_reads_zero: assert property (disable iff (!ARESETn)
    ARVALID && ARREADY && ARADDR == 32'h0 &&
    axi4lite_fpv_top.u_dut.u_regs.regs[0] == 32'h0 |=> RDATA == 32'h0);

  // Needs the decoder relation: fails when wr_hit is free.
  a_cp_bresp_decode: assert property (disable iff (!ARESETn)
    AWVALID && AWREADY && WVALID && WREADY && AWADDR[31:2] < 30'd4
    |=> BRESP == 2'b00);
endmodule

bind axi4lite_fpv_top cutpoint_props u_cp (.*);
