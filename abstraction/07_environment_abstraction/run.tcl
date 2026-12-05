# jg -fpv -batch -tcl abstraction/07_environment_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set oc abstraction/07_environment_abstraction/env_overconstraint.sv
set bug03 {rtl/axi4lite_slave_buggy.sv bugs/bug03_bvalid_not_held.sv}

# legal environment: the bug is found
fpv_load axi4lite_fpv_top [concat $RTL_FILES $bug03 $PROT_FILES $oc] {DUT_MODULE=bug03_bvalid_not_held}
fpv_clock_reset
fpv_prove
fpv_judge abs07a_legal_env {a_bvalid_hold} {} 1

# over-constrained: the same buggy slave now "passes" a_bvalid_hold
fpv_load axi4lite_fpv_top [concat $RTL_FILES $bug03 $PROT_FILES $oc] {DUT_MODULE=bug03_bvalid_not_held OVERCONSTRAIN_BREADY}
fpv_clock_reset
prove -all
set st [get_property_info axi4lite_fpv_top.u_proto.a_bvalid_hold -list status]
set cv [get_property_info axi4lite_fpv_top.u_oc.c_env_b_backpressure -list status]
set ok [expr {[string match -nocase *proven* $st] && [string match -nocase *unreachable* $cv]}]
set fh [open $RESDIR/abs07b_overconstrained.status w]
puts $fh "# a_bvalid_hold=$st cover=$cv"
puts $fh [expr {$ok ? "PASS" : "FAIL"}]
close $fh
