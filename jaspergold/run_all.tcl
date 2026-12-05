# Baseline regression of the corrected slave: protocol, progress, data.
set FPV_NESTED 1
source jaspergold/run_protocol.tcl
source jaspergold/run_forward_progress.tcl
source jaspergold/run_data_integrity.tcl
unset FPV_NESTED
fpv_exit
