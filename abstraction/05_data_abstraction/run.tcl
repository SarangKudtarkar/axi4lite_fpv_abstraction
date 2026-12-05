# jg -fpv -batch -tcl abstraction/05_data_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set base [concat $RTL_FILES $PROT_FILES abstraction/05_data_abstraction/data_class_model.sv]
fpv_load axi4lite_fpv_top $base
fpv_clock_reset
fpv_prove
fpv_judge abs05a_class

# Data restricted to the representative values: smaller search, WEAKER claim.
fpv_load axi4lite_fpv_top $base
fpv_clock_reset
assume -name am_da_repr {WDATA inside {32'h0, 32'hFFFFFFFF, 32'hA5A5A5A5}}
fpv_prove
fpv_judge abs05b_restricted
