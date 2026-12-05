// Counter-based transaction monitor. Every update uses real handshakes only.
//  *_acc / *_done : free-running modulo 2^CW (differences stay correct across wrap)
//  *_out          : outstanding counts, saturating at 0 and 7
//  *_wait         : cycles a response has been owed but not yet VALID
module fp_counter #(parameter int unsigned CW = 4) (
  input  logic          ACLK,
  input  logic          ARESETn,
  input  logic          aw_fire, w_fire, b_fire, ar_fire, r_fire,
  input  logic          bvalid, rvalid,
  output logic [CW-1:0] aw_acc, w_acc, wr_asm, b_done, ar_acc, r_done,
  output logic [2:0]    aw_out, w_out, ar_out,
  output logic          pair_open,
  output logic          wr_assemble,
  output logic [3:0]    wr_wait, rd_wait
);
  // Simultaneous inc and dec leave the count unchanged.
  function automatic logic [2:0] upd(logic [2:0] c, logic inc, logic dec);
    if (inc && !dec && c != 3'd7) return c + 3'd1;
    if (dec && !inc && c != 3'd0) return c - 3'd1;
    return c;
  endfunction

  // A write is assembled when both halves have been accepted (in any order).
  assign wr_assemble = !pair_open && (aw_out != 0 || aw_fire) && (w_out != 0 || w_fire);

  always_ff @(posedge ACLK or negedge ARESETn)
    if (!ARESETn) begin
      aw_acc <= '0; w_acc <= '0; wr_asm <= '0; b_done <= '0; ar_acc <= '0; r_done <= '0;
      aw_out <= '0; w_out <= '0; ar_out <= '0; pair_open <= 0; wr_wait <= '0; rd_wait <= '0;
    end else begin
      aw_acc <= aw_acc + CW'(aw_fire);
      w_acc  <= w_acc  + CW'(w_fire);
      ar_acc <= ar_acc + CW'(ar_fire);
      wr_asm <= wr_asm + CW'(wr_assemble);
      b_done <= b_done + CW'(b_fire);
      r_done <= r_done + CW'(r_fire);
      aw_out <= upd(aw_out, aw_fire, b_fire);
      w_out  <= upd(w_out,  w_fire,  b_fire);
      ar_out <= upd(ar_out, ar_fire, r_fire);
      pair_open <= wr_assemble || (pair_open && !b_fire);
      if (pair_open && !bvalid)       wr_wait <= (wr_wait == 4'hF) ? wr_wait : wr_wait + 4'd1;
      else                            wr_wait <= '0;
      if (ar_out != 0 && !rvalid)     rd_wait <= (rd_wait == 4'hF) ? rd_wait : rd_wait + 4'd1;
      else                            rd_wait <= '0;
    end
endmodule
