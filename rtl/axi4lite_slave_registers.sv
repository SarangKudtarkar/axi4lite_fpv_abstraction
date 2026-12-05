// Storage and decode blocks of the AXI4-Lite slave. These module boundaries
// are the cutpoint / black-box boundaries used by the abstraction demos.

module axi4lite_addr_decoder #(
  parameter int unsigned NUM_WORDS = 4,
  parameter int unsigned IW = (NUM_WORDS > 1) ? $clog2(NUM_WORDS) : 1
) (
  input  logic [31:0]   addr,
  output logic          hit,
  output logic [IW-1:0] idx
);
  // Word addressed. addr[1:0] is ignored (byte lanes are chosen by WSTRB).
  assign hit = ({2'b00, addr[31:2]} < 32'(NUM_WORDS));
  assign idx = addr[2 +: IW];
endmodule

module axi4lite_regbank #(
  parameter int unsigned NUM_REGS = 4,
  parameter int unsigned IW = (NUM_REGS > 1) ? $clog2(NUM_REGS) : 1
) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          wr_en,
  input  logic [IW-1:0] wr_idx,
  input  logic [31:0]   wr_data,
  input  logic [3:0]    wr_strb,
  input  logic [IW-1:0] rd_idx,
  output logic [31:0]   rd_data
);
  logic [31:0] regs [NUM_REGS];

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      for (int r = 0; r < NUM_REGS; r++) regs[r] <= '0;
    end else if (wr_en) begin
      for (int b = 0; b < 4; b++)
        if (wr_strb[b]) regs[wr_idx][b*8 +: 8] <= wr_data[b*8 +: 8];
    end
  end

  assign rd_data = (32'(rd_idx) < 32'(NUM_REGS)) ? regs[rd_idx] : 32'h0;
endmodule
