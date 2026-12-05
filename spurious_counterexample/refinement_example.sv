// Refinement: remember WHICH halves arrived. READY and timing remain free.
module sp_refined (
  input  logic ACLK, ARESETn, AWVALID, WVALID, BREADY,
  input  logic ready_aw, ready_w, go,
  output logic AWREADY, WREADY, BVALID
);
  logic f_aw, f_w;
  assign AWREADY = ARESETn && !BVALID && ready_aw;
  assign WREADY  = ARESETn && !BVALID && ready_w;
  wire have_aw = f_aw || (AWVALID && AWREADY), have_w = f_w || (WVALID && WREADY);
  wire commit = !BVALID && have_aw && have_w && go;
  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin f_aw <= 0; f_w <= 0; BVALID <= 0; end
    else begin
      f_aw   <= !commit && have_aw;
      f_w    <= !commit && have_w;
      BVALID <= commit || (BVALID && !BREADY);
    end
endmodule
