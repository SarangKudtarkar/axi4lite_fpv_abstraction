// Random legal-master SIMULATION used only to sanity check that the checkers
// compile, stay quiet on the reference slave and can fire on injected bugs.
// This is NOT formal verification and proves nothing.
module tb_random;
  logic ACLK = 0, RESETn_tool = 0, mid_reset = 0;
  logic AWVALID = 0, WVALID = 0, BREADY = 0, ARVALID = 0, RREADY = 0;
  logic [31:0] AWADDR = 0, WDATA = 0, ARADDR = 0, sym_addr = 0;
  logic [3:0]  WSTRB = 0;
  axi4lite_fpv_top top (.*);
  always #5 ACLK = ~ACLK;

  bit aw_done, w_done, ar_done;
  always @(posedge ACLK) begin
    aw_done <= AWVALID && top.AWREADY;
    w_done  <= WVALID  && top.WREADY;
    ar_done <= ARVALID && top.ARREADY;
  end

  function automatic logic [31:0] raddr();
    int k = $urandom_range(0, 11);
    if (k < 8)  return 32'(k % 4) * 4;
    if (k == 8) return 32'h10;
    if (k == 9) return 32'h14;
    if (k == 10) return 32'h100;
    return sym_addr;
  endfunction
  function automatic logic [31:0] rdata();
    int k = $urandom_range(0, 5);
    if (k == 0) return 32'h0;
    if (k == 1) return 32'hFFFF_FFFF;
    return $urandom();
  endfunction

  int cycles = 40000, seed_sym = 0, bp = 0;
  initial begin
    void'($value$plusargs("SYM=%d", seed_sym));
    sym_addr = 32'(seed_sym % 4) * 4;
    repeat (4) @(negedge ACLK);
    RESETn_tool = 1;
    for (int c = 0; c < cycles; c++) begin
      @(negedge ACLK);
      if (c % 64 == 0) bp = $urandom_range(0, 2);
      mid_reset = ($urandom_range(0, 199) == 0);
      if (mid_reset) begin AWVALID = 0; WVALID = 0; ARVALID = 0; end
      else begin
        if (!AWVALID || aw_done) begin AWVALID = ($urandom_range(0, 2) == 0); AWADDR = raddr(); end
        if (!WVALID || w_done) begin
          WVALID = ($urandom_range(0, 2) == 0); WDATA = rdata(); WSTRB = 4'($urandom_range(0, 15));
        end
        if (!ARVALID || ar_done) begin ARVALID = ($urandom_range(0, 2) == 0); ARADDR = raddr(); end
      end
      BREADY = (bp == 0) ? ($urandom_range(0, 15) == 0) : ($urandom_range(0, bp) != 0);
      RREADY = (bp == 1) ? ($urandom_range(0, 15) == 0) : ($urandom_range(0, 1) != 0);
    end
    $display("SIM_DONE");
    $finish;
  end
endmodule
