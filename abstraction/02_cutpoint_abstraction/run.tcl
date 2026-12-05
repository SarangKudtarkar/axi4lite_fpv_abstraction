# jg -fpv -batch -tcl abstraction/02_cutpoint_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set files [concat $RTL_FILES $PROT_FILES abstraction/02_cutpoint_abstraction/cutpoint_props.sv]
proc cp_load {files} {
  fpv_load axi4lite_fpv_top $files
}
# 1. concrete: everything proven
cp_load $files
fpv_clock_reset
fpv_prove
fpv_judge abs02a_concrete

# 2. unconstrained cutpoints: two spurious counterexamples expected
cp_load $files
stopat u_dut.u_if.rd_data
stopat u_dut.u_if.wr_hit
fpv_clock_reset
fpv_prove
fpv_judge abs02b_cut {a_cp_unwritten_reads_zero a_cp_bresp_decode}

# 3. cutpoints plus restored relations (guarantees of the cut blocks)
cp_load $files
stopat u_dut.u_if.rd_data
stopat u_dut.u_if.wr_hit
fpv_clock_reset
# These relations are the ASSERTIONS proven by abs02d below (assume/guarantee).
assume -name am_cp_rd0 {u_dut.u_if.rd_idx == 0 && u_dut.u_regs.regs[0] == 0 |-> u_dut.u_if.rd_data == 0}
assume -name am_cp_dec {u_dut.u_if.wr_hit == (u_dut.u_if.wr_addr[31:2] < 4)}
fpv_prove
fpv_judge abs02c_restored

# 4. discharge the assumed relations on the uncut design
cp_load $files
fpv_clock_reset
assert -name a_g_rd0 {u_dut.u_if.rd_idx == 0 && u_dut.u_regs.regs[0] == 0 |-> u_dut.u_if.rd_data == 0}
assert -name a_g_dec {u_dut.u_if.wr_hit == (u_dut.u_if.wr_addr[31:2] < 4)}
fpv_prove
fpv_judge abs02d_guarantee
