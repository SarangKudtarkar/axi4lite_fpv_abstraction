// Abstract data domain: ZERO, ALL-ONES, OTHER  (NON-ZERO = ONES or OTHER).
// The abstract value of register 0 is a SET of possible classes, which makes
// partial writes sound: when unsure, the set grows.
module data_class_model (
`include "axi4lite_ports.svh"
);
  default clocking @(posedge ACLK); endclocking

  function automatic logic [2:0] cls(logic [31:0] d);   // {other, ones, zero}
    if (d == 32'h0)         return 3'b001;
    if (d == 32'hFFFF_FFFF) return 3'b010;
    return 3'b100;
  endfunction

  logic       aw_h, w_h;
  logic [31:0] aw_a, w_d;
  logic [3:0]  w_s;
  logic [2:0]  abs0, exp_set;
  logic        chk;

  wire aw_fire = AWVALID && AWREADY, w_fire = WVALID && WREADY;
  wire ar_fire = ARVALID && ARREADY;
  wire commit  = (aw_h || aw_fire) && (w_h || w_fire);
  wire [31:0] c_addr = aw_h ? aw_a : AWADDR;
  wire [31:0] c_data = w_h ? w_d : WDATA;
  wire [3:0]  c_strb = w_h ? w_s : WSTRB;

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_h <= 0; w_h <= 0; aw_a <= '0; w_d <= '0; w_s <= '0;
      abs0 <= 3'b001; chk <= 0; exp_set <= '0;
    end else begin
      if (aw_fire) aw_a <= AWADDR;
      if (w_fire)  begin w_d <= WDATA; w_s <= WSTRB; end
      aw_h <= commit ? 1'b0 : (aw_h || aw_fire);
      w_h  <= commit ? 1'b0 : (w_h  || w_fire);
      if (commit && c_addr[31:2] == 30'd0) begin
        if (c_strb == 4'hF)      abs0 <= cls(c_data);
        else if (c_strb != 4'h0) abs0 <= 3'b111;       // over-approximate
      end
      if (ar_fire) begin chk <= ARADDR[31:2] == 30'd0; exp_set <= abs0; end
      else if (RVALID && RREADY) chk <= 0;
    end

  a_da_class_sound: assert property (disable iff (!ARESETn)
    RVALID && chk |-> (cls(RDATA) & exp_set) != 3'b000);
  c_da_zero:  cover property (disable iff (!ARESETn) RVALID && chk && cls(RDATA) == 3'b001);
  c_da_ones:  cover property (disable iff (!ARESETn) RVALID && chk && cls(RDATA) == 3'b010);
  c_da_other: cover property (disable iff (!ARESETn) RVALID && chk && cls(RDATA) == 3'b100);
  c_da_precision_lost: cover property (disable iff (!ARESETn) RVALID && chk && exp_set == 3'b111);
endmodule

bind axi4lite_fpv_top data_class_model u_da (.*);
