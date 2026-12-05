# jg -fpv -batch -tcl abstraction/09_counter_based_abstraction/run.tcl   (from repository root)
source jaspergold/setup.tcl
set f abstraction/09_counter_based_abstraction/counter_abstraction.sv
# concrete: deep counter
fpv_load cnt_top $f
fpv_clock_reset
fpv_prove
fpv_judge abs09a_concrete

# abstract: safety kept, exact latency lost (spurious CEX on a_cnt_bounded)
fpv_load cnt_top $f {CNT_ABSTRACT}
fpv_clock_reset
fpv_prove
fpv_judge abs09b_abstract {a_cnt_bounded}

# abstract liveness under fairness on go
fpv_load cnt_top $f {CNT_ABSTRACT CNT_LIVENESS}
fpv_clock_reset
fpv_prove
fpv_judge abs09c_live
# VERSION-DEPENDENT alternative on the concrete model (see "help abstract"):
#   abstract -counter cnt
