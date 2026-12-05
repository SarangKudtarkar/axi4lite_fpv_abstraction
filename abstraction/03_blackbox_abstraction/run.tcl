# jg -fpv -batch -tcl abstraction/03_blackbox_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set files [concat $RTL_FILES $PROT_FILES abstraction/03_blackbox_abstraction/regbank_abstract.sv abstraction/03_blackbox_abstraction/blackbox_props.sv]
# 1. pure black box: outputs arbitrary
fpv_load axi4lite_fpv_top $files {} {-bbox_m axi4lite_regbank}
fpv_clock_reset
assume -name am_sym_stable {##1 $stable(sym_addr)}
fpv_prove
fpv_judge abs03a_blackbox {a_bb_reset_value}

# 2. behavioural abstract model that preserves one symbolic register
fpv_load axi4lite_fpv_top $files {REGBANK_MODULE=axi4lite_regbank_abstract}
# make the intentionally undriven signals explicitly free
stopat u_dut.u_regs.tracked_idx
stopat u_dut.u_regs.free_data
fpv_clock_reset
assume -name am_sym_stable {##1 $stable(sym_addr)}
assume -name am_track {u_dut.u_regs.tracked_idx == sym_addr[3:2]}
fpv_prove
fpv_judge abs03b_behavioural
