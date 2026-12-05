# jg -fpv -batch -tcl abstraction/06_fsm_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set files abstraction/06_fsm_abstraction/fsm_abstraction.sv
fpv_load fsm_abs_top $files
fpv_clock_reset
fpv_prove
fpv_judge abs06a_good

fpv_load fsm_abs_top $files {FSM_BUG}
fpv_clock_reset
fpv_prove
# abstract (grouped) assertions still pass: only the concrete one fails
fpv_judge abs06b_hidden {a_con_have_aw}
