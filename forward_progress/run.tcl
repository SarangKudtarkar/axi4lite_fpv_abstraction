source jaspergold/setup.tcl
set files [concat $RTL_FILES $PROT_FILES $PROG_FILES]

# 1. bounded progress, reset free to strike at any time
fpv_load axi4lite_fpv_top $files
fpv_clock_reset
fpv_prove
fpv_judge fp_bounded

# 2. liveness with master fairness; no mid-run reset
fpv_load axi4lite_fpv_top $files {FPV_LIVENESS}
fpv_clock_reset
assume -name am_no_midreset {!mid_reset}
fpv_prove
fpv_judge fp_liveness

# 3. remove BREADY fairness: completion cannot be guaranteed
fpv_load axi4lite_fpv_top $files {FPV_LIVENESS FP_NO_BREADY_FAIRNESS}
fpv_clock_reset
assume -name am_no_midreset {!mid_reset}
fpv_prove
fpv_judge fp_no_fairness {a_live_bdone} {} 1
